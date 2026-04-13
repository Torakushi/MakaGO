use std::fmt;
use std::str::FromStr;

use serde::{Deserialize, Serialize};

#[derive(Debug, Serialize)]
pub struct OllamaChatRequest {
    pub model: String,
    pub messages: Vec<OllamaMessage>,
    pub stream: bool,
    pub options: OllamaOptions,
}

// ollama defaults to temperature 0.8 and gave a different label every time.
// temperature 0 and a fixed seed: a rerun answers the same
#[derive(Debug, Serialize)]
pub struct OllamaOptions {
    pub temperature: f32,
    pub seed: u32,
}

#[derive(Debug, Serialize)]
pub struct OllamaMessage {
    pub role: &'static str,
    pub content: String,
}

#[derive(Debug, Deserialize)]
pub struct OllamaChatResponse {
    pub message: OllamaChatMessage,
}

#[derive(Debug, Deserialize)]
pub struct OllamaChatMessage {
    pub content: String,
}

#[derive(Debug, Deserialize)]
pub struct OllamaModel {
    pub name: String,
}

#[derive(Debug, Deserialize)]
pub struct OllamaModelTags {
    pub models: Vec<OllamaModel>,
}

#[derive(Debug, Deserialize)]
pub struct MoveNode {
    pub text: Option<String>,
    #[serde(default)]
    pub branches: Vec<MoveNode>,
}

pub const EXAMPLE: &str = "1|Capture the white stone\n\
    2|White is dead. Black keeps sente in atari.\n\
    3|Play tenuki, the stones are safe\n\
    4|吃掉白X。\n\
    5|黑1抱吃白X\n\
    6|Try again! You can catch White in a ladder.\n\
    7|Black wins the capturing race by one liberty\n\
    8|White attaches at A, and the attachment is severe.\n\
    9|Black throws in at 1, then bends at 3.\n\
    10|外ダメが詰まると５目ナカデか隅のマガリ四目になり失敗";

pub const ENGLISH: [&str; 21] = [
    " the ", " is ", " and ", " with ", " this ", " that ", " you ", " are ", " of ", " they ",
    " which ", " will ", " white ", " black ", " to ", " not ", " but ", " at ", " if ", " it ",
    " your ",
];

pub const FRENCH: [&str; 38] = [
    " le ",
    " la ",
    " les ",
    " un ",
    " une ",
    " des ",
    " du ",
    " de ",
    " en ",
    " est ",
    " et ",
    " ne ",
    " pas ",
    " mais ",
    " avec ",
    " sans ",
    " vous ",
    " votre ",
    " sont ",
    " dans ",
    " pour ",
    " sur ",
    " au ",
    " aux ",
    " ce ",
    " cette ",
    " qui ",
    " que ",
    " noir ",
    " blanc ",
    " pierre ",
    " pierres ",
    " coup ",
    " jouez ",
    " coupez ",
    " joue ",
    " coupe ",
    " tu ",
];

// these words prove a vous answer. Most vous verbs end in ez, faites and dites
// do not
pub const FR_POLITE: [&str; 9] = [
    " vous ",
    " votre ",
    " vos ",
    " veuillez ",
    " faites ",
    " dites ",
    " soyez ",
    " ayez ",
    " sachez ",
];
pub const FR_NOT_A_VERB: [&str; 4] = ["chez", "assez", "nez", "rez"];

// the go terms the prompt copies as they are. A text made only of them is
// never sent, see guard::nothing_to_translate
pub const GO_TERMS: [&str; 41] = [
    "atari",
    "ko",
    "seki",
    "sente",
    "gote",
    "semeai",
    "joseki",
    "fuseki",
    "tesuji",
    "tsumego",
    "hane",
    "nobi",
    "sagari",
    "hiki",
    "kosumi",
    "keima",
    "tobi",
    "moyo",
    "aji",
    "miai",
    "damezumari",
    "oiotoshi",
    "snapback",
    "geta",
    "shicho",
    "nakade",
    "hasami",
    "tenuki",
    "kikashi",
    "sabaki",
    // the moves the model invented a french name for, run after run
    "tsuke",
    "nozoki",
    "boshi",
    "warikomi",
    "magari",
    "shibori",
    "horikomi",
    "katatsuki",
    "hai",
    "hasamitsuke",
    "uttegaeshi",
];

pub enum Markers {
    Words {
        words: &'static [&'static str],
        letters: &'static str,
    },
    Kana,
}

#[derive(Debug, Clone, Copy, PartialEq)]
pub enum Lang {
    En,
    Fr,
    Ja,
}

impl Lang {
    const ALL: [Lang; 3] = [Lang::En, Lang::Fr, Lang::Ja];

