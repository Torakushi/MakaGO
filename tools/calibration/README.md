# How Maka's strength was calibrated

Maka plays with the small b6 KataGo network. Her strength knob is not the
search depth: below dan she picks her move by sampling the raw policy with
a temperature, at dan level she mixes in the searched best move with a
growing probability. Every number in `app/lib/domain/maka_bot.dart` comes
from the measurements below, about 3000 games played on a laptop on
2026-08-23 and 24. The scripts and the raw counts are in this folder.

Two different things had to be measured, and they need different
instruments:

- the SPACING, that one rank of label is worth one rank of strength. Maka
  against Maka answers that, an elo gap between two settings is exact.
- the ANCHOR, that the label "12k" means what a human calls 12k. Self play
  cannot answer it. The KataGo human SL model can: it is trained on real
  ranked human games, so its `rank_12k` policy moves like an actual 12k.
  The model is too heavy and too unclearly licensed to ship, but nothing
  stops us playing against it on a desk machine.

## Step 1: the shape of the curve (self play, 9x9)

`ladder_bench.py`, 30 games per pair, colors alternated. Results in
`ladder_results.json`. Four iterations:

1. First guess (t slope 0.05, dan = search top move at 64 visits): the kyu
   bands separate, but rank 31 beats rank 29 in 28-30 games out of 30. Two
   ranks weighing like ten: a cliff at the dan switch.
2. Lower visits at the switch: still 100%. The cliff is not the visit
   count, it is sampling versus never blundering.
3. Sharpening the policy towards its argmax instead: saturates. The b6
   policy is already sharp, at t 0.4 she nearly plays her instinct's best
   move anyway, so rank 31 fell back to 43% against rank 29.
4. Probability mix (chance q of playing the searched best move, else
   sampling): 60% / 80% / 50% between neighbours, no wall left. Kept, and
   `searchShare` in the app is that mix.

## Step 2: the anchor (960 games against humanSL, 19x19)

`overnight_bench.py` plays Maka at rank R against the human profile with
the same label, 64 games per anchor, every second rank from 20k to 9d.
Maka uses the exact app curve, the human side samples `humanPolicy` at
temperature 1. Results in `anchor_results_v1.json`: honest in the middle
(8k to 3d, 47% to 67%), too weak at the bottom (19% to 27% from 20k to
12k), too strong at 5d (83%).

Corrected constants, then validated by a 360-game round
(`anchor_results_v2.json`): `t = 0.455 + (29-rank)*0.062` and
`searchShare = 0.3 + (rank-30)*0.12`.

## Step 3: pool the games instead of fitting a formula

The 12k to 20k band still would not close, and solving each anchor on its
own made it worse (that bench also ran two rounds with the correction sign
inverted, those games are still in `lowband_results.json`, they are valid
measurements of the temperatures they were played at). The fix was to stop
fitting a formula: every game ever played says "at temperature t she is
worth this rank", so pool them all, smooth, and read the temperatures off
the curve. The pooled curve is clean and log shaped, and it killed an
earlier wrong conclusion of ours: there is no floor. At t 1.63 she is a
22k, at t 1.9 a 24k, the response just flattens out slowly.

A 288-game confirmation across the whole kyu scale then showed exactly
where the table was honest:

| label | Maka's score | verdict |
|---|---|---|
| 1k | 52% | honest |
| 4k | 60% | honest |
| 8k | 56% | honest |
| 12k | 54% | honest |
| 16k | 31% | about 1.5 rank off |
| 20k | 19% | about 2.5 ranks off |

## Step 4: why the bottom resisted, and the fix

The raw counts hold the answer. At nearly the same temperature Maka scores
22% against `rank_20k` and 20% against `rank_18k`, two profiles supposed
to be two ranks apart. At t 1.4 she scores 50% against `rank_18k` but 17%
against `rank_16k`. The human model's weak profiles do not form an even
ladder, they compress, which is not surprising: few games by real 20k
players are recorded anywhere. Below 12k we were measuring their spacing,
not ours.

So the bottom of the scale is spaced by self play, hung on the 12k point
the human model did confirm. Playing every weak temperature directly
against that anchor saturates at 98-100% (`spacing_results.json`), so
`chain_bench.py` measures a chain of adjacent temperatures instead, 60
games per link, and adds the gaps up:

