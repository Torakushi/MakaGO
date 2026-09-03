# Are the human SL weak profiles really spaced one rank apart? Instead of
# playing games (too slow, both sides need the heavy net), measure the
# average points each profile throws away per move: that is the standard
# proxy for strength, and it needs two evaluations per position.
import json
import math
import os
import random
import subprocess

# Run it from anywhere: CALIB_DIR points at the folder holding the katago
# binary, analysis_example.cfg and the networks (defaults to this folder).
S = os.environ.get("CALIB_DIR") or os.path.dirname(os.path.abspath(__file__))


def _check_kit(*needed):
    missing = [f for f in needed if not os.path.exists(os.path.join(S, f))]
    if missing:
        raise SystemExit(
            "missing in " + S + ": " + ", ".join(missing)
            + "\nsee README.md, section redoing it"
        )
OUT = f"{S}/pointloss_results.jsonl"
SIZE = 19
KOMI = 7.5
PROFILES = ["rank_20k", "rank_18k", "rank_16k", "rank_12k", "rank_8k"]
POSITIONS = 40
JUDGE_VISITS = 120
COLS = "ABCDEFGHJKLMNOPQRST"


def vertex(i):
    x, y = i % SIZE, i // SIZE
    return f"{COLS[x]}{SIZE - y}"


class Engine:
    def __init__(self):
        self.proc = subprocess.Popen(
            [f"{S}/katago", "analysis", "-config", f"{S}/analysis_example.cfg",
             "-model", f"{S}/b6.bin.gz", "-human-model", f"{S}/humanv0.bin.gz",
             "-override-config",
             "nnCacheSizePowerOfTwo=20,numSearchThreadsPerAnalysisThread=8,"
             "nnMaxBatchSize=8"],
            stdin=subprocess.PIPE, stdout=subprocess.PIPE,
            stderr=subprocess.DEVNULL, text=True)
        self.n = 0

    def q(self, moves, to_play, visits, profile=None, policy=False):
        self.n += 1
        qid = f"q{self.n}"
        d = {"id": qid, "moves": moves, "initialPlayer": to_play,
             "rules": "chinese", "komi": KOMI, "boardXSize": SIZE,
             "boardYSize": SIZE, "maxVisits": visits,
             "includeOwnership": False, "includePolicy": policy}
        if profile:
            d["overrideSettings"] = {"humanSLProfile": profile}
        self.proc.stdin.write(json.dumps(d) + "\n")
        self.proc.stdin.flush()
        while True:
            r = json.loads(self.proc.stdout.readline())
            if r.get("id") == qid:
                return r


def sample(policy, rng):
    e = [(("pass" if i == SIZE * SIZE else vertex(i)), p)
         for i, p in enumerate(policy) if p > 0]
    tot = sum(w for _, w in e)
    draw = rng.random() * tot
    for mv, w in e:
        draw -= w
        if draw <= 0:
            return mv
    return e[-1][0]


def main():
    eng = Engine()
    rng = random.Random(99)
    done = set()
    if os.path.exists(OUT):
        for line in open(OUT):
            r = json.loads(line)
            done.add((r["position"], r["profile"]))
    # positions from a mid strength self play game, sampled every few moves
    moves = []
    positions = []
    for ply in range(POSITIONS * 3):
        color = "B" if ply % 2 == 0 else "W"
        r = eng.q(moves, color, 8, policy=True)
        mv = sample([p if p > 0 else 0 for p in r["policy"]], rng)
        if mv == "pass":
            break
        if ply % 3 == 0 and ply >= 6:
            positions.append((list(moves), color))
        moves.append([color, mv])
    print(f"{len(positions)} positions", flush=True)

    for pi, (mv_list, color) in enumerate(positions):
        judge = eng.q(mv_list, color, JUDGE_VISITS)
        best = {m["move"]: m["scoreLead"] for m in judge["moveInfos"]}
        if not best:
            continue
        # scoreLead is from black's view, the player to move wants it high
        sign = 1 if color == "B" else -1
        top = max(best.values()) if color == "B" else min(best.values())
        for prof in PROFILES:
            if (pi, prof) in done:
                continue
            hr = eng.q(mv_list, color, 1, profile=prof, policy=True)
            mv = sample([p if p > 0 else 0 for p in hr["humanPolicy"]], rng)
            if mv == "pass" or mv not in best:
                # not among the searched candidates: judge it directly
                after = eng.q(mv_list + [[color, mv]],
                              "W" if color == "B" else "B", JUDGE_VISITS)
                val = after["rootInfo"]["scoreLead"]
            else:
                val = best[mv]
            loss = sign * (top - val)
            with open(OUT, "a") as f:
                f.write(json.dumps({"position": pi, "profile": prof,
                                    "move": mv, "loss": loss}) + "\n")
        if pi % 5 == 0:
            print(f"position {pi + 1}/{len(positions)} done", flush=True)

    agg = {}
    for line in open(OUT):
        r = json.loads(line)
        agg.setdefault(r["profile"], []).append(r["loss"])
    print("\naverage points thrown away per move:", flush=True)
    for prof in PROFILES:
        v = agg.get(prof, [])
        if v:
            v2 = sorted(v)
            med = v2[len(v2) // 2]
            print(f"  {prof}: mean {sum(v)/len(v):5.2f}  median {med:5.2f}  "
                  f"over {len(v)} moves", flush=True)
    eng.proc.kill()


_check_kit("katago", "analysis_example.cfg", "b6.bin.gz", "humanv0.bin.gz")
main()
