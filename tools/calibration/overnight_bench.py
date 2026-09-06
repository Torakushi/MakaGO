# Overnight anchoring of the maka curve against humanSL, 19x19.
# Fully automatic: plays games in parallel, appends every result to
# night_results.jsonl, resumes from it after any crash, restarts the
# engine if it dies. Stop with ctrl-c or kill, restart with the same
# command to continue.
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
OUT = f"{S}/night_results.jsonl"
SIZE = 19
KOMI = 7.5
MOVE_CAP = 400
GAMES_PER_ANCHOR = 64
PARALLEL = 4
# every second human profile, 20k up to 9d, against the same label
ANCHORS = [
    (10, "rank_20k"), (12, "rank_18k"), (14, "rank_16k"), (16, "rank_14k"),
    (18, "rank_12k"), (20, "rank_10k"), (22, "rank_8k"), (24, "rank_6k"),
    (26, "rank_4k"), (28, "rank_2k"), (30, "rank_1d"), (32, "rank_3d"),
    (34, "rank_5d"), (36, "rank_7d"), (38, "rank_9d"),
]

COLS = "ABCDEFGHJKLMNOPQRST"


def vertex(i):
    x, y = i % SIZE, i // SIZE
    return f"{COLS[x]}{SIZE - y}"


# the shipped curve from domain/maka_bot.dart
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
        # engine died: fail every waiter, next query restarts it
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


def play_game(engine, rank, profile, maka_black, rng):
    moves = []
    passes = 0
    while len(moves) < MOVE_CAP and passes < 2:
        color = "B" if len(moves) % 2 == 0 else "W"
        if (color == "B") == maka_black:
            reply = engine.query(moves, color, bot_visits(rank))
            if rng.random() < search_share(rank):
                infos = sorted(reply["moveInfos"], key=lambda m: m["order"])
                if infos:
                    moves.append([color, infos[0]["move"]])
                    passes = 0
                    continue
            mv = sample(reply["policy"], bot_temperature(rank), rng)
        else:
            reply = engine.query(moves, color, 1, profile)
            mv = sample(reply["humanPolicy"], 1.0, rng)
        passes = passes + 1 if mv == "pass" else 0
        moves.append([color, mv])
    final = engine.query(moves, "B" if len(moves) % 2 == 0 else "W", 100)
    black_won = final["rootInfo"]["scoreLead"] > 0
    return black_won == maka_black


def done_counts():
    counts = {}
    if os.path.exists(OUT):
        with open(OUT) as f:
            for line in f:
                try:
                    r = json.loads(line)
                except ValueError:
                    continue
                counts[r["rank"]] = counts.get(r["rank"], 0) + 1
    return counts


def main():
    engine = Engine()
    write_lock = threading.Lock()
    done = done_counts()
    todo = []
    for rank, profile in ANCHORS:
        for g in range(done.get(rank, 0), GAMES_PER_ANCHOR):
            todo.append((rank, profile, g))
    print(f"{len(todo)} games to play, results in {OUT}", flush=True)

    index_lock = threading.Lock()
    position = [0]

    def worker(worker_id):
        rng = random.Random(1000 + worker_id)
        while True:
            with index_lock:
                if position[0] >= len(todo):
                    return
                rank, profile, g = todo[position[0]]
                position[0] += 1
            try:
                won = play_game(engine, rank, profile, g % 2 == 0, rng)
            except RuntimeError:
                return
            with write_lock:
                with open(OUT, "a") as f:
                    f.write(json.dumps({"rank": rank, "profile": profile,
                                        "maka_won": won}) + "\n")
                print(f"rank {rank} vs {profile}: game {g + 1}, "
                      f"maka {'won' if won else 'lost'}", flush=True)

    threads = [threading.Thread(target=worker, args=(i,))
               for i in range(PARALLEL)]
    for t in threads:
        t.start()
    for t in threads:
        t.join()

    counts = {}
    wins = {}
    with open(OUT) as f:
        for line in f:
            r = json.loads(line)
            counts[r["rank"]] = counts.get(r["rank"], 0) + 1
            wins[r["rank"]] = wins.get(r["rank"], 0) + r["maka_won"]
    print("\nfinal:", flush=True)
    for rank, profile in ANCHORS:
        n = counts.get(rank, 0)
        if n:
            print(f"maka rank {rank} vs {profile}: {wins.get(rank, 0)}/{n} "
                  f"({wins.get(rank, 0) / n:.0%})", flush=True)
    engine.proc.kill()


_check_kit("katago", "analysis_example.cfg", "b6.bin.gz", "humanv0.bin.gz")
main()
