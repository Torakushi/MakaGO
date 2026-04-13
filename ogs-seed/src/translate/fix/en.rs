// repair rules for the en rows. The sources here are never english: spanish,
// russian, german, chinese, japanese, korean, thai.
use std::sync::LazyLock;

use regex::Regex;

// how I write go in english. Any model, any run
#[rustfmt::skip]
static GLOSSARY: &[(&str, &str)] = &[
    // the japanese sources all write N目, and 目 is the point
    (r"\b(\d+)([- ])eye nakade\b", "${1}${2}point nakade"),
    (r"\b(\d+)([- ])space nakade\b", "${1}${2}point nakade"),
    (r"\b(two|three|four|five|six|seven)([- ])space nakade\b", "${1}${2}point nakade"),
];

// slips of translategemma:27b, not rules
#[rustfmt::skip]
static MODEL_SLIPS: &[(&str, &str)] = &[
    // "0.  3 dan" for 0.3: the model split the decimal
    (r"(\d)\.\s{2,}(\d)", "${1}.${2}"),
    (r"\bCorrecto\b", "Correct"),
    (r"\bIncorrecto\b", "Incorrect"),
    (r"\bshimaari\b", "shimari"),
    (r"\bsimari\b", "shimari"),
];

pub fn rules() -> Vec<(Regex, String)> {
    let mut rules = Vec::new();
    for (pattern, repl) in GLOSSARY.iter().chain(MODEL_SLIPS) {
        rules.push((Regex::new(pattern).expect(pattern), repl.to_string()));
    }
    rules
}

// named so fix can count them
pub const FUNCTIONS: &[(&str, super::Pass)] = &[
    ("kyu from source", kyu_not_dan),
    ("terms from source", go_terms),
    ("russian colours", russian_colours),
];

#[cfg(test)]
pub fn apply(rules: &[(Regex, String)], source: &str, text: &str) -> String {
    super::apply(rules, FUNCTIONS, source, text, &mut Vec::new())
}

// the source names the term, so the english word is not a guess. No rule for
// nakade or ladder: the model paraphrases them differently on every row
#[rustfmt::skip]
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
    // 吃 is capture, but the word for word chinese gives "eat"
    ("吃", &[
        (r"\bEats\b", "Captures"),
        (r"\beats\b", "captures"),
        (r"\bEat\b", "Capture"),
        (r"\beat\b", "capture"),
        (r"\beaten\b", "captured"),
    ]),
    // the korean life-and-death labels, whole row each time.
    // X선 = X to play, 사 = dies, 활 = lives, 패 = ko
    (r"^흑선백사$", &[(r"(?s)^.*$", "Black to play, White dies.")]),
    (r"^백선흑사$", &[(r"(?s)^.*$", "White to play, Black dies.")]),
    (r"^흑선활$", &[(r"(?s)^.*$", "Black to play and live.")]),
    (r"^흑선패$", &[(r"(?s)^.*$", "Black to play, ko.")]),
    (r"^백선패$", &[(r"(?s)^.*$", "White to play, ko.")]),
    // 黑先/白先 is the problem prompt, not "first". Exact sources only:
    // 黑先手雙活 is 黑 + 先手 + 雙活 and must not match
    (r"^黑先杀白$", &[(r"(?s)^.*$", "Black to play and kill White.")]),
    (r"^白先杀黑$", &[(r"(?s)^.*$", "White to play and kill Black.")]),
    (r"^黑先活$", &[(r"(?s)^.*$", "Black to play and live.")]),
    (r"^白先获利$", &[(r"(?s)^.*$", "White to play and profit.")]),
    (r"^黑先布局优势$", &[(r"(?s)^.*$", "Black to play, opening advantage.")]),
    (r"^黑先 对杀题$", &[(r"(?s)^.*$", "Black to play, capturing race problem.")]),
    // コウになり失敗: becoming a ko IS the failure
    ("コウになり失敗", &[
        (r"The ko failed\.", "It becomes a ko and fails."),
        (r"It failed to (?:make|become) a ko\.", "It becomes a ko and fails."),
    ]),
    // ［希望你能打相應的星數］ asks for a star rating, nothing is played
    (r"星數|星数", &[
        (r"play the corresponding number of stars", "give the corresponding number of stars"),
        (r"the corresponding number of moves", "the corresponding number of stars"),
    ]),
    // ２の一 is the 2-1 point
    (r"２の一", &[(r"\bplays at [12]\b", "plays at the 2-1 point")]),
    // the N目 counter names the nakade size, in points
    (r"[0-9０-９一二三四五六]目(中手|ナカデ)", &[
        (r"\ba nakade (?:at|of|in) (\d+)(?: spaces?)?", "a ${1}-point nakade"),
        (r"\bnakade (?:at|of|in) (\d+)(?: spaces?)?", "${1}-point nakade"),
    ]),
    (r"隅の(マガリ|曲がり)四目", &[
        (r"corner bend four-dot shape", "bent four in the corner"),
        (r"four-space bend(?: in the corner)?", "bent four in the corner"),
        (r"corner magari four(?:-point play)?", "bent four in the corner"),
    ]),
    // 中手 is the nakade, not a middle move
    ("中手", &[
        (r"\b(\w+)-space middle (?:play|move)\b", "${1}-point nakade"),
        (r"\bmiddle (?:play|move)\b", "nakade"),
    ]),
    // angle vide / angle plein are the empty and solid triangle shapes
    (r"(?i)angles? (vides?|pleins?)", &[
        (r"\bempty corners\b", "empty triangles"),
        (r"\bempty corner\b", "empty triangle"),
        (r"\b(?:full|solid) corner\b", "solid triangle"),
        (r"\bFull angle\b", "Solid triangle"),
        (r"\bEmpty angle\b", "Empty triangle"),
        (r"\bangle empty\b", "empty triangle"),
    ]),
    // плотность is thickness
    (r"плотн", &[
        (r"\bdensity\b", "thickness"),
        (r"\bdense\b", "thick"),
    ]),
    (r"(?i)auto[- ]?atari", &[(r"(?i)\bauto[- ]?atari\b", "self-atari")]),
    // "les pierres X" are the stones marked X
    (r"pierres [A-Z]\b", &[(r"\bstones at ([A-Z])\b", "${1} stones")]),
];

