use std::collections::HashMap;
use std::time::Duration;

use reqwest::blocking::Client;

use crate::translate::models::{
    EXAMPLE, Lang, OllamaChatRequest, OllamaChatResponse, OllamaMessage, OllamaModelTags,
    OllamaOptions,
};

const BASE_URL: &str = "http://localhost:11434/api";
const MODEL: &str = "translategemma:27b";
const SEED: u32 = 1;

const SYSTEM_RULES: &str = "\
You are a translation engine for go (baduk, weiqi) puzzle comments.

Input format:
- The first line is the target language.
- Every item starts with its number then a pipe: \"N|text\".
- An item may span several lines: a line with no \"N|\" prefix belongs to the
  item above it.

Output format:
- Every item starts with its own number and a pipe: \"N|translation\".
- Same numbers as the input, same order, same count.
- Keep the line breaks of a multi line item.
- Never merge two items, never drop one, never add one.
- Output only those lines: no intro, no explanation, no alternative, no note.

Translation rules:
- Use the simplest, most natural wording. Keep about the same length.
- Copy urls, board coordinates (A1, K10, T19) and numbers exactly. Never put a
  space inside a url, even when the target language spaces before ? or :.
- Preserve the original meaning and tone.
- Use the go vocabulary of the target language, never the chess one: stones
  are stones, not pawns; groups are captured, not eaten.
- NEVER translate go terms, copy them exactly as they are:
  atari, ko, seki, sente, gote, semeai, joseki, fuseki, tesuji, tsumego,
  hane, nobi, sagari, hiki, kosumi, keima, tobi, moyo, aji, miai, damezumari,
  oiotoshi, snapback, geta, shicho, nakade, hasami, tenuki, kikashi, sabaki,
  honte, tsuke, nozoki, boshi, warikomi, magari, shibori, horikomi,
  katatsuki, hai, hasamitsuke, uttegaeshi.
- Those terms must survive inside a sentence too, not only when alone.
- English names of those same moves: write the japanese term, never a word of
  your own. attach is tsuke, peep is nozoki, cap is boshi, wedge is warikomi,
  turn and bend are magari, squeeze is shibori, throw-in is horikomi, shoulder
  hit is katatsuki, crawl is hai, clamp is hasamitsuke. Only when the word
  names the move: \"white is squeezed in the corner\" is plain english.
- Every form of those words is the same move: attach, attaches, attached,
  attaching, attachment all give tsuke; throws in, throw-in, throwing in give
  horikomi; bends, bending give magari; crawls, crawling give hai; squeezes,
  squeezing give shibori; caps, capping give boshi. Never attache, attacher,
  attachement, coup d'insertion, ramper, serrer.
- The rest of the english go slang is normal text, translate it: ladder, net,
  liberties, star point, eye shape, endgame, capturing race.
- CJK terms name go concepts, never translate them word by word: N目ナカデ and
  N目中手 are an N-point nakade, 隅のマガリ四目 is bent four in the corner,
  欠け眼 is a false eye, 征子 and 축 are a ladder, 門吃 and 门吃 and 장문 are
  a net, 押す手なし means no pushing move. The N count stays in points.
- When the text talks to the reader, keep the register given after these rules.
- Japanese, chinese and korean items ARE translated like any other: only the
  go terms above stay untouched.";

#[cfg(test)]
pub fn system_rules() -> &'static str {
    SYSTEM_RULES
}

// a batch takes a few minutes, much more on long texts
pub fn create_ollama_client() -> reqwest::Result<Client> {
    Client::builder().timeout(Duration::from_secs(1200)).build()
}

pub fn health_check(client: &Client) -> Result<(), Box<dyn std::error::Error>> {
    let tags: OllamaModelTags = client
        .get(format!("{BASE_URL}/tags"))
        .send()
        .map_err(|e| format!("ollama not reachable, run `ollama serve` ({e})"))?
        .json()?;

    if !tags.models.iter().any(|m| m.name == MODEL) {
        return Err(format!("model missing, run `ollama pull {MODEL}`").into());
    }

    Ok(())
}

