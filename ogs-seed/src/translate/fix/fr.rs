// repair rules for the fr rows
use std::sync::LazyLock;

use regex::Regex;

// go terms are masculine in french
const MASC: [&str; 21] = [
    "ko", "tesuji", "miai", "aji", "joseki", "hane", "seki", "sabaki", "kiri", "nakade", "atari",
    "moyo", "dame", "shimari", "keima", "geta", "fuseki", "tenuki", "kikashi", "semeai", "yose",
];
const ADJ: [(&str, &str); 6] = [
    ("belle", "beau"),
    ("bonne", "bon"),
    ("mauvaise", "mauvais"),
    ("grande", "grand"),
    ("petite", "petit"),
    ("seule", "seul"),
];

// how I write go in french. Any model, any run
#[rustfmt::skip]
static GLOSSARY: &[(&str, &str)] = &[
        // headers: one label per field, colour letters are notation.
        // BLACK/WHITE only on a label, never alone in a sentence
        (r"\bBLACK(\s?[A-ZÀ-Þ+\d ]{0,20}:)", "NOIR${1}"),
        (r"\bWHITE(\s?[A-ZÀ-Þ+\d ]{0,20}:)", "BLANC${1}"),
        (
            r"\b(?:RANKING|CLASSEMENT|GRADE|NIVEAU|RANK|RANG)(?:\s+D[EU])?\s+(NOIR|BLANC)\b",
            "RANG ${1}",
        ),
        (r"\b(?:JEUX|GAMES)(\s*:)", "PARTIES${1}"),
        (r"\bParties jouées(\s*:)", "PARTIES${1}"),
        (r"\bVICTOIRES\s+(?:DE\s+|DU\s+)?(NOIR|BLANC)(\s*:)", "${1} A GAGNÉ${2}"),
        (r"\bNOIR GAGNANT(\s*:)", "NOIR A GAGNÉ${1}"),
        (r"\bNOIR GAGNE(\s*:)", "NOIR A GAGNÉ${1}"),
        (r"\bLE (NOIR|BLANC) A GAGNÉ\b", "${1} A GAGNÉ"),
        (r"\bNOIR A GAGNE\b", "NOIR A GAGNÉ"),
        (r"\bANNEE(\s*:)", "ANNÉE${1}"),
        (r"\bRESULTAT(\s*:)", "RÉSULTAT${1}"),
        (r"\b[EÉ]VAL(?:UATION)?(\s*:)", "ÉVALUATION${1}"),
        (r"\bPLACE(\s*:)", "LIEU${1}"),
        (r"\bRESULT(\s*:)", "RÉSULTAT${1}"),
        (r"\bYEAR(\s*:)", "ANNÉE${1}"),
        (r"(RÉSULTAT|ÉVALUATION)(\s*:\s*)G(\s?\+)", "${1}${2}W${3}"),
        // result codes: latin letters, dot decimal, like on OGS
        (r"\bV(\s?\+\s?)([RT]|\d)", "W${1}${2}"),
        (r"\bN(\s?\+\s?)([RT]|\d)", "B${1}${2}"),
        (r"(RÉSULTAT|ÉVALUATION|Résultat)(\s*:\s*)Blanc\s*\+\s*", "${1}${2}W+"),
        (r"(RÉSULTAT|ÉVALUATION|Résultat)(\s*:\s*)Noir\s*\+\s*", "${1}${2}B+"),
        (r"(RÉSULTAT|Résultat)(\s*:\s*)Blanc gagne par (?:komi|territoire)", "${1}${2}W+T"),
        (r"(RÉSULTAT|Résultat)(\s*:\s*)Noir gagne par (?:komi|territoire)", "${1}${2}B+T"),
        (r"\(b\)([^\n]{0,40}?)\(n\)", "(b)${1}(w)"),
        (r"\b([WB]\s?\+\s?\d+),(\d)", "${1}.${2}"),
        // keima is the chess cavalier, never chevalier or cheval
        (r"\bcoup(s?) (?:de |du |d[eu]n )?cheva(?:l|lier)s?\b", "coup${1} de cavalier"),
        (r"\bsaut(s?) (?:de |du |d[eu]n )?cheva(?:l|lier)s?\b", "saut${1} de cavalier"),
        (r"\bapproche(s?) (?:de |du |d[eu]n )?cheva(?:l|lier)s?\b", "approche${1} de cavalier"),
        (r"\bextension(s?) (?:en forme de |de |du )cheva(?:l|lier)s?\b", "extension${1} de cavalier"),
        (r"\battaque(s?) (?:de |du )cheva(?:l|lier)s?\b", "attaque${1} de cavalier"),
        (r"\bgrand cheval\b", "grand cavalier"),
        (r"\bpetit cheval\b", "petit cavalier"),
        (r"\bcavalier volant\b", "grand cavalier"),
        (r"\bcavalier à un point\b", "petit cavalier"),
        (r"\b([Pp])etit chevalier\b", "${1}etit cavalier"),
        (r"\b([Gg])rand chevalier\b", "${1}rand cavalier"),
        (r"\bpetits chevaliers\b", "petits cavaliers"),
        // no chevalier in a go text. cheval and chevaux yes, one source says
        // "Black's horses are now dead"
        (r"\bchevalier(s?)\b", "cavalier${1}"),
        // tiger's mouth is la gueule du tigre
        (r"\bl['’](?:œil|oeil) d[eu] tigre\b", "la gueule du tigre"),
        (r"\b([Uu])n (?:œil|oeil) d[eu] tigre\b", "${1}ne gueule du tigre"),
        (r"\b([Ll])e (?:œil|oeil) d[eu] tigre\b", "${1}a gueule du tigre"),
        (r"\b([Ll])a bouche d[eu] tigre\b", "${1}a gueule du tigre"),
        (r"\b([Uu])ne bouche d[eu] tigre\b", "${1}ne gueule du tigre"),
        (r"\bl['’]ouverture d[eu] tigre\b", "la gueule du tigre"),
        (r"\byeux d[eu] tigre\b", "gueules du tigre"),
        (r"\bbouche d[eu] tigre\b", "gueule du tigre"),
        (r"\b(?:œil|oeil) d[eu] tigre\b", "gueule du tigre"),
        (r"\bouverture (?:en forme d[eu] |d[eu] )tigre\b", "gueule du tigre"),
        // false eye is faux œil
        (r"\bœil factice\b", "faux œil"),
        (r"\boeil factice\b", "faux oeil"),
        (r"\byeux factices\b", "faux yeux"),
        // eyespace
        (r"\bespaces? oculaires?\b", "espace des yeux"),
        (r"\bespace d['’]œil\b", "espace des yeux"),
        // shape names, one rendering each
        (r"\b([Bb])ent [Ff]our in the [Cc]orner\b", "quatre courbé dans le coin"),
        (r"\b([Bb])ent [Ff]our\b", "quatre courbé"),
        (r"\bquatre pliés?\b", "quatre courbé"),
        (r"\b(un|le) pli de quatre\b", "${1} quatre courbé"),
        (r"\bconnexion (?:en|de) bamboo\b", "joint de bambou"),
        (r"\bconnexion (?:en|de) bambou\b", "joint de bambou"),
        (r"\bjonction en bambou\b", "joint de bambou"),
        (r"\bjointure de bambou\b", "joint de bambou"),
        (r"\barticulation (?:de|en) bambou\b", "joint de bambou"),
        (r"\bjoint en bambou\b", "joint de bambou"),
        (r"\bune joint de bambou\b", "un joint de bambou"),
        (r"\bla joint de bambou\b", "le joint de bambou"),
        (r"\bde l['’]enclosure\b", "du shimari"),
        (r"\bà l['’]enclosure\b", "au shimari"),
        (r"\bl['’]enclosure\b", "le shimari"),
        (r"\bune enclosure\b", "un shimari"),
        (r"\bl['’]enclos\b", "le shimari"),
        (r"\benclosures?\b", "shimari"),
        (r"\b([Uu])ne petite enceinte\b", "${1}n petit shimari"),
        (r"\bune enceinte\b", "un shimari"),
        (r"\benceintes?\b", "shimari"),
        (r"\bpoteau en acier\b", "pilier de fer"),
        (r"\b([Ll])a toile\b([^\n]{0,40}(?:captur|pierre|filet|Blanc|Noir))", "${1}e filet${2}"),
        (r"\btoile(s?)\b([^\n]{0,40}(?:captur|pierre|filet|Blanc|Noir))", "filet${1}${2}"),
        (r"\béchiquier\b", "plateau"),
        // move is coup
        (r"\b([LlCc]e|[UuDd]n|[Cc]et|[Cc]haque|[Pp]remier|[Dd]ernier) mouvement\b", "${1} coup"),
        (r"\b([Ll]es|[Dd]es|[Cc]es|[Dd]eux|[Tt]rois) mouvements\b", "${1} coups"),
        (r"\bmouvement (suivant|précédent|correct|gagnant)", "coup ${1}"),
        (r"\bbon mouvement\b", "bon coup"),
        (r"\bmauvais mouvement\b", "mauvais coup"),
        (r"\bmeilleur mouvement\b", "meilleur coup"),
        // section numbers, not clock times
        (r"(?m)^(\s*)(\d)h(\d\d)\b", "${1}${2}.${3}"),
        (r"(?m)^(\s*\d+)\.\s{2,}(\d)", "${1}.${2}"),
        (r"(?m)^(\s*#*\s*)Correctement\.", "${1}Correct."),
        // the batch numbering glued to an answer
        (r"(?m)\s*/?\s*\d+\s?[:;]\s?\|\s?\S*\s*$", ""),
];

