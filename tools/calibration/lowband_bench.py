# Self-correcting calibration of the low kyu band against humanSL.
# Three rounds: play 40 games per anchor at the current temperature,
# convert the winrate to a rank gap, move the temperature, play again.
# Everything is appended to lowband_results.jsonl and the state after
# each round goes to lowband_state.json, restart resumes the round.
import json
import os
import random
import subprocess
import threading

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
OUT = f"{S}/lowband_results.jsonl"
STATE = f"{S}/lowband_state.json"
SIZE = 19
KOMI = 7.5
MOVE_CAP = 400
GAMES_PER_ROUND = 48
ROUNDS = 5
PARALLEL = 4
RANKS_PER_T = 16.0  # measured slope of the v1 night run
DAMP = 0.8

# label rank -> human profile, starting t from the shipped v2 curve
ANCHORS = {
    10: "rank_20k",
    14: "rank_16k",
    18: "rank_12k",
    22: "rank_8k",
    26: "rank_4k",
    29: "rank_1k",
}
START_T = {r: 0.455 + (29 - r) * 0.062 for r in ANCHORS}

COLS = "ABCDEFGHJKLMNOPQRST"


def vertex(i):
    x, y = i % SIZE, i // SIZE
    return f"{COLS[x]}{SIZE - y}"


class Engine:
    def __init__(self):
        self.lock = threading.Lock()
        self.waiters = {}
        self.counter = 0
        self.start()

    def start(self):
        self.proc = subprocess.Popen(
            [f"{S}/katago", "analysis",
             "-config", f"{S}/analysis_example.cfg",
             "-model", f"{S}/b6.bin.gz",
             "-human-model", f"{S}/humanv0.bin.gz",
             "-override-config",
             "nnCacheSizePowerOfTwo=20,nnMutexPoolSizePowerOfTwo=16,"
             f"numAnalysisThreads={PARALLEL},"
             "numSearchThreadsPerAnalysisThread=4,nnMaxBatchSize=16"],
            stdin=subprocess.PIPE, stdout=subprocess.PIPE,
            stderr=subprocess.DEVNULL, text=True)
        threading.Thread(target=self._reader, daemon=True).start()

    def _reader(self):
        proc = self.proc
        for line in proc.stdout:
            try:
                r = json.loads(line)
            except ValueError:
                continue
            with self.lock:
                ev = self.waiters.get(r.get("id"))
                if ev:
                    ev[1] = r
                    ev[0].set()
        with self.lock:
            if self.proc is proc:
                for ev in self.waiters.values():
                    ev[0].set()

    def query(self, moves, to_play, visits, profile=None):
        for attempt in range(3):
            with self.lock:
                if self.proc.poll() is not None:
                    self.start()
                self.counter += 1
                qid = f"q{self.counter}"
                ev = [threading.Event(), None]
                self.waiters[qid] = ev
                q = {"id": qid, "moves": moves, "initialPlayer": to_play,
                     "rules": "chinese", "komi": KOMI, "boardXSize": SIZE,
                     "boardYSize": SIZE, "maxVisits": visits,
                     "includeOwnership": False, "includePolicy": True}
                if profile:
                    q["overrideSettings"] = {"humanSLProfile": profile}
                try:
                    self.proc.stdin.write(json.dumps(q) + "\n")
                    self.proc.stdin.flush()
                except BrokenPipeError:
                    pass
            ev[0].wait(timeout=600)
            with self.lock:
                self.waiters.pop(qid, None)
            if ev[1] is not None:
                return ev[1]
        raise RuntimeError("engine kept dying")


def sample(policy, temperature, rng):
    entries = []
    for i, p in enumerate(policy):
        if p <= 0:
            continue
        mv = "pass" if i == SIZE * SIZE else vertex(i)
        entries.append((mv, p ** (1 / temperature)))
    if not entries:
        return "pass"
    total = sum(w for _, w in entries)
    draw = rng.random() * total
    for mv, w in entries:
        draw -= w
        if draw <= 0:
            return mv
    return entries[-1][0]