// "N|text" per item. A line with no number is a continuation, so a text can
// keep its own line breaks
pub fn build_prompt(lang: Lang, texts: &[String]) -> String {
    let mut prompt = String::from(lang.name());
    for (i, text) in texts.iter().enumerate() {
        prompt.push_str(&format!("\n{}|{}", i + 1, text));
    }
    prompt
}

// rules, one solved batch, then the real one. Last message must be the user
// one, else the model continues its own answer
fn build_messages(lang: Lang, texts: &[String]) -> Vec<OllamaMessage> {
    vec![
        OllamaMessage {
            role: "system",
            content: format!("{SYSTEM_RULES}\n{}", lang.register()),
        },
        OllamaMessage {
            role: "user",
            content: format!("{}\n{}", lang.name(), EXAMPLE),
        },
        OllamaMessage {
            role: "assistant",
            content: lang.example_answer().to_string(),
        },
        OllamaMessage {
            role: "user",
            content: build_prompt(lang, texts),
        },
    ]
}

pub fn translate_batch(client: &Client, lang: Lang, texts: &[String]) -> reqwest::Result<String> {
    let body = OllamaChatRequest {
        model: MODEL.to_string(),
        messages: build_messages(lang, texts),
        stream: false,
        options: OllamaOptions {
            temperature: 0.0,
            seed: SEED,
        },
    };

    let response: OllamaChatResponse = client
        .post(format!("{BASE_URL}/chat"))
        .json(&body)
        .send()?
        .json()?;

    Ok(response.message.content)
}

// "12|hello" -> (12, "hello"). None on a continuation line, a pipe inside the
// text is safe
fn item_start(line: &str) -> Option<(usize, &str)> {
    let (number, rest) = line.split_once('|')?;
    let number = number.trim().parse().ok()?;
    Some((number, rest))
}

// the model sometimes skips an item and renumbers the rest, so the answers
// shift. A hole proves it did not, a plain 1..M shorter than asked is refused
pub fn renumbered(answers: &HashMap<usize, String>, asked: usize) -> bool {
    answers.len() < asked && (1..=answers.len()).all(|n| answers.contains_key(&n))
}

