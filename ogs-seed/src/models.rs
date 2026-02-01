use serde::Deserialize;

// one page of the collections list endpoint
#[derive(Debug, Deserialize)]
pub struct CollectionPage {
    pub count: u32,
    pub results: Vec<Collection>,
    pub next: Option<String>,
}

#[derive(Debug, Deserialize)]
pub struct Collection {
    pub id: u32,
    pub name: String,
    pub puzzle_count: u32,
    pub rating: f64,
    pub rating_count: u32,
}

// a full puzzle from /puzzles/{id}
#[derive(Debug, Deserialize)]
pub struct PuzzleDetail {
    pub id: u32,
    pub name: String,
    pub rating: f64,
    pub rating_count: u32,
    pub rank: Option<i32>,
    pub puzzle: PuzzleData,
}

// the nested "puzzle" object
#[derive(Debug, Deserialize)]
pub struct PuzzleData {
    pub width: u32,
    pub height: u32,
    pub initial_player: String,
    pub puzzle_description: Option<String>,
    pub initial_state: serde_json::Value,
    pub move_tree: serde_json::Value,
    #[serde(default)]
    pub puzzle_type: Option<String>,
    #[serde(default)]
    pub puzzle_player_move_mode: Option<String>,
    #[serde(default)]
    pub puzzle_opponent_move_mode: Option<String>,
}

// serde_json stops at 128, trees go deeper. serde_stacker grows the stack
pub fn parse_puzzle_detail(body: &str) -> Result<PuzzleDetail, serde_json::Error> {
    let mut de = serde_json::Deserializer::from_str(body);
    de.disable_recursion_limit();
    PuzzleDetail::deserialize(serde_stacker::Deserializer::new(&mut de))
}

// one page of a collection's puzzle list
#[derive(Debug, Deserialize)]
pub struct PuzzleListPage {
    pub next: Option<String>,
    pub results: Vec<PuzzleRef>,
}

#[derive(Debug, Deserialize)]
pub struct PuzzleRef {
    pub id: u32,
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn parses_a_collection_page() {
        let json = r#"{
            "count": 2,
            "results": [
                {
                    "id": 1,
                    "name": "toto",
                    "puzzle_count": 5,
                    "rating": 4.0,
                    "rating_count": 1
                }
            ]
        }"#;
        let page: CollectionPage = serde_json::from_str(json).unwrap();
        assert_eq!(page.results.len(), 1);
        assert_eq!(page.results[0].id, 1);
        assert_eq!(page.results[0].name, "toto");
    }

    #[test]
    fn parses_a_puzzle_detail() {
        let json = r#"{
            "id": 19357,
            "name": "prob1",
            "rating": 4.0,
            "rating_count": 26,
            "collection": { "id": 2571, "name": "c" },
            "has_solution": false,
            "puzzle": {
                "width": 19,
                "height": 19,
                "initial_player": "black",
                "initial_state": { "black": "aa", "white": "bb" },
                "move_tree": {
                    "x": -1,
                    "y": -1,
                    "branches": [ { "x": 0, "y": 0, "correct_answer": true } ]
                }
            }
        }"#;
        let pd: PuzzleDetail = serde_json::from_str(json).unwrap();
        assert_eq!(pd.id, 19357);
        assert_eq!(pd.puzzle.width, 19);
        assert_eq!(pd.puzzle.initial_player, "black");
        assert_eq!(pd.puzzle.move_tree["x"].as_i64(), Some(-1));
        assert_eq!(
            pd.puzzle.move_tree["branches"][0]["correct_answer"].as_bool(),
            Some(true)
        );
    }

    #[test]
    fn parses_a_very_deep_move_tree() {
        // 500 nested branches, way over the default limit of 128
        let mut tree = String::from(r#"{"x":0,"y":0,"correct_answer":true}"#);
        for _ in 0..500 {
            tree = format!(r#"{{"x":1,"y":1,"branches":[{tree}]}}"#);
        }
        let json = format!(
            r#"{{
                "id": 91331,
                "name": "deep",
                "rating": 4.0,
                "rating_count": 30,
                "puzzle": {{
                    "width": 19,
                    "height": 19,
                    "initial_player": "black",
                    "initial_state": {{}},
                    "move_tree": {tree}
                }}
            }}"#
        );

        // the normal parse refuses it, our helper accepts it
        assert!(serde_json::from_str::<PuzzleDetail>(&json).is_err());
        let pd = parse_puzzle_detail(&json).unwrap();
        assert_eq!(pd.id, 91331);
    }

    #[test]
    fn parses_a_puzzle_list_page() {
        let json = r#"{
            "count": 2,
            "next": null,
            "results": [ { "id": 1 }, { "id": 2 } ]
        }"#;
        let page: PuzzleListPage = serde_json::from_str(json).unwrap();
        assert_eq!(page.next, None);
        assert_eq!(page.results.len(), 2);
        assert_eq!(page.results[0].id, 1);
        assert_eq!(page.results[1].id, 2);
    }
}