def play_game(engine, t, profile, maka_black, rng):
    moves = []
    passes = 0
    while len(moves) < MOVE_CAP and passes < 2:
        color = "B" if len(moves) % 2 == 0 else "W"
        if (color == "B") == maka_black:
            reply = engine.query(moves, color, 8)
            mv = sample(reply["policy"], t, rng)
        else:
            reply = engine.query(moves, color, 1, profile)
            mv = sample(reply["humanPolicy"], 1.0, rng)
        passes = passes + 1 if mv == "pass" else 0
        moves.append([color, mv])
    final = engine.query(moves, "B" if len(moves) % 2 == 0 else "W", 100)
    return (final["rootInfo"]["scoreLead"] > 0) == maka_black


def load_state():
    if os.path.exists(STATE):
        with open(STATE) as f:
            saved = json.load(f)
        return saved["round"], {int(k): v for k, v in saved["t"].items()}
    return 0, dict(START_T)


def games_done(rnd):
    counts = {}
    if os.path.exists(OUT):
        with open(OUT) as f:
            for line in f:
                try:
                    r = json.loads(line)
                except ValueError:
                    continue
                if r["round"] == rnd:
                    key = r["rank"]
                    w, n = counts.get(key, (0, 0))
                    counts[key] = (w + r["maka_won"], n + 1)
    return counts


def main():
    import math
    engine = Engine()
    start_round, t_by_rank = load_state()
    write_lock = threading.Lock()
    print(f"starting at round {start_round}, t = "
          + " ".join(f"{r}:{t_by_rank[r]:.3f}" for r in sorted(t_by_rank)),
          flush=True)

    for rnd in range(start_round, ROUNDS):
        done = games_done(rnd)
        todo = []
        for rank in ANCHORS:
            _, n = done.get(rank, (0, 0))
            for g in range(n, GAMES_PER_ROUND):
                todo.append((rank, g))
        print(f"round {rnd}: {len(todo)} games to play", flush=True)

        index_lock = threading.Lock()
        position = [0]

        def worker(worker_id):
            rng = random.Random(rnd * 100 + worker_id)
            while True:
                with index_lock:
                    if position[0] >= len(todo):
                        return
                    rank, g = todo[position[0]]
                    position[0] += 1
                try:
                    won = play_game(engine, t_by_rank[rank],
                                    ANCHORS[rank], g % 2 == 0, rng)
                except RuntimeError:
                    return
                with write_lock:
                    with open(OUT, "a") as f:
                        f.write(json.dumps(
                            {"round": rnd, "rank": rank,
                             "t": round(t_by_rank[rank], 4),
                             "maka_won": won}) + "\n")

        threads = [threading.Thread(target=worker, args=(i,))
                   for i in range(PARALLEL)]
        for th in threads:
            th.start()
        for th in threads:
            th.join()

        done = games_done(rnd)
        for rank in sorted(ANCHORS):
            wins, n = done.get(rank, (0, 0))
            if not n:
                continue
            p = min(max(wins / n, 0.05), 0.95)
            elo_gap = 400 * math.log10(p / (1 - p))
            rank_gap = elo_gap / 100
            step = DAMP * rank_gap / RANKS_PER_T
            old = t_by_rank[rank]
            if rnd < ROUNDS - 1:
                t_by_rank[rank] = min(max(old + step, 0.5), 2.5)
            print(f"round {rnd} rank {rank}: {wins}/{n} ({wins / n:.0%}), "
                  f"gap {rank_gap:+.1f} ranks, t {old:.3f} -> "
                  f"{t_by_rank[rank]:.3f}", flush=True)
        with open(STATE, "w") as f:
            json.dump({"round": rnd + 1,
                       "t": {str(k): v for k, v in t_by_rank.items()}}, f)

    print("\nfinal temperatures:", flush=True)
    for rank in sorted(t_by_rank):
        print(f"rank {rank}: t = {t_by_rank[rank]:.3f}", flush=True)
    engine.proc.kill()


_check_kit("katago", "analysis_example.cfg", "b6.bin.gz", "humanv0.bin.gz")
main()