// slips of translategemma:27b, not rules
// Other model, other slips: delete this list
#[rustfmt::skip]
static MODEL_SLIPS: &[(&str, &str)] = &[
    (r"\b(?:RANGEMENT|RANQUE)(?:\s+D[EU])?\s+(NOIR|BLANC)\b", "RANG ${1}"),
    (r"\bl['’]œil illusoire\b", "le faux œil"),
    (r"\bœil illusoire\b", "faux œil"),
    (r"\bœil ouvert\b", "faux œil"),
    (r"\bfausses ouvertures\b", "faux yeux"),
    (r"\b([Ff])aux point vital\b", "${1}aux œil"),
    (r"\bfalsifier l['’](œil|oeil)\b", "fausser l'${1}"),
    (r"\bquart plié\b", "quatre courbé"),
    (r"\b4 plié\b", "quatre courbé"),
    (r"\b4 en forme de coude\b", "quatre courbé"),
    (r"\bquatre en forme de coude\b", "quatre courbé"),
    (r"\bforme pliée de quatre\b", "quatre courbé"),
    (r"\bquatre en angle courbé\b", "quatre courbé"),
    (r"\bshima\b", "shimari"),
    (r"\bsimari\b", "shimari"),
    (r"\bshimarés\b", "shimari"),
    (r"\bshimaari\b", "shimari"),
    (r"\bogaima\b", "ogeima"),
    (r"\buttegae shi\b", "uttegaeshi"),
    (r"\butte gaeshi\b", "uttegaeshi"),
    (r#"\bles "nets"\b"#, "les filets"),
    (r"\bnet brisant le bambou\b", "filet brisant le bambou"),
    (r"\bfaire une net\b", "faire un filet"),
    (r"\bagrandant\b", "agrandissant"),
    (r"\bélargant\b", "élargissant"),
    (r"\belargant\b", "elargissant"),
    (r"\bIl ne existe\b", "Il n'existe"),
    (r"\bn['’]est qu une\b", "n'est qu'une"),
    (r"\bnous emparquer\b", "nous emparer"),
    (r"\b([Uu])ne fantastique coup\b", "${1}n coup fantastique"),
    (r"\b([Uu])n simple extension\b", "${1}ne simple extension"),
    (r"\b([Ll])a puzzle\b", "${1}e puzzle"),
    (r"\bLa dernière joseki\b", "Le dernier joseki"),
    (r"\bà ta groupe\b", "à ton groupe"),
    (r"\bson pierre\b", "sa pierre"),
    (r"\bespacées d['’]un case\b", "espacées d'une case"),
    (r"\bTu sacrifices\b", "Tu sacrifies"),
    (r"\bJe le vériferai\b", "Je le vérifierai"),
    (r"\bPlaie dans l['’]autre sens\b", "Plie dans l'autre sens"),
    (r"\bdeuxième vue\b", "deuxième vie"),
    // the komi is not a handicap, they are two different rules
    (r"\bhandicap de (\d+[.,]\d+) komi\b", "komi de ${1}"),
    (r"\b([Uu])n handicap de (\d+[.,]\d+) points?\b", "${1}n komi de ${2} points"),
    (r"\b([Ll])e handicap signifie\b", "${1}e komi signifie"),
    (r"\bLE VEPRE DE NOËL\b", "LA VEILLE DE NOËL"),
    (r"\ble vepre de noël\b", "la veille de Noël"),
    (r"\b([Uu])ne deuxième œil\b", "${1}n deuxième œil"),
    (r"\b([Ll])e petit avalanche\b", "${1}a petite avalanche"),
    (r"\bpoints triangulaires\b", "points marqués d'un triangle"),
    (r"\bpierres triangulées\b", "pierres marquées d'un triangle"),
    (r"\b(Noir|Blanc|noir|blanc) pour (vivre|tuer|jouer)\b", "${1} doit ${2}"),
];

pub fn rules() -> Vec<(Regex, String)> {
    let mut rules: Vec<(Regex, String)> = Vec::new();
    for (pattern, repl) in GLOSSARY.iter().chain(MODEL_SLIPS) {
        rules.push((Regex::new(pattern).expect(pattern), repl.to_string()));
    }
    for term in MASC {
        for (pattern, repl) in [
            (format!(r"\b([Uu])ne {term}\b"), format!("${{1}}n {term}")),
            (format!(r"\b([Cc])ette {term}\b"), format!("${{1}}e {term}")),
            (format!(r"\b([Ll])a {term}\b"), format!("${{1}}e {term}")),
        ] {
            rules.push((Regex::new(&pattern).expect(&pattern), repl));
        }
        for (feminine, masculine) in ADJ {
            let pattern = format!(r"\b([Uu])ne {feminine} {term}\b");
            let repl = format!("${{1}}n {masculine} {term}");
            rules.push((Regex::new(&pattern).expect(&pattern), repl));
        }
    }
    rules
}

// named so fix can count them
pub const FUNCTIONS: &[(&str, super::Pass)] = &[
    ("un net", |_, text| un_net(text)),
    ("task line", instruction),
    ("tsuke", tsuke),
    ("code letters", code_letters),
    ("credit letters", credit_letters),
    ("killing eyes", killing_eyes),
    ("from source", from_source),
    ("russian colours", |source, text| {
        super::russian_colours(source, text, "Noir", "Blanc")
    }),
    ("colours", |_, text| colours(text)),
    // last: it repairs the articles the swaps above leave behind
    ("elision", |_, text| elision(text)),
];

#[cfg(test)]
pub fn apply(rules: &[(Regex, String)], source: &str, text: &str) -> String {
    super::apply(rules, FUNCTIONS, source, text, &mut Vec::new())
}

// "Black to live" is a task, "Noir vit" reads as the answer. The source
// decides
#[rustfmt::skip]
const TASKS: &[(&str, &str, &str)] = &[
    ("live", "vit", "vivre"),
    ("kill", "tue", "tuer"),
    ("die", "meurt", "mourir"),
    ("play", "joue", "jouer"),
    ("connect", "connecte", "connecter"),
    ("invade", "envahit", "envahir"),
    ("reduce", "réduit", "réduire"),
    ("survive", "survit", "survivre"),
    ("win", "gagne", "gagner"),
    ("capture", "capture", "capturer"),
];

// the task in the source, then the statement in the answer, then the fix
static TASK_RULES: LazyLock<Vec<(Regex, Regex, String)>> = LazyLock::new(|| {
    TASKS
        .iter()
        .map(|(english, present, infinitive)| {
            (
                Regex::new(&format!(
                    r"(?i)\b(?:black|white)\s+(?:first\s+)?to\s+{english}\b"
                ))
                .unwrap(),
                // only where the task line sits: at the start of a line, or
                // right after a heading mark or a colon. Mid sentence it is a
                // subordinate clause ("si Noir joue à B"), which must not
                // change
                Regex::new(&format!(
                    r"(?m)(^|[#*\s]*[:>]\s*)((?:[Ll]e )?(?:Noir|Blanc|noir|blanc))\s+{present}\b"
                ))
                .unwrap(),
                format!("${{1}}${{2}} doit {infinitive}"),
            )
        })
        .collect()
});

fn instruction(source: &str, text: &str) -> String {
    let mut fixed = text.to_string();
    for (asked, said, doit) in TASK_RULES.iter() {
        if !asked.is_match(source) {
            continue;
        }
        fixed = said.replace_all(&fixed, doit.as_str()).into_owned();
    }
    fixed
}

// the model writes tsuke for "attaches", but not for "attachment" or
// "attaching": there it just writes attachement, attachant
static TSUKE_IN_SOURCE: LazyLock<Regex> =
    LazyLock::new(|| Regex::new(r"(?i)\battach(es|ed|ing|ment|ments|s)?\b").unwrap());

// nouns first, the verb rules would eat their article
static TSUKE_SWAPS: LazyLock<Vec<(Regex, &'static str)>> = LazyLock::new(|| {
    [
        (r"\bà l'attachements?\b", "au tsuke"),
        (r"\bde l'attachements?\b", "du tsuke"),
        (r"\b([Ll])'attachements?\b", "${1}e tsuke"),
        (r"\b([Ll])'attaches?\b", "${1}e tsuke"),
        (r"\bd'attachements?\b", "de tsuke"),
        (r"\b([Uu])ne? attachements?\b", "${1}n tsuke"),
        (r"\b([Uu])ne attaches?\b", "${1}n tsuke"),
        (r"\b([LlDdCc]es) attachements\b", "${1} tsuke"),
        (r"\b([Ll]a|[Cc]ette) attache\b", "${1} tsuke"),
        (r"\battachements?\b", "tsuke"),
        // then the verb, which needs a verb in front of the term
        (r"\bs'attacher\b", "jouer tsuke"),
        (r"\battacher\b", "jouer tsuke"),
        (r"\bs'attachant\b", "jouant tsuke"),
        (r"\battachant\b", "jouant tsuke"),
        (r"\bs'attachent\b", "jouent tsuke"),
        (r"\battachent\b", "jouent tsuke"),
        (r"\bs'attache\b", "joue tsuke"),
        (r"\battache\b", "joue tsuke"),
        (r"\bs'est attaché\b", "a joué tsuke"),
        (r"\battaché\b", "joué tsuke"),
        // same words starting a sentence, they keep the capital
        (r"\bAttachements?\b", "Tsuke"),
        (r"\bAttachment\b", "Tsuke"),
    ]
    .into_iter()
    .map(|(pattern, repl)| (Regex::new(pattern).expect(pattern), repl))
    .collect()
});

