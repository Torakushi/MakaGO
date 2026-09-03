# Measures the elo gap between the 12k anchor and weaker temperatures,
# maka against maka. The human SL ladder compresses below 12k, so the
# spacing down there is defined by self play instead: one rank = 100 elo.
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
OUT = f"{S}/chain_results.jsonl"
SIZE = 19
KOMI = 7.5
MOVE_CAP = 400
GAMES_PER_PAIR = 60
PARALLEL = 4
# each link is measurable on its own, the gaps add up from the 12k anchor
CHAIN = [(1.079, 1.30), (1.30, 1.50), (1.50, 1.70), (1.70, 1.90),
         (1.90, 2.15), (2.15, 2.45)]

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


def play_pair(engine, t_anchor, t_weak, anchor_black, rng):
    moves = []
    passes = 0
    while len(moves) < MOVE_CAP and passes < 2:
        color = "B" if len(moves) % 2 == 0 else "W"
        t = t_anchor if (color == "B") == anchor_black else t_weak
        reply = engine.query(moves, color, 8)
        mv = sample(reply["policy"], t, rng)
        passes = passes + 1 if mv == "pass" else 0
        moves.append([color, mv])
    final = engine.query(moves, "B" if len(moves) % 2 == 0 else "W", 100)
    return (final["rootInfo"]["scoreLead"] > 0) == anchor_black


def games_done():
    counts = {}
    if os.path.exists(OUT):
        with open(OUT) as f:
            for line in f:
                try:
                    r = json.loads(line)
                except ValueError:
                    continue
                key = (r["strong"], r["weak"])
                w, n = counts.get(key, (0, 0))
                counts[key] = (w + r["strong_won"], n + 1)
    return counts


def main():
    import math
    engine = Engine()
    done = games_done()
    todo = []
    for link in CHAIN:
        _, n = done.get(link, (0, 0))
        for g in range(n, GAMES_PER_PAIR):
            todo.append((link, g))
    print(f"{len(todo)} games to play", flush=True)
    write_lock = threading.Lock()
    index_lock = threading.Lock()
    position = [0]

    def worker(worker_id):
        rng = random.Random(7000 + worker_id)
        while True:
            with index_lock:
                if position[0] >= len(todo):
                    return
                (ts, tw), g = todo[position[0]]
                position[0] += 1
            try:
                won = play_pair(engine, ts, tw, g % 2 == 0, rng)
            except RuntimeError:
                return
            with write_lock:
                with open(OUT, "a") as f:
                    f.write(json.dumps({"strong": ts, "weak": tw,
                                        "strong_won": won}) + "\n")

    threads = [threading.Thread(target=worker, args=(i,))
               for i in range(PARALLEL)]
    for th in threads:
        th.start()
    for th in threads:
        th.join()

    done = games_done()
    print("\nchained gaps from the 12k anchor (rank 18):", flush=True)
    cumulative = 0.0
    for link in CHAIN:
        w, n = done.get(link, (0, 0))
        if not n:
            continue
        p = min(max(w / n, 0.03), 0.97)
        ranks = 400 * math.log10(p / (1 - p)) / 100
        cumulative += ranks
        print(f"  t={link[0]:.3f} -> {link[1]:.3f}: {w}/{n} ({w/n:.0%}), "
              f"step {ranks:.1f} ranks, total {cumulative:.1f} below anchor "
              f"= rank {18 - cumulative:.1f}", flush=True)
    engine.proc.kill()


_check_kit("katago", "analysis_example.cfg", "b6.bin.gz", "humanv0.bin.gz")
main()