// keyed by number, not position. A dropped item loses only itself
pub fn parse_numbered(raw: &str) -> HashMap<usize, String> {
    let mut items = HashMap::new();
    let mut current: Option<(usize, String)> = None;

    for line in raw.lines() {
        match item_start(line) {
            Some((number, rest)) => {
                if let Some((number, text)) = current.take() {
                    items.insert(number, text);
                }
                current = Some((number, rest.trim_start().to_string()));
            }
            // an intro line before the first item goes nowhere, it is dropped
            None => {
                if let Some((_, text)) = current.as_mut() {
                    text.push('\n');
                    text.push_str(line);
                }
            }
        }
    }

    if let Some((number, text)) = current {
        items.insert(number, text);
    }
    items
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn prompt_starts_at_one_and_names_the_language() {
        let texts = ["WRONG!".to_string(), "Black to live".to_string()];
        assert_eq!(
            build_prompt(Lang::Fr, &texts),
            "French\n1|WRONG!\n2|Black to live"
        );
    }

    #[test]
    fn prompt_keeps_multiline_texts_intact() {
        let texts = ["first line\nsecond line".to_string(), "Ko".to_string()];
        assert_eq!(
            build_prompt(Lang::Ja, &texts),
            "Japanese\n1|first line\nsecond line\n2|Ko"
        );
    }

    #[test]
    fn messages_carry_the_rules_then_one_example_then_the_batch() {
        let messages = build_messages(Lang::Fr, &["WRONG!".to_string()]);

        assert_eq!(
            messages.iter().map(|m| m.role).collect::<Vec<_>>(),
            ["system", "user", "assistant", "user"]
        );
        assert!(messages[0].content.contains("NEVER translate go terms"));
        assert!(messages[1].content.starts_with("French\n1|"));
        assert!(messages[2].content.contains("pierre blanche"));
        assert_eq!(messages[3].content, "French\n1|WRONG!");
    }

    fn parsed(raw: &str) -> Vec<(usize, String)> {
        let mut items: Vec<_> = parse_numbered(raw).into_iter().collect();
        items.sort();
        items
    }

    #[test]
    fn parses_a_clean_answer() {
        assert_eq!(
            parsed("1|FAUX !\n2|Ko\n3|Le groupe est mort"),
            [
                (1, "FAUX !".to_string()),
                (2, "Ko".to_string()),
                (3, "Le groupe est mort".to_string()),
            ]
        );
    }

    #[test]
    fn ignores_chatter_before_the_first_item() {
        assert_eq!(
            parsed("Voici les traductions :\n1|FAUX !"),
            [(1, "FAUX !".to_string())]
        );
    }

    #[test]
    fn keeps_the_last_item() {
        assert_eq!(
            parsed("1|un\n2|deux"),
            [(1, "un".to_string()), (2, "deux".to_string())]
        );
    }

    #[test]
    fn keeps_going_when_an_item_is_missing() {
        assert_eq!(
            parsed("1|un\n3|trois"),
            [(1, "un".to_string()), (3, "trois".to_string())]
        );
    }

    #[test]
    fn pairs_by_number_not_by_position() {
        assert_eq!(
            parsed("2|deux\n1|un\n3|trois"),
            [
                (1, "un".to_string()),
                (2, "deux".to_string()),
                (3, "trois".to_string()),
            ]
        );
    }

    #[test]
    fn keeps_the_line_breaks_of_a_multiline_item() {
        assert_eq!(
            parsed("1|Le blanc est mort.\nNoir garde le sente.\n2|Ko"),
            [
                (1, "Le blanc est mort.\nNoir garde le sente.".to_string()),
                (2, "Ko".to_string()),
            ]
        );
    }

    #[test]
    fn a_pipe_inside_the_text_is_not_an_item_start() {
        assert_eq!(
            parsed("1|Utilisez la notation a|b ici\nou bien c|d"),
            [(1, "Utilisez la notation a|b ici\nou bien c|d".to_string())]
        );
    }

    #[test]
    fn a_repeated_number_keeps_the_last_one() {
        assert_eq!(parsed("1|premier\n1|second"), [(1, "second".to_string())]);
    }

    #[test]
    fn a_renumbered_answer_is_spotted() {
        let numbered = |ns: &[usize]| -> HashMap<usize, String> {
            ns.iter().map(|n| (*n, format!("t{n}"))).collect()
        };
        // all there, or more than asked: fine
        assert!(!renumbered(&numbered(&[1, 2, 3]), 3));
        assert!(!renumbered(&numbered(&[1, 2, 3, 4]), 3));
        // a gap proves the numbers follow the input
        assert!(!renumbered(&numbered(&[1, 2, 4, 5]), 5));
        assert!(!renumbered(&numbered(&[2, 3]), 3));
        // 1..M with M below what was asked: could be shifted, refuse the batch
        assert!(renumbered(&numbered(&[1, 2]), 3));
        assert!(renumbered(&numbered(&[1]), 30));
    }

    #[test]
    fn every_language_ships_its_own_example_answer() {
        assert_ne!(Lang::Fr.example_answer(), Lang::Ja.example_answer());
        assert!(Lang::Fr.example_answer().contains("sente"));
        assert!(Lang::Ja.example_answer().contains("先手"));
        assert!(
            Lang::En
                .example_answer()
                .contains("1|Capture the white stone")
        );
        assert!(Lang::En.example_answer().contains("4|Capture White X."));
    }
}
