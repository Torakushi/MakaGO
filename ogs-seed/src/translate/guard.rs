use std::sync::LazyLock;

use regex::Regex;

use super::models::{ENGLISH, FR_NOT_A_VERB, FR_POLITE, GO_TERMS, Lang, Markers};

// emoji, scores or a bare go term, nothing to send
pub fn nothing_to_translate(text: &str) -> bool {
    // all() is true on empty too, so a text with no word counts
    text.split(|c: char| !c.is_alphabetic())
        .filter(|w| w.chars().count() > 1)
        .all(|w| GO_TERMS.contains(&w.to_lowercase().as_str()))
}

// the model gives back a line of the example, sometimes reworded ("sûres" for
// "sauves"). Same answer, another source, it copied
pub fn echoes_the_example(lang: Lang, source: &str, answer: &str) -> bool {
    // a cjk source shares no word with the english example, so the check below
    // would flag every short answer
    if source.chars().any(is_cjk) {
        return false;
    }

    let asked = words(source);
    for (given, expected) in lang.example_pairs() {
        // "Black wins by 1 liberty" is a real source, so it keeps that answer
        if shared_words(&words(given), &asked) >= 40 {
            continue;
        }
        if shared_words(&words(expected), &words(answer)) >= 70 {
            return true;
        }
    }
    false
}

fn is_cjk(c: char) -> bool {
    matches!(c, '\u{3040}'..='\u{30ff}' | '\u{4e00}'..='\u{9fff}' | '\u{ac00}'..='\u{d7af}')
}

fn words(text: &str) -> Vec<String> {
    padded_words(text)
        .split_whitespace()
        .map(|w| w.to_string())
        .collect()
}

// percent of shared words, on the longer text. A long answer reusing "la
// pierre noire" is not a copy
fn shared_words(one: &[String], other: &[String]) -> usize {
    if one.is_empty() || other.is_empty() {
        return 0;
    }
    let shared = other.iter().filter(|w| one.contains(w)).count();
    shared * 100 / one.len().max(other.len())
}

// a term the source names must survive. Without this the nakade and the
// magari came back flattened
#[rustfmt::skip]
static TERMS: LazyLock<Vec<(Regex, &'static [&'static str])>> = LazyLock::new(|| {
    [
        (r"[0-9０-９一二三四五六]目(中手|ナカデ)", &["nakade"] as &[&str]),
        (r"隅の(マガリ|曲がり)四目", &["bent four", "quatre courbé"]),
        (r"征子|축으로", &["ladder", "échelle"]),
    ]
    .into_iter()
    .map(|(pattern, words)| (Regex::new(pattern).unwrap(), words))
    .collect()
});

pub fn lost_term(lang: Lang, source: &str, answer: &str) -> bool {
    if lang == Lang::Ja {
        return false;
    }
    let lower = answer.to_lowercase();
    TERMS
        .iter()
        .any(|(marker, words)| marker.is_match(source) && !words.iter().any(|w| lower.contains(w)))
}

// a url or a coordinate never translates. All of them gone, wrong text
pub fn lost_invariants(source: &str, answer: &str) -> bool {
    let urls = urls(source);
    if !urls.is_empty() && !urls.iter().any(|url| answer.contains(url)) {
        return true;
    }

    let wanted = coords(source);
    if wanted.is_empty() {
        return false;
    }
    let kept = coords(answer);
    !wanted.iter().any(|coord| kept.contains(coord))
}

fn urls(text: &str) -> Vec<&str> {
    let mut found = Vec::new();
    for word in text.split_whitespace() {
        for part in word.split(['(', ')', '[', ']', '<', '>', '"']) {
            if part.starts_with("http") && part.len() > 12 {
                found.push(part.trim_end_matches(['.', ',', ';', '!', '?']));
            }
        }
    }
    found
}

// A1 to T19, the letters a goban column can take
fn coords(text: &str) -> Vec<String> {
    let mut found = Vec::new();
    for word in text.split(|c: char| !c.is_alphanumeric()) {
        let mut letters = word.chars();
        let Some(column) = letters.next() else {
            continue;
        };
        let column = column.to_ascii_uppercase();
        let Ok(row) = letters.collect::<String>().parse::<u32>() else {
            continue;
        };
        if column.is_ascii_uppercase() && column <= 'T' && (1..=19).contains(&row) {
            found.push(format!("{column}{row}"));
        }
    }
    found
}

// when the cache drops the model answers in english, so the answer must
// prove its language: accent, small word, kana. "Ko" proves nothing
pub fn wrong_language(lang: Lang, text: &str) -> bool {
    !in_target_language(lang, text) && looks_foreign(lang, text)
}