| link | strong side wins | step | rank reached |
|---|---|---|---|
| 1.079 → 1.300 | 87% | 3.3 | 15k |
| 1.300 → 1.500 | 87% | 3.3 | 18k |
| 1.500 → 1.700 | 95% | 5.1 | 24k |
| 1.700 → 1.900 | 82% | 2.6 | 26k |
| 1.900 → 2.150 | 80% | 2.4 | 29k |
| 2.150 → 2.450 | 78% | 2.2 | 31k |

Interpolating that ladder in log temperature gives the shipped table
(`final_table.json`): 12k and stronger anchored against humans, weaker
ranks spaced by self play from the 12k anchor.

That still rests on a claim about someone else's model, so it was tested
head on. Playing the human profiles against each other would take a night
(both sides need the heavy net), but strength has a cheaper proxy: the
points a move throws away, judged by a real search. `pointloss_bench.py`
sampled one move per profile on 38 positions and judged each at 120
visits (`pointloss_results.json`):

| profile | mean points lost | median |
|---|---|---|
| rank_20k | 4.38 | 2.78 |
| rank_18k | 3.99 | 3.05 |
| rank_16k | 3.93 | 2.56 |
| rank_12k | 3.81 | 2.27 |
| rank_8k | 3.08 | 1.08 |

Eight ranks from 20k to 12k move the mean by 13%, and the 18k profile
loses more than the 20k one by median. Four ranks from 12k to 8k halve the
median. The weak end of that ladder is compressed, so the 19% Maka scores
against `rank_20k` measures the instrument, not her. The shipped table
stands.

## Honest limits

- The bottom half of the scale is internally spaced, not externally
  anchored. If the 12k anchor is off by a rank, everything below shifts
  with it.
- The human SL model is a model of humans, not humans. Read the whole
  scale as honest to about one rank.
- 48 to 64 games per point is a 95% interval of roughly plus or minus 13%,
  so anything between 40% and 60% counts as on target here.
- None of this says whether Maka's MISTAKES feel human. Sampling a small
  network hot scatters stones sometimes. Real games are the only judge,
  and the ladder in the app adjusts her to the player anyway: the labels
  are a courtesy, the 50% point is what the player actually meets.

## What is in this folder

| file | what it is |
|---|---|
| `ladder_bench.py` | step 1, Maka against Maka on 9x9 |
| `overnight_bench.py` | step 2, Maka against the human profiles, 19x19 |
| `lowband_bench.py` | step 3, the self correcting rounds on the low band |
| `spacing_bench.py` | step 4, weak temperatures straight against the anchor, the run that saturates |
| `chain_bench.py` | step 4, the chain of adjacent temperatures that works |
| `pointloss_bench.py` | the check on the human ladder itself |
| `*_results.json` | the counts each of those produced, aggregated |
| `final_table.json` | the shipped temperatures, same numbers as `_kyuTemperature` |

## Redoing it

You need a desktop katago and two networks. The engine:

```sh
git clone https://github.com/lightvector/KataGo
cd KataGo/cpp && cmake -B build -DUSE_BACKEND=EIGEN -DCMAKE_BUILD_TYPE=Release
cmake --build build -j
```

The networks: `b6.bin.gz` is
`g170-b6c96-s175395328-d26788732.bin.gz` on katagoarchive.org (sha-256
`f57fddf4672364d385d6ab177364ab819810d1123e229cb2649c4f337a2160b1`, the
one the app ships), `humanv0.bin.gz` is `b18c384nbt-humanv0.bin.gz` from
the extra networks on katagotraining.org.

Put the binary, both networks under those two names, and KataGo's
`cpp/configs/analysis_example.cfg` in one folder, then:

```sh
CALIB_DIR=/path/to/that/folder python3 ladder_bench.py      # shape
CALIB_DIR=/path/to/that/folder python3 overnight_bench.py   # anchors
CALIB_DIR=/path/to/that/folder python3 chain_bench.py       # spacing
CALIB_DIR=/path/to/that/folder python3 pointloss_bench.py   # the check
```

Without CALIB_DIR they look next to themselves, and they say what is
missing instead of crashing. Every script appends its results as it goes
and resumes where it stopped, so a run can be killed and restarted. Each
one holds its own copy of the strength curve at the top (`bot_visits`,
`bot_temperature`, `search_share`): they were snapshots of
`maka_bot.dart` when they ran, so re-check them against the app before
trusting a new run. A full campaign is a few hours per script on a laptop
with the engine on CPU, and the results are noisy below about 40 games
per point.

The numbers here were produced on an M1 Max, macOS, KataGo v1.18.0 at
commit 398712f, python 3.14.