type Swaps = Vec<(Regex, &'static str)>;

static FROM_SOURCE_RULES: LazyLock<Vec<(Regex, Swaps)>> = LazyLock::new(|| {
    FROM_SOURCE
        .iter()
        .map(|(marker, swaps)| {
            (
                Regex::new(marker).unwrap(),
                swaps
                    .iter()
                    .map(|(pattern, repl)| (Regex::new(pattern).expect(pattern), *repl))
                    .collect(),
            )
        })
        .collect()
});

fn go_terms(source: &str, text: &str) -> String {
    let mut fixed = text.to_string();
    for (marker, swaps) in FROM_SOURCE_RULES.iter() {
        if !marker.is_match(source) {
            continue;
        }
        for (pattern, repl) in swaps {
            fixed = pattern.replace_all(&fixed, *repl).into_owned();
        }
    }
    fixed
}

// 级 and 級 are kyu, 段 is dan. The model writes dan for both
static KYU: LazyLock<Regex> = LazyLock::new(|| Regex::new(r"(?i)\bkyu\b").unwrap());
// the rank word must sit on a number, "Normal level" is a collection title
static RANK_AFTER_NUMBER: LazyLock<Regex> = LazyLock::new(|| {
    Regex::new(
        r"\b(\d+(?:[.,]\d+)?(?:\s*[-–～~]\s*\d+(?:[.,]\d+)?)?)\s*[- ]?(?:dan|Dan|level|Level|grade|Grade|rank|Rank)s?\b",
    )
    .unwrap()
});
static RANK_BEFORE_NUMBER: LazyLock<Regex> = LazyLock::new(|| {
    Regex::new(r"\b(?:level|Level|grade|Grade|rank|Rank)\s+(\d+(?:[.,]\d+)?)\b").unwrap()
});

fn kyu_not_dan(source: &str, text: &str) -> String {
    if !source.contains('级') && !source.contains('級') {
        return text.to_string();
    }
    if source.contains('段') {
        return text.to_string();
    }
    if KYU.is_match(text) {
        return text.to_string();
    }
    if RANK_AFTER_NUMBER.is_match(text) {
        return RANK_AFTER_NUMBER.replace_all(text, "${1} kyu").into_owned();
    }
    RANK_BEFORE_NUMBER
        .replace_all(text, "${1} kyu")
        .into_owned()
}

fn russian_colours(source: &str, text: &str) -> String {
    super::russian_colours(source, text, "Black", "White")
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
        assert_eq!(
            fix("", "White is dead.  3 stones remain"),
            "White is dead.  3 stones remain"
        );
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
        assert_eq!(
            fix("吃掉全部白棋！", "Eat all the white stones!"),
            "Capture all the white stones!"
        );
        assert_eq!(
            fix("黑吃角", "Black eats the corner"),
            "Black captures the corner"
        );
        // no 吃 in the source: the word keeps its ordinary meaning
        assert_eq!(
            fix("何か食べますか", "Shall we eat something?"),
            "Shall we eat something?"
        );
    }

    #[test]
    fn kyu_comes_from_the_source() {
        assert_eq!(
            fix("普通关卡 8～9级", "Normal level 8-9 dan"),
            "Normal level 8-9 kyu"
        );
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
            fix(
                "欠け眼で2眼作れません",
                "You cannot make two eyes with a shortage of liberties."
            ),
            "You cannot make two eyes with a false eye."
        );
        assert_eq!(
            fix(
                "放り込んで欠け眼にしましょう",
                "Let's throw in and make it a cut point."
            ),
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
            fix(
                "Ч.1 предотвращает атаку Б.А",
                "C.1 prevents the attack at B.A"
            ),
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

    #[test]
    fn prompt_labels_come_from_the_dictionary() {
        assert_eq!(
            fix("흑선백사", "Black sacrifices, White captures."),
            "Black to play, White dies."
        );
        assert_eq!(
            fix("백선패", "White loses by a pawn."),
            "White to play, ko."
        );
        assert_eq!(
            fix("黑先杀白", "Black kills White first"),
            "Black to play and kill White."
        );
        // 黑先手雙活 is 先手, not the prompt: exact match only
        assert_eq!(
            fix(
                "黑先手雙活 Seki by sente",
                "Black has a double life in sente. Seki by sente"
            ),
            "Black has a double life in sente. Seki by sente"
        );
    }

    #[test]
    fn becoming_a_ko_is_the_failure() {
        assert_eq!(
            fix(
                "コウになり失敗 無条件生きの手を探してください",
                "The ko failed. Look for a way to live."
            ),
            "It becomes a ko and fails. Look for a way to live."
        );
        assert_eq!(
            fix("コウになり失敗", "It failed to make a ko."),
            "It becomes a ko and fails."
        );
        // already right, untouched
        assert_eq!(
            fix("コウになり失敗", "It becomes a ko and fails."),
            "It becomes a ko and fails."
        );
    }

    #[test]
    fn shapes_and_labels_from_the_source() {
        assert_eq!(
            fix("Deux angles vides !", "Two empty corners!"),
            "Two empty triangles!"
        );
        assert_eq!(
            fix("Ici, c'est un Angle plein.", "Here, it's a full corner."),
            "Here, it's a solid triangle."
        );
        assert_eq!(
            fix(
                "Чёрные: нейтрализуйте плотность Белых!",
                "Black: neutralize White's density!"
            ),
            "Black: neutralize White's thickness!"
        );
        assert_eq!(
            fix("Estás en auto atari", "You are in auto atari"),
            "You are in self-atari"
        );
        assert_eq!(
            fix(
                "Noir joue et prend les pierres X.",
                "Black plays and captures the stones at X."
            ),
            "Black plays and captures the X stones."
        );
        assert_eq!(
            fix(
                "４目ナカデになり２眼作れません",
                "It becomes a nakade of 4 spaces."
            ),
            "It becomes a 4-point nakade."
        );
        assert_eq!(
            fix(
                "隅のマガリ四目で失敗",
                "Failing with a corner bend four-dot shape."
            ),
            "Failing with a bent four in the corner."
        );
        assert_eq!(
            fix(
                "隅の曲がり四目で白死",
                "White dies with a four-space bend in the corner."
            ),
            "White dies with a bent four in the corner."
        );
        assert_eq!(
            fix(
                "５目中手で２眼作れません。",
                "Two eyes cannot be made with the five-space middle play."
            ),
            "Two eyes cannot be made with the five-point nakade."
        );
        assert_eq!(
            fix(
                "※黒は自ら２の一に打ってしまうと、白は生きてしまいます",
                "If Black plays at 1, White will live!"
            ),
            "If Black plays at the 2-1 point, White will live!"
        );
        // no marker in the source, nothing moves
        assert_eq!(
            fix("White wins the corner", "White takes the empty corner"),
            "White takes the empty corner"
        );
    }
}