// the fr base tutoies, and no regex fixes a vous answer. Back to the queue
pub fn wrong_register(lang: Lang, text: &str) -> bool {
    if lang != Lang::Fr {
        return false;
    }
    let padded = padded_words(text);
    FR_POLITE.iter().any(|w| padded.contains(w))
        || padded
            .split_whitespace()
            .any(|w| w.ends_with("ez") && w.chars().count() > 3 && !FR_NOT_A_VERB.contains(&w))
}

pub fn in_target_language(lang: Lang, text: &str) -> bool {
    match lang.markers() {
        Markers::Kana => text.chars().any(is_cjk),
        Markers::Words { words, letters } => {
            let padded = padded_words(text);
            padded.chars().any(|c| letters.contains(c)) || words.iter().any(|w| padded.contains(w))
        }
    }
}

// every language I can spot, minus the target itself
fn looks_foreign(lang: Lang, text: &str) -> bool {
    // no " die " or " mit ", they show up in english too
    const GERMAN: [&str; 7] = [
        " der ", " das ", " und ", " nicht ", " ist ", " zu ", " eine ",
    ];
    const TURKISH: [&str; 2] = [" siyah ", " beyaz "];

    let padded = padded_words(text);
    (lang != Lang::En && ENGLISH.iter().any(|w| padded.contains(*w)))
        || text.chars().any(|c| ('\u{0400}'..='\u{04ff}').contains(&c))
        || padded.chars().any(|c| "äöüß".contains(c))
        || GERMAN.iter().any(|w| padded.contains(*w))
        || TURKISH.iter().any(|w| padded.contains(*w))
}

