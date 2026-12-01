#!/usr/bin/env python3
"""Authoring helper: builds data/levels/jobs.json water levels (deterministic) and verifies each is solvable.
Other job types (tool_repair, pattern_plant) are appended by their own sections below."""
import json, random, sys
sys.setrecursionlimit(10000)

def solve_water(cols, rows, spring, plants, rocks):
    rock = set(map(tuple, rocks)); pl = set(map(tuple, plants))
    best = None
    for limit in range(1, cols * rows):
        path = [tuple(spring)]; seen = {tuple(spring)}
        def dfs(c, left):
            rem = [p for p in pl if p not in seen]
            if not rem: return True
            if left == 0: return False
            if max(abs(p[0]-c[0]) + abs(p[1]-c[1]) for p in rem) > left: return False
            for dx, dy in ((1,0),(0,1),(-1,0),(0,-1)):
                n = (c[0]+dx, c[1]+dy)
                if 0 <= n[0] < cols and 0 <= n[1] < rows and n not in rock and n not in seen:
                    seen.add(n); path.append(n)
                    if dfs(n, left-1): return True
                    seen.discard(n); path.pop()
            return False
        if dfs(tuple(spring), limit): return limit, [list(p) for p in path]
    return None, None

def greedy_len(cols, rows, spring, plants, rocks):
    """Length of a naive route that visits plants nearest-first ignoring self-crossing (used to demand real thought)."""
    from collections import deque
    rock = set(map(tuple, rocks)); cur = tuple(spring); todo = set(map(tuple, plants)); tot = 0
    while todo:
        dist = {cur: 0}; q = deque([cur])
        while q:
            c = q.popleft()
            for dx, dy in ((1,0),(0,1),(-1,0),(0,-1)):
                n = (c[0]+dx, c[1]+dy)
                if 0 <= n[0] < cols and 0 <= n[1] < rows and n not in rock and n not in dist:
                    dist[n] = dist[c] + 1; q.append(n)
        reach = [p for p in todo if p in dist]
        if not reach: return None
        p = min(reach, key=lambda p: dist[p]); tot += dist[p]; cur = p; todo.discard(p)
    return tot

SPECS = [  # cols, rows, plants, rocks, min_extra (steps beyond naive)
    (5, 3, 1, 2, 0), (5, 4, 2, 4, 0), (6, 4, 2, 6, 1), (6, 4, 3, 5, 1),
    (6, 5, 3, 8, 2), (7, 5, 3, 9, 2), (7, 5, 4, 8, 2), (7, 5, 4, 10, 3)]
REW = [
    [{"type": "item", "id": "seed_packet", "amount": 1}, {"type": "ink", "amount": 8}],
    [{"type": "item", "id": "seed_packet", "amount": 1}, {"type": "ink", "amount": 8}],
    [{"type": "item", "id": "seed_packet", "amount": 2}, {"type": "ink", "amount": 10}],
    [{"type": "item", "id": "seed_packet", "amount": 2}, {"type": "ink", "amount": 10}],
    [{"type": "item", "id": "sprout_pot", "amount": 1}, {"type": "item", "id": "seed_packet", "amount": 1}, {"type": "ink", "amount": 12}],
    [{"type": "item", "id": "sprout_pot", "amount": 1}, {"type": "item", "id": "seed_packet", "amount": 1}, {"type": "ink", "amount": 12}],
    [{"type": "item", "id": "sprout_pot", "amount": 1}, {"type": "ink", "amount": 15}],
    [{"type": "item", "id": "sprout_pot", "amount": 2}, {"type": "ink", "amount": 15}],
]

def make_water():
    out = []
    for i, (cols, rows, np, nr, extra) in enumerate(SPECS):
        seed = 1
        while True:
            rng = random.Random(i * 1000 + seed); seed += 1
            cells = [[x, y] for x in range(cols) for y in range(rows)]
            spring = [0, rng.randrange(rows)]
            rest = [c for c in cells if c != spring]
            rng.shuffle(rest)
            plants = [c for c in rest if c[0] >= cols - 2][:np] if np > 1 else [c for c in rest if c[0] == cols - 1][:1]
            if len(plants) < np: continue
            rocks = [c for c in rest if c not in plants][:nr]
            m, path = solve_water(cols, rows, spring, plants, rocks)
            if m is None: continue
            g = greedy_len(cols, rows, spring, plants, rocks)
            if g is None or m - g < extra: continue
            if i > 0 and m < 4 + i: continue
            out.append({"id": "water_%02d" % (i + 1), "type": "water_path", "difficulty": 1 + i // 2, "cols": cols, "rows": rows,
                        "spring": spring, "plants": plants, "rocks": rocks, "min_steps": m, "solution": path,
                        "rewards": REW[i], "hint_key": "hint.water_%s" % ("first" if i == 0 else "plain")})
            break
    return out

if __name__ == "__main__":
    doc = {"water_path": make_water()}
    try:
        old = json.load(open("data/levels/jobs.json"))
        for k, v in old.items():
            if k not in doc: doc[k] = v
    except FileNotFoundError:
        pass
    json.dump(doc, open("data/levels/jobs.json", "w"), indent=1)
    for l in doc["water_path"]: print(l["id"], l["cols"], l["rows"], "min", l["min_steps"], "plants", len(l["plants"]))
