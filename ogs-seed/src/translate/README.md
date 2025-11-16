# translate

Puzzle comments come from OGS, mostly in english. This translates them once,
at db build time, with a local model. The app never calls anything: it reads
the `translations` table and falls back to the source text when a row is
missing.

```sh
ollama pull translategemma:27b
cargo run --release -- translate fr     # or ja
cargo run --release -- fix fr           # repair rules alone, translate runs them too
cargo run --release -- lint fr          # guards replayed over the stored rows, read-only
```

## The files

| file | what it does |
|---|---|
| `mod.rs` | the run: prefilter, batches, 4 workers, insert, counters |
| `ollama.rs` | the prompt, the request, parsing the numbered answer |
| `models.rs` | `Lang`: language name, markers, example batch, register |
| `guard.rs` | refuses a bad answer, one function per reason |
| `lint.rs` | the guards replayed over the stored table, read-only |
| `norm.rs` | cleans the html and hashes the text |
| `fix/` | repair rules per language, `fr.rs` and `en.rs` |
| `store.rs` | source texts, schema, insert |
| `pack.rs` | the apk db and the language pack files |

## How a row is stored

The key is `(lang, sha256(cleaned source text))`. No row means "todo", so a
rerun only does what is missing and you can stop the run whenever you want.

`norm::clean` MUST give the same bytes as `_cleanText` in
`app/lib/engine/move_tree.dart`. One space of difference and the app finds
nothing, with no error anywhere. Both sides have tests with the same hardcoded
hex, keep them in sync.

## The prefilter

Three cases never reach the model:

- the text is already in the target language (a french source for the fr run)
- there is nothing to translate: emoji, `B+5`, `A`, or only go terms like `Ko`
- the row already exists

For the en run this skips about 90% of the texts, since most sources are
already english.

## Batches

30 items **or** 6000 characters, whichever comes first. Items are numbered:

```
French
1|Capture the white stone
2|Black to live
```

The model must answer with the same numbers. Pairing goes by number, not by
position, so a skipped item only loses itself.

## Problems I hit, and what fixed them

**The model answered in english.** 😵 Ollama's prompt cache is 8 GB with no
setting to limit it. When it fills up (about 25 minutes in) it starts evicting,
and gemma3 uses sliding window attention, which cannot rebuild a partial
prefix. The model loses the rules and echoes the source back. Fix:
`guard::wrong_language` refuses those answers, and nothing is stored, so the
next run does them again.

**Counting english words was not enough.** Short answers slipped through:
"Kill the group!" has one english word. So the check was turned around: the
answer must PROVE its language (an accent, a small french word, a kana). No
proof plus one foreign word, refused. "Ko" alone proves nothing and is kept.

**Long batches broke the context.** 30 long texts overflowed the 8192 token
window, the server truncated the prompt, and the model lost the rules. Fix: cut
on characters too (`BATCH_CHARS`).

**Answers landed on the wrong row.** The model sometimes skips an item and
renumbers the rest, so every answer after it is shifted. Six blocks of the db
were like this: correct french, wrong position, invisible to every guard. Fix:
`ollama::renumbered` refuses a batch numbered `1..M` when I asked for more.
The 75 damaged rows were deleted by hand. Two detectors found the blocks: one
on the length fit against the neighbours, one on a near copy of a neighbour
source.

**The model gave back my own example.** When it loses the rules it answers
with a line of the example batch. `guard::echoes_the_example` catches it.

**Chess vocabulary everywhere.** gemma is a general model and chess is much
bigger than go in its training data: `board` became "échiquier", `attach`
became "attacher", stones became "pièces". Telling the model not to do it does not
work, naming the exact term does. So the english slang maps to the japanese
term: attach is tsuke, peep is nozoki, cap is boshi, and
so on. Those terms are in `GO_TERMS`, so they survive untouched.

