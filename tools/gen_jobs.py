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

# ---------------------------------------------------------------- tool repair (sliding pieces)
from collections import deque
def slide_neighbors(state, n):
    z = state.index(0); zx, zy = z % n, z // n
    for dx, dy in ((1,0),(-1,0),(0,1),(0,-1)):
        x, y = zx+dx, zy+dy
        if 0 <= x < n and 0 <= y < n:
            j = y*n+x; t = list(state); t[z], t[j] = t[j], t[z]; yield tuple(t)

def bfs_min(state, n):
    goal = tuple(list(range(1, n*n)) + [0]); start = tuple(state)
    if start == goal: return 0
    dist = {start: 0}; q = deque([start])
    while q:
        c = q.popleft()
        for nb in slide_neighbors(c, n):
            if nb not in dist:
                dist[nb] = dist[c] + 1
                if nb == goal: return dist[nb]
                q.append(nb)
    return None

TOOLS = [  # id, tool item, n, wanted min moves range, rewards
    ("tool_01", "rake", 2, (3, 8), [{"type": "item", "id": "rake", "amount": 1}, {"type": "item", "id": "twig_bundle", "amount": 1}, {"type": "ink", "amount": 8}]),
    ("tool_02", "trowel", 3, (6, 10), [{"type": "item", "id": "trowel", "amount": 1}, {"type": "item", "id": "twig_bundle", "amount": 1}, {"type": "ink", "amount": 10}]),
    ("tool_03", "watering_can", 3, (10, 14), [{"type": "item", "id": "watering_can", "amount": 1}, {"type": "item", "id": "twig_bundle", "amount": 1}, {"type": "item", "id": "plank_stack", "amount": 1}, {"type": "ink", "amount": 10}]),
    ("tool_04", "garden_gloves", 3, (14, 18), [{"type": "item", "id": "garden_gloves", "amount": 1}, {"type": "item", "id": "plank_stack", "amount": 1}, {"type": "item", "id": "twig_bundle", "amount": 1}, {"type": "ink", "amount": 12}]),
    ("tool_05", "clay_pot", 3, (18, 22), [{"type": "item", "id": "plank_stack", "amount": 2}, {"type": "ink", "amount": 15}]),
    ("tool_06", "rake", 3, (22, 26), [{"type": "item", "id": "rake", "amount": 1}, {"type": "item", "id": "plank_stack", "amount": 2}, {"type": "item", "id": "twig_bundle", "amount": 1}, {"type": "ink", "amount": 15}]),
]

def make_tools():
    out = []
    for i, (tid, tool, n, (lo, hi), rw) in enumerate(TOOLS):
        seed = 0
        while True:
            seed += 1; rng = random.Random(i * 777 + seed)
            st = tuple(list(range(1, n*n)) + [0]); prev = None
            for _ in range(rng.randint(lo, hi + 14)):
                nbs = [x for x in slide_neighbors(st, n) if x != prev]
                prev, st = st, rng.choice(nbs)
            m = bfs_min(st, n)
            if m is not None and lo <= m <= hi:
                out.append({"id": tid, "type": "tool_repair", "difficulty": 1 + i // 2, "tool": tool, "cols": n, "rows": n,
                            "state": list(st), "min_moves": m, "rewards": rw,
                            "hint_key": "hint.tool_first" if i == 0 else "hint.tool_plain"})
                break
    return out

# ---------------------------------------------------------------- pattern planting
# rule: copy | mirror | rotate. palette indexes 1..k (see PLANT_TYPES in src/core/jobs/plant_logic.gd).
PATTERNS = [  # cols, rows, rule, k types, filled cells, memory
    (3, 3, "copy", 2, 4, False), (3, 3, "copy", 3, 5, False), (4, 3, "mirror", 3, 6, False),
    (3, 3, "rotate", 3, 5, False), (4, 4, "mirror", 4, 8, True), (4, 4, "rotate", 4, 8, True)]
PREW = [
    [{"type": "item", "id": "seed_packet", "amount": 1}, {"type": "ink", "amount": 8}],
    [{"type": "item", "id": "sprout_pot", "amount": 1}, {"type": "ink", "amount": 8}],
    [{"type": "item", "id": "paper_scraps", "amount": 2}, {"type": "item", "id": "sprout_pot", "amount": 1}, {"type": "ink", "amount": 10}],
    [{"type": "item", "id": "folded_note", "amount": 1}, {"type": "item", "id": "sprout_pot", "amount": 1}, {"type": "ink", "amount": 10}],
    [{"type": "item", "id": "flower_pot", "amount": 1}, {"type": "ink", "amount": 15}],
    [{"type": "item", "id": "flower_pot", "amount": 1}, {"type": "item", "id": "folded_note", "amount": 1}, {"type": "ink", "amount": 15}],
]
def make_patterns():
    out = []
    for i, (cols, rows, rule, k, filled, mem) in enumerate(PATTERNS):
        rng = random.Random(4242 + i)
        while True:
            cells = [0] * (cols * rows)
            for c in rng.sample(range(cols * rows), filled): cells[c] = rng.randint(1, k)
            if len(set(v for v in cells if v)) == k and (rule == "copy" or cells != mirror_or_rot(cells, cols, rows, rule)): break
        out.append({"id": "plant_%02d" % (i + 1), "type": "pattern_plant", "difficulty": 1 + i // 2, "cols": cols, "rows": rows,
                    "rule": rule, "types": k, "sketch": cells, "memory": mem, "min_moves": filled, "rewards": PREW[i],
                    "hint_key": "hint.plant_" + rule})
    return out
def mirror_or_rot(cells, cols, rows, rule):
    out = [0] * (cols * rows)
    if rule == "mirror":
        for y in range(rows):
            for x in range(cols): out[y * cols + x] = cells[y * cols + (cols - 1 - x)]
    else:  # clockwise quarter turn on a square grid
        n = cols
        for y in range(n):
            for x in range(n): out[y * n + x] = cells[(n - 1 - x) * n + y]
    return out

if __name__ == "__main__":
    doc = {"water_path": make_water(), "tool_repair": make_tools(), "pattern_plant": make_patterns()}
    try:
        old = json.load(open("data/levels/jobs.json"))
        for k, v in old.items():
            if k not in doc: doc[k] = v
    except FileNotFoundError:
        pass
    json.dump(doc, open("data/levels/jobs.json", "w"), indent=1)
    for l in doc["tool_repair"]: print(l["id"], l["tool"], l["cols"], "min", l["min_moves"])
    for l in doc["water_path"]: print(l["id"], l["cols"], l["rows"], "min", l["min_steps"], "plants", len(l["plants"]))
