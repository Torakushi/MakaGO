# Bot-vs-bot matches between maka temperature settings, to map the
# rank -> real strength curve. Mirrors domain/maka_bot.dart exactly.
import json
import math
import os
import random
import subprocess
import sys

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
SIZE = 9
KOMI = 7.5
MOVE_CAP = 120
GAMES_PER_PAIR = 30
PAIRS = [(29, 31), (31, 33), (33, 34), (29, 34)]

COLS = "ABCDEFGHJKLMNOPQRST"


def vertex(i):
    x, y = i % SIZE, i // SIZE
    return f"{COLS[x]}{SIZE - y}"


def bot_visits(rank):
    return 16 + (rank - 30) * 10 if rank >= 30 else 8


def bot_temperature(rank):
    return 0.4 if rank >= 30 else 0.4 + (29 - rank) * 0.07


def search_share(rank):
    if rank < 30:
        return 0.0
    return min(1.0, 0.3 + (rank - 30) * 0.175)


class Engine:
    def __init__(self):
        self.proc = subprocess.Popen(
            [f"{S}/katago", "analysis",
             "-config", f"{S}/analysis_example.cfg",
             "-model", f"{S}/b6.bin.gz",
             "-override-config",
             "nnCacheSizePowerOfTwo=19,nnMutexPoolSizePowerOfTwo=15,"
             "numSearchThreadsPerAnalysisThread=8,nnMaxBatchSize=8"],
            stdin=subprocess.PIPE, stdout=subprocess.PIPE,
            stderr=subprocess.DEVNULL, text=True)
        self.counter = 0

    def query(self, moves, to_play, visits, want_policy):
        self.counter += 1
        q = {"id": f"q{self.counter}", "moves": moves,
             "initialPlayer": to_play, "rules": "chinese", "komi": KOMI,
             "boardXSize": SIZE, "boardYSize": SIZE, "maxVisits": visits,
             "includeOwnership": False, "includePolicy": want_policy}
        self.proc.stdin.write(json.dumps(q) + "\n")
        self.proc.stdin.flush()
        while True:
            r = json.loads(self.proc.stdout.readline())
            if r.get("id") == q["id"]:
                return r


def pick_move(reply, rank, rng):
    if rng.random() < search_share(rank):
        infos = sorted(reply["moveInfos"], key=lambda m: m["order"])
        if infos:
            return infos[0]["move"]
    t = bot_temperature(rank)
    policy = reply["policy"]
    entries = []
    for i, p in enumerate(policy):
        if p <= 0:
            continue
        mv = "pass" if i == SIZE * SIZE else vertex(i)
        entries.append((mv, p ** (1 / t)))
    if not entries:
        return "pass"
    total = sum(w for _, w in entries)
    draw = rng.random() * total
    for mv, w in entries:
        draw -= w
        if draw <= 0:
            return mv
    return entries[-1][0]


def play_game(engine, rank_black, rank_white, rng):
    moves = []
    passes = 0
    while len(moves) < MOVE_CAP and passes < 2:
        color = "B" if len(moves) % 2 == 0 else "W"
        rank = rank_black if color == "B" else rank_white
        reply = engine.query(moves, color, bot_visits(rank), search_share(rank) < 1)
        mv = pick_move(reply, rank, rng)
        passes = passes + 1 if mv == "pass" else 0
        moves.append([color, mv])
    final = engine.query(moves, "B" if len(moves) % 2 == 0 else "W", 100, False)
    lead = final["rootInfo"]["scoreLead"]
    return "B" if lead > 0 else "W", len(moves), lead


def main():
    rng = random.Random(11)
    engine = Engine()
    print(f"9x9 chinese komi {KOMI}, {GAMES_PER_PAIR} games per pair", flush=True)
    for lo, hi in PAIRS:
        hi_wins = 0
        lengths = []
        for g in range(GAMES_PER_PAIR):
            # colors alternate so komi bias cancels
            if g % 2 == 0:
                winner, n, lead = play_game(engine, hi, lo, rng)
                hi_won = winner == "B"
            else:
                winner, n, lead = play_game(engine, lo, hi, rng)
                hi_won = winner == "W"
            hi_wins += hi_won
            lengths.append(n)
        rate = hi_wins / GAMES_PER_PAIR
        avg = sum(lengths) / len(lengths)
        print(f"rank {hi} vs rank {lo}: stronger wins {hi_wins}/{GAMES_PER_PAIR}"
              f" ({rate:.0%}), avg {avg:.0f} moves", flush=True)
    engine.proc.kill()


_check_kit("katago", "analysis_example.cfg", "b6.bin.gz")
main()
