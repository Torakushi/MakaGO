// repair rules for the en rows. The sources here are never english: spanish,
// russian, german, chinese, japanese, korean, thai.
use regex::Regex;

// how I write go in english. Any model, any run
static GLOSSARY: &[(&str, &str)] = &[
    // the japanese sources all write N目, and 目 is the point
    (r"\b(\d+)([- ])eye nakade\b", "${1}${2}point nakade"),
    (r"\b(\d+)([- ])space nakade\b", "${1}${2}point nakade"),
    (r"\b(two|three|four|five|six|seven)([- ])space nakade\b", "${1}${2}point nakade"),
    (r"\bshimaari\b", "shimari"),
    (r"\bsimari\b", "shimari"),
    // 吃 is capture, but the word for word chinese gives "eat"
    (r"\bEats\b", "Captures"),
    (r"\beats\b", "captures"),
    (r"\bEat\b", "Capture"),
    (r"\beat\b", "capture"),
];

// slips of translategemma:27b, not rules
static MODEL_SLIPS: &[(&str, &str)] = &[
    // "0.  3 dan" for 0.3: the model split the decimal
    (r"(\d)\.\s{2,}(\d)", "${1}.${2}"),
    (r"\bCorrecto\b", "Correct"),
    (r"\bIncorrecto\b", "Incorrect"),
];

pub fn rules() -> Vec<(Regex, String)> {
    let mut rules = Vec::new();
    for (pattern, repl) in GLOSSARY.iter().chain(MODEL_SLIPS) {
        rules.push((Regex::new(pattern).expect(pattern), repl.to_string()));
    }
    rules
}

pub fn apply(rules: &[(Regex, String)], source: &str, text: &str) -> String {
    let mut new = text.to_string();
    for (pattern, repl) in rules {
        new = pattern.replace_all(&new, repl.as_str()).into_owned();
    }
    new = kyu_not_dan(source, &new);
    new = go_terms(source, &new);
    russian_colours(source, &new)
}

// the source names the term, so the english word is not a guess. No rule for
// nakade or ladder: the model paraphrases them differently on every row
const FROM_SOURCE: &[(&str, &[(&str, &str)])] = &[
    // 欠け眼 is the false eye, kakeme
    ("欠け眼", &[
        (r"\bshortage of liberties\b", "false eye"),
        (r"\b(?:cut|cutting) point\b", "false eye"),
        (r"\b(?:deficient|damaged|defective|bad|missing|one-space) eye(?: shape| point| space)?\b", "false eye"),
    ]),
    // Vorhand is sente, not the first move
    ("Vorhand", &[
        (r"\bthe first move\b", "sente"),
        (r"\bthe advantage\b", "sente"),
    ]),
];

fn go_terms(source: &str, text: &str) -> String {
    let mut fixed = text.to_string();
    for (marker, swaps) in FROM_SOURCE {
        if !Regex::new(marker).unwrap().is_match(source) {
            continue;
        }
        for (pattern, repl) in *swaps {
            fixed = Regex::new(pattern).unwrap().replace_all(&fixed, *repl).into_owned();
        }
    }
    fixed
}

// 级 and 級 are kyu, 段 is dan. The model writes dan for both
fn kyu_not_dan(source: &str, text: &str) -> String {
    if !source.contains('级') && !source.contains('級') {
        return text.to_string();
    }
    if source.contains('段') {
        return text.to_string();
    }
    if Regex::new(r"(?i)\bkyu\b").unwrap().is_match(text) {
        return text.to_string();
    }
    // the rank word must sit on a number, "Normal level" is a collection title
    let on_the_right = Regex::new(
        r"\b(\d+(?:[.,]\d+)?(?:\s*[-–～~]\s*\d+(?:[.,]\d+)?)?)\s*[- ]?(?:dan|Dan|level|Level|grade|Grade|rank|Rank)s?\b",
    )
    .unwrap();
    if on_the_right.is_match(text) {
        return on_the_right.replace_all(text, "${1} kyu").into_owned();
    }
    Regex::new(r"\b(?:level|Level|grade|Grade|rank|Rank)\s+(\d+(?:[.,]\d+)?)\b")
        .unwrap()
        .replace_all(text, "${1} kyu")
        .into_owned()
}