// lowercase, punctuation to spaces, padded: "(the" still matches " the "
fn padded_words(text: &str) -> String {
    let mut out = String::with_capacity(text.len() + 2);
    out.push(' ');
    for c in text.to_lowercase().chars() {
        out.push(if c.is_alphanumeric() { c } else { ' ' });
    }
    out.push(' ');
    out
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn english_answers_are_dropped() {
        for text in [
            "Atari. The white group is dead, and the three black stones survive.",
            "##Correct\n\nBlack defends the corner and gains territory",
            "However, all other stones are then in atari and are lost.",
            "Kill the group!",
            "Ko is not good enough.",
            "#Black to move, win.",
            "Play at A to tenuki",
            "Win the capturing race",
            "Let's see if you live.",
            "Success. But not perfect.",
            "(the only move)",
        ] {
            assert!(wrong_language(Lang::Fr, text), "should be dropped: {text}");
        }
    }

    #[test]
    fn french_answers_are_kept() {
        for text in [
            "Le blanc est mort. Noir garde le sente en atari.",
            "Glissade du Ouistiti ?",
            "Ko",
            "23 kyu.",
            "Capturez la pierre blanche en X.",
            "Vos deux pierres noires au centre sont espacees d'un espace.",
            "Coup fou de Crazy Stone\n\nEVALUATION : B+2.5",
            "Pourquoi la position \"Bent Four in the Corner\" est-elle morte ?",
            "Échangez A contre B",
            "Jouez en A (the key move)",
        ] {
            assert!(!wrong_language(Lang::Fr, text), "should be kept: {text}");
        }
    }

    #[test]
    fn vous_is_refused_in_french_only() {
        for text in [
            "Capturez la pierre blanche en X.",
            "Vos deux pierres sont espacées d'une case.",
            "Veuillez continuer avec Noir en X.",
            "Comptez combien de libertés a noir",
            "Faites deux yeux pour survivre",
            "Ne dites rien à ton adversaire",
            "Défendez votre position faible !",
        ] {
            assert!(wrong_register(Lang::Fr, text), "should be dropped: {text}");
            assert!(!wrong_register(Lang::En, text));
        }

        for text in [
            "Capture la pierre blanche en X.",
            "Tes deux pierres sont espacées d'une case.",
            "Compte combien de libertés a noir",
            "Chez toi, il y a assez de place, au rez.",
            "Joue en A, tu vis dans le coin.",
        ] {
            assert!(!wrong_register(Lang::Fr, text), "should be kept: {text}");
        }
    }

    #[test]
    fn japanese_uses_kana_as_the_marker() {
        assert!(!wrong_language(Lang::Ja, "白は死んでいます。"));
        assert!(!wrong_language(Lang::Ja, "Ko"));
        assert!(wrong_language(Lang::Ja, "White is dead."));
    }

    #[test]
    fn german_russian_and_turkish_are_foreign_too() {
        for text in [
            "Schwarz spielt einen Keima um sich die gewünschte Seite zu sichern.",
            "Weiß mit 4.5",
            "Da der Q13 zu weit entfernt ist, sollte eine sichere Verbindung folgen.",
            "Черные: Атакуйте базу слабых камней Белых!",
            "Siyah: 31 - Beyaz: 31.5",
        ] {
            assert!(wrong_language(Lang::Fr, text), "should be dropped: {text}");
            assert!(wrong_language(Lang::En, text), "should be dropped: {text}");
        }
    }

    #[test]
    fn texts_with_nothing_to_translate_are_spotted() {
        for text in [
            "😁",
            "A",
            "F",
            "10",
            "B+5",
            ":)",
            "o_o",
            "⋯⋯",
            "???",
            "Ko",
            "ko",
            "Atari!",
            "sente / gote",
        ] {
            assert!(nothing_to_translate(text), "should be skipped: {text}");
        }
        for text in [
            "Good try",
            "Ko threat",
            "SUS",
            "백선패",
            "10 points",
            "Capture the stone",
        ] {
            assert!(!nothing_to_translate(text), "should be sent: {text}");
        }
    }

    #[test]
    fn an_answer_copied_from_the_example_is_caught() {
        let other = "Black to play and live in the bottom left.";
        assert!(echoes_the_example(
            Lang::Fr,
            other,
            "Le blanc est mort. Noir garde le sente en atari."
        ));
        // seen in a real run: a final dot, then the line reworded
        assert!(echoes_the_example(
            Lang::Fr,
            other,
            "Noir 1 capture la pierre blanche X."
        ));
        assert!(echoes_the_example(
            Lang::Fr,
            other,
            "Joue tenuki, les pierres sont sûres."
        ));
        assert!(!echoes_the_example(
            Lang::Fr,
            other,
            "Noir doit vivre dans le coin."
        ));
        // a long text sharing "la pierre noire" with the example is not a copy
        assert!(!echoes_the_example(
            Lang::Fr,
            "The black group has two liberties, while the white group next to it has three.",
            "Le groupe noir a deux libertés, tandis que le groupe blanc à côté a trois."
        ));
        // the same sentence is legitimate for the japanese run
        assert!(!echoes_the_example(
            Lang::Ja,
            other,
            "Le blanc est mort. Noir garde le sente en atari."
        ));
        // and fine when the source IS the example text
        assert!(!echoes_the_example(
            Lang::Fr,
            "Play tenuki, the stones are safe",
            "Joue tenuki, les pierres sont sauves"
        ));
    }

    #[test]
    fn a_named_term_must_survive() {
        assert!(lost_term(
            Lang::Fr,
            "３目ナカデで２眼作れません",
            "Avec ce coup au centre, impossible de faire deux yeux."
        ));
        assert!(!lost_term(
            Lang::Fr,
            "３目ナカデで２眼作れません",
            "Avec un nakade de 3 points, impossible de faire deux yeux."
        ));
        assert!(lost_term(
            Lang::En,
            "隅のマガリ四目になり黒死",
            "It becomes a four-space bend and Black dies."
        ));
        assert!(!lost_term(
            Lang::En,
            "隅のマガリ四目になり黒死",
            "It becomes bent four in the corner and Black dies."
        ));
        assert!(lost_term(
            Lang::En,
            "这样就叫征子！",
            "This is called a ko!"
        ));
        assert!(!lost_term(
            Lang::En,
            "这样就叫征子！",
            "This is called a ladder!"
        ));
        // a source without those terms never triggers
        assert!(!lost_term(Lang::Fr, "Black to live.", "Noir doit vivre."));
        // the japanese run keeps its own words
        assert!(!lost_term(Lang::Ja, "３目ナカデ", "３目ナカデ"));
    }

    #[test]
    fn a_dropped_url_or_coordinate_is_caught() {
        let src = "[The source](https://youtu.be/GfJQF6NYzl4?t=2011).";
        assert!(lost_invariants(src, "#Correct ! Blanc n'a qu'un œil."));
        assert!(!lost_invariants(
            src,
            "[La source](https://youtu.be/GfJQF6NYzl4?t=2011)."
        ));

        let src = "White has only one eye at A13, E13 is a false eye.";
        assert!(lost_invariants(src, "Défendre le coin supérieur gauche."));
        assert!(!lost_invariants(
            src,
            "Blanc n'a qu'un œil en A13, E13 est un faux œil."
        ));
    }

    #[test]
    fn a_text_without_invariants_is_never_refused() {
        assert!(!lost_invariants("Black to live.", "Noir doit vivre."));
        // 9p and 2011 are not coordinates, T is the last legal column
        assert!(!lost_invariants(
            "Hane Yasumasa 9p, 2011",
            "Hane Yasumasa 9p"
        ));
        assert!(!lost_invariants("Play at U5", "Jouez en U5"));
    }

    #[test]
    fn every_kept_go_term_is_in_the_prompt() {
        for term in GO_TERMS {
            assert!(
                super::super::ollama::system_rules().contains(term),
                "{term} missing from the prompt"
            );
        }
    }

    #[test]
    fn english_is_the_target_of_the_en_run() {
        assert!(!wrong_language(Lang::En, "Kill the group!"));
        assert!(!wrong_language(
            Lang::En,
            "White is dead. The group will die."
        ));
        assert!(wrong_language(Lang::Fr, "Kill the group!"));
    }
}