    pub fn code(self) -> &'static str {
        match self {
            Lang::En => "en",
            Lang::Fr => "fr",
            Lang::Ja => "ja",
        }
    }

    pub fn name(self) -> &'static str {
        match self {
            Lang::En => "English",
            Lang::Fr => "French",
            Lang::Ja => "Japanese",
        }
    }

    pub fn markers(self) -> Markers {
        match self {
            Lang::En => Markers::Words {
                words: &ENGLISH,
                letters: "",
            },
            Lang::Fr => Markers::Words {
                words: &FRENCH,
                letters: "éèêëàâçîïôûùœ",
            },
            Lang::Ja => Markers::Kana,
        }
    }

    pub fn supported() -> String {
        Self::ALL
            .iter()
            .map(|lang| lang.code())
            .collect::<Vec<_>>()
            .join(", ")
    }

    // the example alone did not hold, rows came back in vous
    pub fn register(self) -> &'static str {
        match self {
            Lang::En => "- Say \"you\", no polite formula.",
            Lang::Fr => {
                "- Tutoie le lecteur dans chaque item : tu, ton, joue, capture. \
                 Jamais vous, votre, vos, jouez, capturez."
            }
            // the ja example uses the masu form, the rule says the same
            Lang::Ja => "- Use the polite desu/masu form, like the example.",
        }
    }

    // the example as (given, expected), used by guard::echoes_the_example
    pub fn example_pairs(self) -> Vec<(&'static str, &'static str)> {
        let numbered = |text: &'static str| -> Vec<&'static str> {
            text.lines()
                .filter_map(|line| line.split_once('|'))
                .map(|(_, item)| item.trim())
                .collect()
        };
        numbered(EXAMPLE)
            .into_iter()
            .zip(numbered(self.example_answer()))
            .collect()
    }

    // one solved batch, same input for every language. Without it the model
    // drops the go terms
    pub fn example_answer(self) -> &'static str {
        match self {
            // english items must come back unchanged
            Lang::En => {
                "1|Capture the white stone\n\
                 2|White is dead. Black keeps sente in atari.\n\
                 3|Play tenuki, the stones are safe\n\
                 4|Capture White X.\n\
                 5|Black 1 captures White X\n\
                 6|Try again! You can catch White in a ladder.\n\
                 7|Black wins the capturing race by one liberty\n\
                 8|White attaches at A, and the attachment is severe.\n\
                 9|Black throws in at 1, then bends at 3.\n\
                 10|If the outside liberties are filled, it becomes a 5-point nakade or bent four in the corner and fails."
            }
            // tutoiement everywhere
            Lang::Fr => {
                "1|Capture la pierre blanche\n\
                 2|Le blanc est mort. Noir garde le sente en atari.\n\
                 3|Joue tenuki, les pierres sont sauves\n\
                 4|Capture la pierre blanche en X.\n\
                 5|Noir 1 capture la pierre blanche X\n\
                 6|Réessaie ! Tu peux capturer Blanc dans une échelle.\n\
                 7|Noir gagne le semeai d'une liberté\n\
                 8|Blanc joue tsuke en A, et ce tsuke est sévère.\n\
                 9|Noir joue horikomi en 1, puis magari en 3.\n\
                 10|Si les libertés extérieures se remplissent, cela devient un nakade de 5 points ou un quatre courbé dans le coin et échoue."
            }
            Lang::Ja => {
                "1|白石を取ります\n\
                 2|白は死んでいます。黒はアタリで先手を保ちます。\n\
                 3|手抜きします、石は安全です\n\
                 4|Xの白石を取ります。\n\
                 5|黒1で白Xを取ります\n\
                 6|もう一度どうぞ！シチョウで白を取れます。\n\
                 7|黒は一手差でセメアイに勝ちます\n\
                 8|白はAにツケ、そのツケは厳しいです。\n\
                 9|黒は1にホウリコミ、次に3にマガリます。\n\
                 10|外ダメが詰まると５目ナカデか隅のマガリ四目になり失敗"
            }
        }
    }
}

impl FromStr for Lang {
    type Err = String;

    fn from_str(s: &str) -> Result<Self, Self::Err> {
        let code = s.to_ascii_lowercase();
        Self::ALL
            .into_iter()
            .find(|lang| lang.code() == code)
            .ok_or_else(|| format!("unknown language \"{s}\", supported: {}", Lang::supported()))
    }
}

impl fmt::Display for Lang {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        f.write_str(self.code())
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn parses_known_languages_any_case() {
        assert_eq!("fr".parse(), Ok(Lang::Fr));
        assert_eq!("FR".parse(), Ok(Lang::Fr));
        assert_eq!("Ja".parse::<Lang>(), Ok(Lang::Ja));
    }

    #[test]
    fn rejects_unknown_language_and_lists_the_others() {
        let err = "frr".parse::<Lang>().unwrap_err();
        assert!(err.contains("frr"));
        assert!(err.contains("fr, ja"));
    }

    #[test]
    fn code_and_name_do_not_mix() {
        assert_eq!(Lang::Fr.code(), "fr");
        assert_eq!(Lang::Fr.name(), "French");
        assert_eq!(Lang::Ja.to_string(), "ja");
    }
}