// Ч is чёрные (black), Б is белые (white). The model writes them in latin
// letters, so "Ч.1" comes back as "C.1" or "C1" and the colour is lost
fn russian_colours(source: &str, text: &str) -> String {
    let marker = Regex::new(r"([ЧБ])\.\s?([0-9]+|[A-ZА-Я])").unwrap();
    let mut fixed = text.to_string();
    for caps in marker.captures_iter(source) {
        let colour = if &caps[1] == "Ч" { "Black" } else { "White" };
        let latin = if &caps[1] == "Ч" { "C" } else { "B" };
        let point = latin_point(&caps[2]);
        for wrong in [format!("{latin}.{point}"), format!("{latin}{point}")] {
            let pattern = format!(r"\b{}\b", regex::escape(&wrong));
            let re = Regex::new(&pattern).unwrap();
            fixed = re.replace_all(&fixed, format!("{colour} {point}")).into_owned();
        }
    }
    fixed
}

// the source writes its coordinates in cyrillic, the answer in latin
fn latin_point(point: &str) -> String {
    point
        .chars()
        .map(|c| match c {
            'А' => 'A',
            'В' => 'B',
            'С' => 'C',
            'Е' => 'E',
            'Н' => 'H',
            'К' => 'K',
            'М' => 'M',
            'О' => 'O',
            'Р' => 'P',
            'Т' => 'T',
            other => other,
        })
        .collect()
}

#[cfg(test)]
mod tests {
    use super::*;

    fn fix(source: &str, text: &str) -> String {
        apply(&rules(), source, text)
    }

    #[test]
    fn split_decimals_are_joined() {
        assert_eq!(fix("", "0.  3 level"), "0.3 level");
        assert_eq!(fix("", "18.  66 level"), "18.66 level");
        // a sentence ending in a word keeps its spacing
        assert_eq!(fix("", "White is dead.  3 stones remain"), "White is dead.  3 stones remain");
    }

    #[test]
    fn nakade_is_measured_in_points() {
        assert_eq!(fix("", "a 3-eye nakade"), "a 3-point nakade");
        assert_eq!(fix("", "a 4 eye nakade"), "a 4 point nakade");
        assert_eq!(fix("", "a 5-space nakade"), "a 5-point nakade");
        assert_eq!(fix("", "a three-space nakade"), "a three-point nakade");
    }

    #[test]
    fn stones_are_captured_not_eaten() {
        assert_eq!(fix("", "Eat all the white stones!"), "Capture all the white stones!");
        assert_eq!(fix("", "Black eats the corner"), "Black captures the corner");
    }

    #[test]
    fn kyu_comes_from_the_source() {
        assert_eq!(fix("普通关卡 8～9级", "Normal level 8-9 dan"), "Normal level 8-9 kyu");
        assert_eq!(fix("普通关卡 8～9级", "Around 14 Dan"), "Around 14 kyu");
        assert_eq!(fix("7.06级", "7.06 level"), "7.06 kyu");
        assert_eq!(fix("2.86级", "Level 2.86"), "2.86 kyu");
        // a source that really says dan keeps it
        assert_eq!(fix("初段の問題", "A 1 dan problem"), "A 1 dan problem");
        // and a source without a rank is left alone
        assert_eq!(fix("Black to play", "A 5 dan game"), "A 5 dan game");
    }

    #[test]
    fn go_terms_come_from_the_source() {
        assert_eq!(
            fix("欠け眼で2眼作れません", "You cannot make two eyes with a shortage of liberties."),
            "You cannot make two eyes with a false eye."
        );
        assert_eq!(
            fix("放り込んで欠け眼にしましょう", "Let's throw in and make it a cut point."),
            "Let's throw in and make it a false eye."
        );
        assert_eq!(
            fix("Schwarz hat die Vorhand", "Black has the first move"),
            "Black has sente"
        );
        // no marker in the source, the words keep their ordinary meaning
        assert_eq!(
            fix("Black plays first", "Black has the first move"),
            "Black has the first move"
        );
    }

    #[test]
    fn russian_colour_letters_come_back() {
        assert_eq!(
            fix("Ход Ч.1 — критический пункт", "Move C1 is a critical point"),
            "Move Black 1 is a critical point"
        );
        assert_eq!(
            fix("Ч.1 предотвращает атаку Б.А", "C.1 prevents the attack at B.A"),
            "Black 1 prevents the attack at White A"
        );
        // no marker in the source, nothing to do: B2 stays a coordinate
        assert_eq!(fix("Black plays B2", "Black plays B2"), "Black plays B2");
    }

    #[test]
    fn spanish_feedback_is_translated() {
        assert_eq!(fix("", "Correcto"), "Correct");
        assert_eq!(fix("", "Incorrecto, try again"), "Incorrect, try again");
    }
}