**Seven french labels for one field.** `BLACK RANK:` came back as RANG NOIR,
RANG DU NOIR, RANGEMENT NOIR, GRADE NOIR, RANKING NOIR, CLASSEMENT NOIR,
RANQUE NOIR. Two reasons: the request had no `options`, so ollama used
`temperature 0.8`, and the same header goes through the model hundreds of times
as independent samples. Fix: `temperature 0` and a fixed seed. Three identical
calls now give the same bytes.

**The winner was inverted.** `EVAL: W+2.5` stored as `B+2.5`, on 109 rows.
The result code is notation, not words. `fix/fr.rs` recopies the letters from
the source.

**Register drifted.** The base tutoies, it reads better for teaching. The
prompt only said "same register as the example", and many rows came back in
vous. Fix: `Lang::register()` says
it plainly, and `guard::wrong_register` refuses vous, votre, vos, veuillez and
any `-ez` verb form.

**Sources are weird, and that is fine.** 😄 This one cost the most time. A
review flagged about 2050 rows, and only 786 were real defects. The rest were
faithful translations of odd sources: an author writing "White stretches out on
the bed", a problem series called "Debt Collecting", a source saying "White has
two eyes and is not alive", "Mai was wrong" where Mai is a first name. **Always
read the source before touching a translation.**

## Two kinds of rules in `fix/`

`fix/fr.rs` and `fix/en.rs` hold two lists, worth very different things.

`GLOSSARY` is how I decided to write go: keima is a cavalier, an eyespace is an
espace des yeux, go terms are masculine, a result code keeps its latin letters
and its dot. My choices, true whatever model runs. Argue about those.

`MODEL_SLIPS` is one model on one day: "agrandant", "Je le vériferai", "LE VEPRE
DE NOËL". Already repaired in the db, and only useful if the same model repeats
itself. **Change the model and they are dead weight, delete them.**

The functions next to the lists are worth more than the lists: they read the
source to decide. The code letter is copied from it, `级` without `段` is kyu, `Ч` is
Black. Any translator can get those wrong.

**When to write a rule at all.** Only when the wrong outputs are a short fixed
list and the source can gate them, like `tsuke()`: the model always writes
attachement / attacher / attachant, so about twenty regex cover it. When the
model paraphrases instead, no rule. I measured it on nakade, on the ladder and
on `симари`, and each time the rule reached a third of the rows or broke as many
as it fixed. A family half fixed reads worse than one wrong everywhere. A bad
row costs nothing: delete it, the next run redoes it.

`fix` prints how many rows each rule rewrote. Watch the jumps: a rule that
goes from a few hits to hundreds is a new model habit or a rule too wide, and
the unit tests see neither. `lint <lang>` replays the guards over the stored
rows, so what an older run let in (a vous row, a lost url) shows up without
rereading the table.
## Adding a language

One `Lang` variant in `models.rs`. The compiler then asks for the rest: code,
name, markers, example answers, register. Nothing else to touch.

The repair rules are different: you find them by reading what the model
produced in that language, you cannot write them in advance. Start with no
`fix/<lang>.rs` at all, run, audit, then write the rules you need.

## Server settings that matter

```sh
OLLAMA_KEEP_ALIVE=30m OLLAMA_NUM_PARALLEL=4 OLLAMA_CONTEXT_LENGTH=8192 \
OLLAMA_KV_CACHE_TYPE=q8_0 OLLAMA_FLASH_ATTENTION=1 ollama serve
```

`WORKERS` in `mod.rs` must equal `OLLAMA_NUM_PARALLEL`. The capped context and
the quantized KV cache are not optional on 32 GB: 4 slots at the default 32768
need 10 GB of KV cache and the machine swaps until it is slower than a single
worker. Measured: 11 tokens/s sequential, 18.5 with these settings.

## Watching a run

The progress line counts `stored`, `unanswered` (the model skipped items),
`dropped` (a guard refused) and `failed` (whole batch lost, retried next run).
Every dropped row goes to `drops-<lang>.log` with its reason, so you can see
what the guard refused instead of only counting it.