fn tsuke(source: &str, text: &str) -> String {
    if !TSUKE_IN_SOURCE.is_match(source) {
        return text.to_string();
    }
    outside_urls(text, tsuke_words)
}

fn tsuke_words(part: &str) -> String {
    let mut fixed = part.to_string();
    for (pattern, repl) in TSUKE_SWAPS.iter() {
        fixed = pattern.replace_all(&fixed, *repl).into_owned();
    }
    fixed
}

// the source names the thing, so the french word is not a guess
#[rustfmt::skip]
const FROM_SOURCE: &[(&str, &[(&str, &str)])] = &[
    ("Making Life", &[(
        r"Section (\d+) - (?:Créer la vie|Création de vie|Création de la vie|Créer une vie|Créer de la vie|Se faire la vie|Créer une forme vivante|Créer un territoire vivant|Créer un groupe vivant|Se créer une base|Créer une base|Faire la vie|Se faire vivre|Faire vivre un groupe|Faire vivre des groupes)",
        "Section ${1} - Faire vivre",
    )]),
    ("Destroying Eyes", &[(r"Destruction des yeux", "Détruire les yeux")]),
    ("Killing Eyes", &[
        (r"Les yeux qui tuent", "Tuer les yeux"),
        (r"Tuer les yeux tueurs", "Tuer les yeux"),
        (r"Killing Eyes", "Tuer les yeux"),
    ]),
    (r"Failure \d", &[(r"\b(?:Erreur|Défaite|Problème|Échec au lancer) (\d+)\.", "Échec ${1}.")]),
    (r"Black's move\s*$", &[
        (r"\bAu tour des Noirs de jouer\b", "Le coup de Noir"),
        (r"\bMouvement de Noir\b", "Le coup de Noir"),
        (r"\bLe coup de noir\b", "Le coup de Noir"),
    ]),
    // marked with a triangle, not triangle-shaped. Longest forms first
    (r"(?i)triangl", &[
        (r"\b([Pp])ierres(( blanches| noires)?) (?:triangulaires|triangulées) marquées\b", "${1}ierres${2} marquées d'un triangle"),
        (r"\b([Pp])ierre(( blanche| noire)?) (?:triangulaire|triangulée) marquée\b", "${1}ierre${2} marquée d'un triangle"),
        (r"\b([Pp])ierres(( blanches| noires)?) (?:triangulaires|triangulées)\b", "${1}ierres${2} marquées d'un triangle"),
        (r"\b([Pp])ierre(( blanche| noire)?) (?:triangulaire|triangulée)\b", "${1}ierre${2} marquée d'un triangle"),
        (r"\bpositions (?:triangulées|triangulaires)\b", "positions marquées d'un triangle"),
        (r"\bposition (?:triangulée|triangulaire)\b", "position marquée d'un triangle"),
        (r"\bpoint (?:triangulaire|triangulé)\b", "point marqué d'un triangle"),
        (r"\bcoup (?:triangulaire|triangulé)\b", "coup marqué d'un triangle"),
    ]),
    // no "groupe carré": a square-shaped group really is one
    (r"(?i)squared?", &[
        (r"\bpierres carrées\b", "pierres marquées d'un carré"),
        (r"\blibertés carrées\b", "libertés marquées d'un carré"),
    ]),
    (r"(?i)\bgame\b", &[
        (r"\bjeu (\d+)\b", "partie ${1}"),
        (r"\bfin du jeu\b", "fin de la partie"),
        (r"\b([Ll])e jeu est terminé\b", "${1}a partie est terminée"),
    ]),
    // a nakade is counted in points
    (r"[0-9０-９一二三四五六]目(中手|ナカデ)", &[(
        r"\bnakade (?:à|de|en|des|avec) (\d+|un|deux|trois|quatre|cinq|six) (?:yeux|œil|oeil|espaces?|mailles?|pierres?|cases?)",
        "nakade de ${1} points",
    )]),
    (r"隅の(マガリ|曲がり)四目", &[
        (r"magari (?:à |de |en )?quatre (?:yeux|points)(?: dans le coin)?", "quatre courbé dans le coin"),
        (r"hane (?:de |en )quatre points dans le coin", "quatre courbé dans le coin"),
    ]),
    // the korean life-and-death labels, whole row each time, like in en.rs
    (r"^흑선백사$", &[(r"(?s)^.*$", "Noir joue, Blanc meurt.")]),
    (r"^백선흑사$", &[(r"(?s)^.*$", "Blanc joue, Noir meurt.")]),
    (r"^흑선활$", &[(r"(?s)^.*$", "Noir joue et vit.")]),
    (r"^흑선패$", &[(r"(?s)^.*$", "Noir joue, ko.")]),
    (r"^백선패$", &[(r"(?s)^.*$", "Blanc joue, ko.")]),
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

fn from_source(source: &str, text: &str) -> String {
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

// the swaps above leave the elided article behind, "l'échiquier" gave "l'plateau"
const OURS: &str = "plateau|tsuke|shimari|filet|cavalier|joint";

static ELISION: LazyLock<Vec<(Regex, String)>> = LazyLock::new(|| {
    [
        (
            format!(r"\b([Ll])['’](\s*«\s*)?({OURS})\b"),
            "${1}e ${2}${3}",
        ),
        (format!(r"\bd['’]({OURS})\b"), "de ${1}"),
        (format!(r"\bà le ({OURS})\b"), "au ${1}"),
        (format!(r"\bde le ({OURS})\b"), "du ${1}"),
    ]
    .into_iter()
    .map(|(pattern, repl)| (Regex::new(&pattern).expect(&pattern), repl.to_string()))
    .collect()
});

fn elision(text: &str) -> String {
    let mut fixed = text.to_string();
    for (pattern, repl) in ELISION.iter() {
        fixed = pattern.replace_all(&fixed, repl.as_str()).into_owned();
    }
    fixed
}

// "un net" becomes "un filet", but "un net." ends an english sentence
static UN_NET: LazyLock<Regex> = LazyLock::new(|| Regex::new(r"\bun net\b(.?)").unwrap());

fn un_net(text: &str) -> String {
    UN_NET
        .replace_all(text, |caps: &regex::Captures| {
            if &caps[1] == "." {
                caps[0].to_string()
            } else {
                format!("un filet{}", &caps[1])
            }
        })
        .into_owned()
}

// the model flips W and B in result codes, take the letters from the source
static RESULT_CODE: LazyLock<Regex> =
    LazyLock::new(|| Regex::new(r"\b([WB])(\s?\+\s?)([RT]|\d+\.?\d*)").unwrap());

fn code_letters(source: &str, text: &str) -> String {
    let code = &*RESULT_CODE;

    let mut want: Vec<String> = Vec::new();
    for caps in code.captures_iter(source) {
        want.push(caps[1].to_string());
    }
    let mut got: Vec<String> = Vec::new();
    for caps in code.captures_iter(text) {
        got.push(caps[1].to_string());
    }
    if want.is_empty() || want.len() != got.len() || want == got {
        return text.to_string();
    }

    let mut fixed = String::new();
    let mut last = 0;
    for (nth, caps) in code.captures_iter(text).enumerate() {
        let whole = caps.get(0).unwrap();
        fixed.push_str(&text[last..whole.start()]);
        fixed.push_str(&want[nth]);
        fixed.push_str(&caps[2]);
        fixed.push_str(&caps[3]);
        last = whole.end();
    }
    fixed.push_str(&text[last..]);
    fixed
}

// "Takagawa (w) vs Shimamura (b)": the letter says who had white, the model
// flips them. Recopied from the source, like the result codes
static CREDIT: LazyLock<Regex> =
    LazyLock::new(|| Regex::new(r"([A-Z][\w.'-]+(?: [\w.'-]+){0,3})\s*\(([wb])\)").unwrap());

fn credit_letters(source: &str, text: &str) -> String {
    let mut fixed = text.to_string();
    for caps in CREDIT.captures_iter(source) {
        let (name, letter) = (&caps[1], &caps[2]);
        let wrong = if letter == "w" { "b" } else { "w" };
        let pattern = format!(r"{}\s*\({wrong}\)", regex::escape(name));
        let re = Regex::new(&pattern).unwrap();
        fixed = re
            .replace_all(&fixed, format!("{name} ({letter})"))
            .into_owned();
    }
    fixed
}

// a "Killing Eyes" section is about killing, not making eyes
static MAKING_EYES: LazyLock<Regex> = LazyLock::new(|| {
    Regex::new(
        r"(?i)\b(?:Cré(?:ation|er)|Faire|Former|Formation|Compter|Comptage)[^\n]{0,12}(?:d[eu']s? ?|les )?(?:yeux|œil|oeil)",
    )
    .unwrap()
});

fn killing_eyes(source: &str, text: &str) -> String {
    if !source.to_lowercase().contains("killing eyes") {
        return text.to_string();
    }
    MAKING_EYES.replace_all(text, "Tuer les yeux").into_owned()
}

// english colour words in a french row. Urls stay as they are
static ENGLISH_WORDS: LazyLock<Regex> = LazyLock::new(|| {
    Regex::new(r"(?i)\b(the|is|are|and|with|this|that|you|your|of|to|not|but|if|it|will)\b")
        .unwrap()
});
static FRENCH_WORDS: LazyLock<Regex> = LazyLock::new(|| {
    Regex::new(r"(?i)\b(le|la|les|un|une|des|du|de|est|et|ne|pas|avec|dans|pour|sur|que|qui|joue|tu|ton)\b")
        .unwrap()
});
static COLOUR_WORDS: LazyLock<Vec<(Regex, &'static str)>> = LazyLock::new(|| {
    [
        ("Black", "Noir"),
        ("White", "Blanc"),
        ("black", "noir"),
        ("white", "blanc"),
    ]
    .into_iter()
    .map(|(from, to)| (Regex::new(&format!(r"\b{from}\b")).unwrap(), to))
    .collect()
});

fn colours(text: &str) -> String {
    // skip english rows, the guard handles them
    if ENGLISH_WORDS.find_iter(text).count() > 2 || !FRENCH_WORDS.is_match(text) {
        return text.to_string();
    }

    outside_urls(text, colour_words)
}

// a url is data: "gomagic.org/lessons/attaching-is-bad" must survive
static URL: LazyLock<Regex> = LazyLock::new(|| Regex::new(r"https?://\S+").unwrap());

fn outside_urls(text: &str, rewrite: fn(&str) -> String) -> String {
    let mut out = String::new();
    let mut last = 0;
    for found in URL.find_iter(text) {
        out.push_str(&rewrite(&text[last..found.start()]));
        out.push_str(found.as_str());
        last = found.end();
    }
    out.push_str(&rewrite(&text[last..]));
    out
}

fn colour_words(part: &str) -> String {
    let mut done = part.to_string();
    for (pattern, to) in COLOUR_WORDS.iter() {
        done = pattern.replace_all(&done, *to).into_owned();
    }
    done
}

#[cfg(test)]
mod tests {
    use super::*;

    fn apply(text: &str) -> String {
        apply_with("", text)
    }

    fn apply_with(source: &str, text: &str) -> String {
        super::apply(&rules(), source, text)
    }

    #[test]
    fn headers_get_one_label_each() {
        assert_eq!(apply("RANKING DU NOIR : 6k"), "RANG NOIR : 6k");
        assert_eq!(apply("GRADE BLANC : 2d"), "RANG BLANC : 2d");
        assert_eq!(apply("JEUX : 2"), "PARTIES : 2");
        assert_eq!(apply("ÉVAL : W+R"), "ÉVALUATION : W+R");
        assert_eq!(apply("EVAL: B+R"), "ÉVALUATION: B+R");
        assert_eq!(apply("PLACE : Japon"), "LIEU : Japon");
        assert_eq!(apply("NOIR A GAGNE : 44 %"), "NOIR A GAGNÉ : 44 %");
        assert_eq!(apply("RANG NOIR : 6k"), "RANG NOIR : 6k");
        assert_eq!(apply("RANQUE NOIR : 6k"), "RANG NOIR : 6k");
    }

    #[test]
    fn english_colours_change_on_a_header_only() {
        // a label still feeds the header rules
        assert_eq!(apply("RANK BLACK : 6k"), "RANG NOIR : 6k");
        assert_eq!(apply("WHITE RANK: 2d"), "BLANC RANK: 2d");
        assert_eq!(apply("BLACK WINS : 44 %"), "NOIR WINS : 44 %");
        // the bare word is left alone, the guard drops english rows
        assert_eq!(apply("BLACK TO PLAY"), "BLACK TO PLAY");
        assert_eq!(apply("BLACK is dead: see A"), "BLACK is dead: see A");
    }

    #[test]
    fn result_codes_keep_letters_and_dots() {
        assert_eq!(apply("RÉSULTAT : V+T"), "RÉSULTAT : W+T");
        assert_eq!(apply("RÉSULTAT : N+5,5"), "RÉSULTAT : B+5.5");
        assert_eq!(apply("ÉVALUATION : Blanc +0,5"), "ÉVALUATION : W+0.5");
        assert_eq!(apply("W+1,5 et B+0,5"), "W+1.5 et B+0.5");
    }

    #[test]
    fn go_terms_get_their_french_name() {
        assert_eq!(apply("un coup de chevalier"), "un coup de cavalier");
        assert_eq!(apply("approches de cheval"), "approches de cavalier");
        assert_eq!(apply("l'œil du tigre"), "la gueule du tigre");
        assert_eq!(apply("Un œil de tigre"), "Une gueule du tigre");
        assert_eq!(apply("espace oculaire"), "espace des yeux");
        assert_eq!(apply("de l'enclosure"), "du shimari");
        assert_eq!(apply("une enceinte"), "un shimari");
        assert_eq!(
            apply("bent four dans le coin"),
            "quatre courbé dans le coin"
        );
        assert_eq!(apply("jonction en bambou"), "joint de bambou");
    }

    #[test]
    fn genders_are_masculine() {
        assert_eq!(apply("une tesuji"), "un tesuji");
        assert_eq!(apply("Cette ko"), "Ce ko");
        assert_eq!(apply("la joseki"), "le joseki");
        assert_eq!(apply("une belle tesuji"), "un beau tesuji");
        assert_eq!(apply("Une bonne hane"), "Un bon hane");
    }

    #[test]
    fn recurring_headers_get_one_rendering() {
        assert_eq!(
            apply_with(
                "Section 1 - Making Life. 117 problems.",
                "Section 1 - Création de vie. 117 problèmes."
            ),
            "Section 1 - Faire vivre. 117 problèmes."
        );
        assert_eq!(
            apply_with("Section 1 - Making Life.", "Section 1 - Se créer une base."),
            "Section 1 - Faire vivre."
        );
        assert_eq!(apply_with("Failure 4. Ko", "Problème 4. Ko"), "Échec 4. Ko");
        assert_eq!(
            apply_with("Section 3 - Killing Eyes", "Section 3 - Les yeux qui tuent"),
            "Section 3 - Tuer les yeux"
        );
        // no marker in the source, nothing moves
        assert_eq!(
            apply_with("Problem 4. Ko", "Problème 4. Ko"),
            "Problème 4. Ko"
        );
    }

    #[test]
    fn russian_colour_letters_come_back_in_french() {
        assert_eq!(
            apply_with(
                "Ход Ч.1 — критический пункт",
                "Le coup C.1 est le point critique"
            ),
            "Le coup Noir 1 est le point critique"
        );
        assert_eq!(
            apply_with(
                "Ч.1 предотвращает атаку Б.А",
                "C.1 empêche l'attaque en B.A"
            ),
            "Noir 1 empêche l'attaque en Blanc A"
        );
        // no marker in the source: B2 stays a coordinate
        assert_eq!(
            apply_with("Black plays B2", "Noir joue en B2"),
            "Noir joue en B2"
        );
    }

    #[test]
    fn marked_stones_are_not_triangle_shaped() {
        assert_eq!(
            apply_with(
                "the two triangled White stones",
                "les deux pierres blanches triangulaires"
            ),
            "les deux pierres blanches marquées d'un triangle"
        );
        assert_eq!(
            apply_with("The triangled position", "La position triangulée"),
            "La position marquée d'un triangle"
        );
        assert_eq!(
            apply_with(
                "after the square liberties are filled",
                "après que les libertés carrées"
            ),
            "après que les libertés marquées d'un carré"
        );
        assert_eq!(
            apply_with(
                "the triangle marked stone",
                "la pierre triangulaire marquée"
            ),
            "la pierre marquée d'un triangle"
        );
        assert_eq!(
            apply_with(
                "an empty triangle is bad shape",
                "un triangle vide est une mauvaise forme"
            ),
            "un triangle vide est une mauvaise forme"
        );
        assert_eq!(
            apply_with(
                "White's square-shaped group looks alive",
                "le groupe carré de Blanc semble vivant"
            ),
            "le groupe carré de Blanc semble vivant"
        );
    }

    #[test]
    fn a_played_game_is_une_partie() {
        assert_eq!(
            apply_with(
                "vs AlphaGo Master, game 11",
                "contre AlphaGo Master, jeu 11"
            ),
            "contre AlphaGo Master, partie 11"
        );
        assert_eq!(
            apply_with("This is the end of the game.", "Ceci est la fin du jeu."),
            "Ceci est la fin de la partie."
        );
        // "jeu" without a game in the source is left alone
        assert_eq!(
            apply_with("White's play is solid", "Le jeu de Blanc est solide"),
            "Le jeu de Blanc est solide"
        );
    }

    #[test]
    fn a_nakade_is_counted_in_points() {
        assert_eq!(
            apply_with(
                "４目ナカデになり２眼作れません",
                "Cela crée un nakade de 4 yeux."
            ),
            "Cela crée un nakade de 4 points."
        );
        assert_eq!(
            apply_with(
                "３目中手で２眼作れません",
                "Impossible avec un nakade à 3 cases."
            ),
            "Impossible avec un nakade de 3 points."
        );
        // an english source talking points is already right
        assert_eq!(
            apply_with("a three-point nakade", "un nakade de trois points"),
            "un nakade de trois points"
        );
        assert_eq!(
            apply_with(
                "隅のマガリ四目になり黒死",
                "Échec avec magari quatre yeux dans le coin"
            ),
            "Échec avec quatre courbé dans le coin"
        );
        assert_eq!(
            apply_with(
                "隅のマガリ四目で白死",
                "un magari de quatre points dans le coin"
            ),
            "un quatre courbé dans le coin"
        );
    }

    #[test]
    fn the_article_follows_the_word_we_put_in() {
        // the rule replaces the word, the elided article has to go with it
        assert_eq!(apply("un coup sur l'échiquier"), "un coup sur le plateau");
        assert_eq!(apply("le bord de l’échiquier"), "le bord du plateau");
        assert_eq!(apply("en partant de l'enclos"), "en partant du shimari");
        assert_eq!(
            apply_with("attachment", "Réponds à l’attachement"),
            "Réponds au tsuke"
        );
        assert_eq!(
            apply_with("attachment", "une dette sur l'« attachement »"),
            "une dette sur le « tsuke »"
        );
        // a word the rules did not put there keeps its elision
        assert_eq!(apply("l'échelle de Noir"), "l'échelle de Noir");
        assert_eq!(apply("l'aji reste"), "l'aji reste");
    }

    #[test]
    fn net_keeps_the_english_sentence_endings() {
        assert_eq!(apply("faire un net ici"), "faire un filet ici");
        assert_eq!(apply("catch in un net."), "catch in un net.");
        assert_eq!(
            apply("la toile capture les pierres"),
            "le filet capture les pierres"
        );
    }

    #[test]
    fn moves_are_coups() {
        assert_eq!(apply("le mouvement gagnant"), "le coup gagnant");
        assert_eq!(apply("Ce mouvement est bon"), "Ce coup est bon");
        assert_eq!(apply("les mouvements de Noir"), "les coups de Noir");
        assert_eq!(apply("en mouvement constant"), "en mouvement constant");
    }

    #[test]
    fn junk_tails_and_section_numbers() {
        assert_eq!(apply("Blanc vit en seki.\n29;|'"), "Blanc vit en seki.");
        assert_eq!(apply("Zut...\n7:|D"), "Zut...");
        assert_eq!(apply("5h30 Vie et Mort"), "5.30 Vie et Mort");
        assert_eq!(apply("dure 2h30 en tout"), "dure 2h30 en tout");
    }

    #[test]
    fn code_letters_follow_the_source() {
        assert_eq!(
            apply_with("EVAL: W+2.5", "ÉVALUATION : B+2.5"),
            "ÉVALUATION : W+2.5"
        );
        assert_eq!(
            apply_with(
                "RESULT: W+R\nEVAL: B+1.5",
                "RÉSULTAT : B+R\nÉVALUATION : B+1.5"
            ),
            "RÉSULTAT : W+R\nÉVALUATION : B+1.5"
        );
        assert_eq!(
            apply_with("EVAL: B+0.5", "ÉVALUATION : B+0.5"),
            "ÉVALUATION : B+0.5"
        );
    }

    #[test]
    fn a_task_stays_a_task() {
        assert_eq!(
            apply_with("Black to live.", "Noir vit."),
            "Noir doit vivre."
        );
        assert_eq!(
            apply_with(
                "#Black to live unconditionally.",
                "Noir vit inconditionnellement."
            ),
            "Noir doit vivre inconditionnellement."
        );
        assert_eq!(
            apply_with("White to kill.", "Le blanc tue."),
            "Le blanc doit tuer."
        );
        assert_eq!(
            apply_with("Black first to connect", "Noir connecte en premier"),
            "Noir doit connecter en premier"
        );
        // a source that states a result keeps its result
        assert_eq!(
            apply_with("Black lives after A.", "Noir vit après A."),
            "Noir vit après A."
        );
        // and a sentence about another subject is untouched
        assert_eq!(
            apply_with("Black to live.", "Le groupe vit."),
            "Le groupe vit."
        );
        // mid sentence it is a subordinate clause, not the task
        assert_eq!(
            apply_with(
                "Black to play at B.",
                "Si Noir joue à B, Blanc se connecte en A."
            ),
            "Si Noir joue à B, Blanc se connecte en A."
        );
    }

    #[test]
    fn attachment_becomes_tsuke() {
        let src = "White's attachment at 2 becomes the vital point.";
        assert_eq!(
            apply_with(src, "L'attachement de Blanc en 2 devient le point vital."),
            "Le tsuke de Blanc en 2 devient le point vital."
        );
        assert_eq!(
            apply_with(src, "un attachement au ventre"),
            "un tsuke au ventre"
        );
        assert_eq!(apply_with(src, "l'attache de Blanc"), "le tsuke de Blanc");
        assert_eq!(apply_with(src, "Noir attache en 2"), "Noir joue tsuke en 2");
        assert_eq!(
            apply_with(src, "tu pourrais vouloir attacher en 3"),
            "tu pourrais vouloir jouer tsuke en 3"
        );
        assert_eq!(
            apply_with(src, "en s'attachant en Noir 2"),
            "en jouant tsuke en Noir 2"
        );
        assert_eq!(
            apply_with(src, "celles qui s'attachent aux pierres"),
            "celles qui jouent tsuke aux pierres"
        );
        // starting a sentence, the noun keeps its capital
        assert_eq!(
            apply_with(src, "Attachement.\n\nBlanc joue en 1"),
            "Tsuke.\n\nBlanc joue en 1"
        );
        // the elision is not "à le"
        assert_eq!(
            apply_with(src, "en réponse à l'attachement"),
            "en réponse au tsuke"
        );
        assert_eq!(
            apply_with(src, "la dette de l'attachement"),
            "la dette du tsuke"
        );
        assert_eq!(
            apply_with(src, "les attachements sont mauvais"),
            "les tsuke sont mauvais"
        );
        // a source that does not name the move is left alone
        assert_eq!(
            apply_with(
                "Black connects at 1.",
                "Noir attache une corde à la fenêtre"
            ),
            "Noir attache une corde à la fenêtre"
        );
        // and a url keeps its words
        assert_eq!(
            apply_with(
                src,
                "Voir https://gomagic.org/lessons/attachement-1 pour la suite"
            ),
            "Voir https://gomagic.org/lessons/attachement-1 pour la suite"
        );
    }

    #[test]
    fn credit_letters_follow_the_source() {
        assert_eq!(
            apply_with(
                "Takagawa (w) vs. Shimamura (b)",
                "Takagawa (b) contre Shimamura (w)"
            ),
            "Takagawa (w) contre Shimamura (b)"
        );
        // already right, untouched
        assert_eq!(
            apply_with("Rin Kaiho (w) vs Kudo (b)", "Rin Kaiho (w) contre Kudo (b)"),
            "Rin Kaiho (w) contre Kudo (b)"
        );
    }

    #[test]
    fn korean_labels_come_from_the_dictionary() {
        assert_eq!(
            apply_with("흑선백사", "Heixianbaisha"),
            "Noir joue, Blanc meurt."
        );
        assert_eq!(apply_with("백선패", "Blanc perd."), "Blanc joue, ko.");
    }

    #[test]
    fn killing_eyes_is_not_making_eyes() {
        assert_eq!(
            apply_with("Section 3 - Killing Eyes", "Section 3 - Création d'yeux"),
            "Section 3 - Tuer les yeux"
        );
        assert_eq!(
            apply_with("Make two eyes", "Créer des yeux"),
            "Créer des yeux"
        );
    }

    #[test]
    fn colours_never_touch_a_url() {
        assert_eq!(
            apply_with("", "Après que Noir a joué, White 5 attaque."),
            "Après que Noir a joué, Blanc 5 attaque."
        );
        assert_eq!(
            apply_with(
                "",
                "Voir le lien https://a.com/black-to-play pour la suite."
            ),
            "Voir le lien https://a.com/black-to-play pour la suite."
        );
        assert_eq!(
            apply_with("", "White is dead and Black will win the corner."),
            "White is dead and Black will win the corner."
        );
    }
}
