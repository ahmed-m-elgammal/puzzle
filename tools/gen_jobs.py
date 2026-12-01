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
    ("tool_07", "feather_duster", 3, (6, 10), [{"type": "item", "id": "feather_duster", "amount": 1}, {"type": "item", "id": "plank_stack", "amount": 1}, {"type": "ink", "amount": 10}]),
    ("tool_08", "paste_pot", 3, (10, 14), [{"type": "item", "id": "paste_pot", "amount": 1}, {"type": "item", "id": "folded_note", "amount": 1}, {"type": "ink", "amount": 10}]),
    ("tool_09", "letter_opener", 3, (14, 18), [{"type": "item", "id": "letter_opener", "amount": 1}, {"type": "item", "id": "sketch_map", "amount": 1}, {"type": "ink", "amount": 12}]),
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
                if i >= 6:
                    out[-1]["place"] = "lantern_books"   # standalone: dealt as soon as that place opens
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

# ---------------------------------------------------------------- route and connect
# Connect each pair of matching flowers with a path of stepping stones. Paths may not touch or cross.
ROUTES = [  # cols, rows, pairs, min path length
    (5, 5, 3, 4), (5, 5, 4, 3), (6, 5, 4, 4), (6, 6, 5, 4), (7, 6, 5, 5), (7, 7, 6, 5)]
RROUTE = [
    [{"type": "item", "id": "twig_bundle", "amount": 1}, {"type": "ink", "amount": 8}],
    [{"type": "item", "id": "twig_bundle", "amount": 2}, {"type": "ink", "amount": 8}],
    [{"type": "item", "id": "twig_bundle", "amount": 2}, {"type": "ink", "amount": 10}],
    [{"type": "item", "id": "plank_stack", "amount": 1}, {"type": "ink", "amount": 12}],
    [{"type": "item", "id": "plank_stack", "amount": 1}, {"type": "item", "id": "twig_bundle", "amount": 1}, {"type": "ink", "amount": 14}],
    [{"type": "item", "id": "plank_stack", "amount": 2}, {"type": "ink", "amount": 15}],
]

def verify_route(cols, rows, pairs, sol):
    """Independent check: every solution path is a connected, non-touching-itself walk between its endpoints, no cell reused."""
    used = set()
    for pr in pairs:
        path = [tuple(c) for c in sol[str(pr["color"])]]
        if path[0] != tuple(pr["a"]) or path[-1] != tuple(pr["b"]): return False
        for i, c in enumerate(path):
            if c in used or not (0 <= c[0] < cols and 0 <= c[1] < rows): return False
            used.add(c)
            if i and abs(c[0]-path[i-1][0]) + abs(c[1]-path[i-1][1]) != 1: return False
    return True

def make_routes():
    out = []
    for i, (cols, rows, k, minlen) in enumerate(ROUTES):
        for attempt in range(2000):
            rng = random.Random(9100 + i * 1000 + attempt)
            used = set(); paths = []
            ok = True
            for c in range(k):
                for _ in range(60):
                    st = (rng.randrange(cols), rng.randrange(rows))
                    if st in used: continue
                    path = [st]; seen = {st}
                    want = rng.randint(minlen, minlen + 4)
                    while len(path) < want:
                        cx, cy = path[-1]
                        nb = [(cx+dx, cy+dy) for dx, dy in ((1,0),(0,1),(-1,0),(0,-1))
                              if 0 <= cx+dx < cols and 0 <= cy+dy < rows and (cx+dx, cy+dy) not in used and (cx+dx, cy+dy) not in seen]
                        # keep a path from touching itself sideways (no shortcuts)
                        nb = [n for n in nb if sum(1 for q in path[:-1] if abs(q[0]-n[0]) + abs(q[1]-n[1]) == 1) == 0]
                        if not nb: break
                        n = rng.choice(nb); path.append(n); seen.add(n)
                    if len(path) >= minlen:
                        break
                else:
                    ok = False; break
                paths.append(path); used |= set(path)
            if not ok: continue
            # reject trivial boards: every pair must be at least 3 apart (manhattan) so they need a real route
            if any(abs(p[0][0]-p[-1][0]) + abs(p[0][1]-p[-1][1]) < 3 for p in paths): continue
            pairs = [{"color": c + 1, "a": list(p[0]), "b": list(p[-1])} for c, p in enumerate(paths)]
            sol = {str(c + 1): [list(q) for q in p] for c, p in enumerate(paths)}
            assert verify_route(cols, rows, pairs, sol)
            out.append({"id": "route_%02d" % (i + 1), "type": "route_connect", "difficulty": 1 + i // 2, "cols": cols, "rows": rows,
                        "pairs": pairs, "solution": sol, "min_moves": k, "rewards": RROUTE[i],
                        "hint_key": "hint.route_first" if i == 0 else "hint.route_plain"})
            break
        else:
            raise SystemExit("no route board for %d" % i)
    return out

# ---------------------------------------------------------------- spot and find
# A cluttered garden scene (normalised 0..1 coordinates). Find the listed things. Targets use shapes the clutter never uses.
SPOT_TARGETS = [("key", "sun"), ("bird", "clay"), ("heart", "rose"), ("pencil", "sun"), ("can", "sky"), ("blade", "pencil"),
                ("stamp", "rose"), ("book", "leaf"), ("frame", "wood"), ("lantern", "sun"), ("card", "sky"), ("gloves", "rose")]
SPOT_CLUTTER = [("leaf", "leaf"), ("flower", "rose"), ("flower", "sun"), ("flower", "sky"), ("mushroom", "clay"), ("twigs", "wood"), ("scraps", "pencil")]
SPOTS = [  # n targets, clutter count
    (3, 34), (3, 48), (4, 56), (4, 70), (5, 78), (6, 90)]
RSPOT = [
    [{"type": "item", "id": "paper_scraps", "amount": 2}, {"type": "ink", "amount": 8}],
    [{"type": "item", "id": "paper_scraps", "amount": 2}, {"type": "ink", "amount": 8}],
    [{"type": "item", "id": "folded_note", "amount": 1}, {"type": "ink", "amount": 10}],
    [{"type": "item", "id": "folded_note", "amount": 1}, {"type": "item", "id": "paper_scraps", "amount": 1}, {"type": "ink", "amount": 12}],
    [{"type": "item", "id": "sketch_map", "amount": 1}, {"type": "ink", "amount": 14}],
    [{"type": "item", "id": "sketch_map", "amount": 1}, {"type": "item", "id": "folded_note", "amount": 1}, {"type": "ink", "amount": 15}],
]
SPOT_ASPECT = 2.2   # scene width / height; the board draws it letterboxed

def make_spots():
    out = []
    for i, (n, nc) in enumerate(SPOTS):
        rng = random.Random(7300 + i)
        tg = rng.sample(SPOT_TARGETS, n)
        pos = []
        while len(pos) < n:
            p = (rng.uniform(0.07, 0.93), rng.uniform(0.12, 0.88))
            if all(((p[0]-q[0]) * SPOT_ASPECT) ** 2 + (p[1]-q[1]) ** 2 > 0.28 ** 2 for q in pos): pos.append(p)
        clutter = []
        tries = 0
        while len(clutter) < nc and tries < 5000:
            tries += 1
            p = (rng.uniform(0.03, 0.97), rng.uniform(0.06, 0.94))
            # clutter may crowd a target but never sit on its centre: partial cover only
            if any(((p[0]-q[0]) * SPOT_ASPECT) ** 2 + (p[1]-q[1]) ** 2 < 0.07 ** 2 for q in pos): continue
            sh, co = rng.choice(SPOT_CLUTTER)
            clutter.append({"shape": sh, "color": co, "pos": [round(p[0], 3), round(p[1], 3)], "z": rng.choice([0, 1, 1])})
        tgs = [{"shape": t[0], "color": t[1], "pos": [round(p[0], 3), round(p[1], 3)]} for t, p in zip(tg, pos)]
        clutter_shapes = {c[0] for c in SPOT_CLUTTER}
        assert not any(t["shape"] in clutter_shapes for t in tgs) and len({t["shape"] for t in tgs}) == n
        out.append({"id": "spot_%02d" % (i + 1), "type": "spot_find", "difficulty": 1 + i // 2, "targets": tgs, "clutter": clutter,
                    "aspect": SPOT_ASPECT, "min_moves": n, "rewards": RSPOT[i],
                    "hint_key": "hint.spot_first" if i == 0 else "hint.spot_plain"})
    return out

# ---------------------------------------------------------------- memory sequence
# Wind chimes: watch the chimes ring, then ring them back in the same order. A wrong chime just replays it. Nothing is lost.
MEMS = [(3, 3), (3, 4), (4, 5), (4, 6), (5, 6), (5, 7)]  # pads, length
RMEM = [
    [{"type": "item", "id": "seed_packet", "amount": 1}, {"type": "ink", "amount": 8}],
    [{"type": "item", "id": "seed_packet", "amount": 2}, {"type": "ink", "amount": 8}],
    [{"type": "item", "id": "sprout_pot", "amount": 1}, {"type": "ink", "amount": 10}],
    [{"type": "item", "id": "sprout_pot", "amount": 1}, {"type": "item", "id": "seed_packet", "amount": 1}, {"type": "ink", "amount": 12}],
    [{"type": "item", "id": "flower_pot", "amount": 1}, {"type": "ink", "amount": 14}],
    [{"type": "item", "id": "flower_pot", "amount": 1}, {"type": "item", "id": "sprout_pot", "amount": 1}, {"type": "ink", "amount": 15}],
]
def make_memory():
    out = []
    for i, (k, n) in enumerate(MEMS):
        rng = random.Random(5500 + i)
        while True:
            seq = [rng.randrange(k) for _ in range(n)]
            if len(set(seq)) == k and all(not (seq[j] == seq[j-1] == seq[j-2]) for j in range(2, n)): break
        out.append({"id": "chime_%02d" % (i + 1), "type": "memory_sequence", "difficulty": 1 + i // 2, "pads": k, "sequence": seq,
                    "min_moves": n, "rewards": RMEM[i], "hint_key": "hint.chime_first" if i == 0 else "hint.chime_plain"})
    return out


# ---------------------------------------------------------------- picture by numbers (nonogram)
# Each picture is a doodle of a resident. All are solvable by line logic alone (tools/nono_check.py proves it; the game tests prove it again).
NONO_PICS = [
    ("pip", "ink", ["..#..", "##.##", ".###.", "..#..", ".###."]),
    ("marmalade", "clay", ["#...#", "##.##", "#####", "#.#.#", "#####"]),
    ("bramble", "leaf", ["......", "..###.", ".#..#.", "#.##.#", "######"]),
    ("wren", "sky", ["...##..", "..####.", ".#####.", "#.####.", "..###.#", "...#.#.", "..##.##"]),
    ("quill", "leaf", ["...#...", "..###..", ".#####.", ".#.#.#.", ".#####.", ".#.#.#.", ".#####.", "..###.."]),
    ("pip", "sun", ["..#.#..", ".#####.", "..###..", "...#...", ".#.#.#.", "..###..", "...#..."]),
]
RNONO = [
    [{"type": "item", "id": "seed_packet", "amount": 1}, {"type": "ink", "amount": 8}],
    [{"type": "item", "id": "paper_scraps", "amount": 2}, {"type": "ink", "amount": 8}],
    [{"type": "item", "id": "sprout_pot", "amount": 1}, {"type": "ink", "amount": 10}],
    [{"type": "item", "id": "folded_note", "amount": 1}, {"type": "ink", "amount": 12}],
    [{"type": "item", "id": "sketch_map", "amount": 1}, {"type": "ink", "amount": 14}],
    [{"type": "item", "id": "flower_pot", "amount": 1}, {"type": "item", "id": "folded_note", "amount": 1}, {"type": "ink", "amount": 15}],
]
def make_nonos():
    out = []
    for i, (res, col, rows) in enumerate(NONO_PICS):
        out.append({"id": "nono_%02d" % (i + 1), "type": "nonogram", "difficulty": 1 + i // 2, "rows": rows, "resident": res, "color": col,
                    "min_moves": sum(r.count("#") for r in rows), "rewards": RNONO[i],
                    "hint_key": "hint.nono_first" if i == 0 else "hint.nono_plain"})
    return out

# ---------------------------------------------------------------- word garden (English and Arabic lists)
# Words are common garden-friendly words. The Arabic lists are flagged for Ali to confirm (docs/ARABIC_WORDS.md).
WORDS = [
  {"en": ("RAIN", ["RAIN", "AIR", "RAN"], ["NAIR"][:0]), "ar": ("بحر", ["بحر", "حبر"], [])},
  {"en": ("BUDS", ["BUDS", "BUD", "SUB"], ["DUB"]), "ar": ("زهرة", ["زهرة", "زهر", "هرة"], [])},
  {"en": ("LEAF", ["LEAF", "FLEA", "ALE"], ["EEL"][:0]), "ar": ("ورقة", ["ورقة", "ورق"], [])},
  {"en": ("ROSE", ["ROSE", "SORE", "ORE", "ROE"], []), "ar": ("شجرة", ["شجرة", "شجر", "جرة"], [])},
  {"en": ("PLANT", ["PLANT", "PLAN", "ANT", "PAN", "TAP"], ["PAL", "LAP", "NAP", "PANT"]), "ar": ("كتاب", ["كتاب", "كتب"], ["تاب"])},
  {"en": ("GARDEN", ["GARDEN", "DANGER", "GEAR", "READ", "RAGE"], ["GANDER", "RANGED", "DEAR", "DARE", "NEAR", "EARN", "DARN", "RANG", "DRAG", "GRAND", "ANGER", "RANGE", "GRADE", "GRAN"]), "ar": ("حديقة", ["حديقة", "قدح"], ["حدة"])},
  {"en": ("WATER", ["WATER", "WEAR", "TEAR", "RATE"], ["WAR", "EAR", "TAR", "RAW", "ARE", "ERA", "ART", "AWE", "WET"]), "ar": ("مدينة", ["مدينة", "مدين", "دين"], [])},
  {"en": ("EARTH", ["EARTH", "HEART", "HEAR", "HATE"], ["EAR", "ART", "RAT", "TAR", "HAT", "HER", "THE", "TEA", "EAT", "ATE", "ERA", "ARE"]), "ar": ("مكتبة", ["مكتبة", "مكتب", "كتب"], [])},
  {"en": ("BLOOM", ["BLOOM", "BOOM", "LOOM"], ["MOB", "LOB", "BOO", "MOO"]), "ar": ("شمسية", ["شمسية", "شمس"], [])},
  {"en": ("STONE", ["STONE", "NOTES", "TONES", "TONE"], ["NOTE", "TON", "SON", "SET", "NET", "TEN", "ONE", "TOE", "NOSE"]), "ar": ("تفاحة", ["تفاحة", "تفاح"], [])},
  {"en": ("NIGHT", ["NIGHT", "THING", "THIN", "HINT"], ["TIN", "HIT", "NIT"]), "ar": ("فراشة", ["فراشة", "فراش"], [])},
  {"en": ("FLOWER", ["FLOWER", "LOWER", "FOWL", "WOLF"], ["FLOW", "ROLE", "LORE", "WORE", "FORE", "OWL", "ROW", "LOW", "FEW", "ROE", "ORE"]), "ar": ("وردة", ["وردة", "ورد"], [])},
]
RWORD = [
    [{"type": "item", "id": "seed_packet", "amount": 1}, {"type": "ink", "amount": 8}],
    [{"type": "item", "id": "paper_scraps", "amount": 2}, {"type": "ink", "amount": 8}],
    [{"type": "item", "id": "folded_note", "amount": 1}, {"type": "ink", "amount": 10}],
    [{"type": "item", "id": "sprout_pot", "amount": 1}, {"type": "ink", "amount": 12}],
    [{"type": "item", "id": "sketch_map", "amount": 1}, {"type": "ink", "amount": 14}],
    [{"type": "item", "id": "flower_pot", "amount": 1}, {"type": "item", "id": "seed_packet", "amount": 1}, {"type": "ink", "amount": 15}],
    [{"type": "item", "id": "twig_bundle", "amount": 1}, {"type": "ink", "amount": 10}],
    [{"type": "item", "id": "paper_scraps", "amount": 2}, {"type": "ink", "amount": 10}],
    [{"type": "item", "id": "seed_packet", "amount": 2}, {"type": "ink", "amount": 12}],
    [{"type": "item", "id": "sprout_pot", "amount": 1}, {"type": "ink", "amount": 12}],
    [{"type": "item", "id": "folded_note", "amount": 1}, {"type": "ink", "amount": 14}],
    [{"type": "item", "id": "flower_pot", "amount": 1}, {"type": "ink", "amount": 15}],
]
def make_words():
    out = []
    for i, w in enumerate(WORDS):
        sets = {}
        for loc, (letters, targets, extras) in w.items():
            sets[loc] = {"letters": list(letters), "targets": targets, "extras": extras}
        out.append({"id": "word_%02d" % (i + 1), "type": "word_garden", "difficulty": 1 + i // 2, "sets": sets,
                    "min_moves": len(w["en"][1]), "rewards": RWORD[i], "hint_key": "hint.word_first" if i == 0 else "hint.word_plain"})
    return out

# ---------------------------------------------------------------- merge basket (two matching pieces merge up a chain)
# Chains come from data/chains.json. Queues arrive with matching pairs close together so the
# greedy proof in MergeLogic.simulate always passes; the board is 4x3 and the basket waits when full.
def _merge_next_map():
    chains = json.load(open("data/chains.json"))["chains"]
    nxt = {}
    for ch in chains:
        tiers = ch["tiers"]
        for i in range(len(tiers) - 1):
            nxt[tiers[i]["item_id"]] = tiers[i + 1]["item_id"]
    return nxt

def _merge_level(i, goals, queue, diff):
    # min_moves = every deal + every merge (two pieces make one, so a goal of n pieces at chain
    # cost c takes n*(c-1) merges)
    nxt = _merge_next_map()
    def cost(item):
        # pieces of the chain's root needed to grow one of this item: 2^depth
        depth, cur, steps = 0, item, 0
        while steps < 8:
            pred = next((k for k, v in nxt.items() if v == cur), None)
            if pred is None:
                break
            depth += 1; cur = pred; steps += 1
        return 2 ** depth
    merges = sum(n * (cost(g) - 1) for g, n in goals.items())
    return {"id": "merge_%02d" % (i + 1), "type": "merge_board", "difficulty": diff, "cols": 4, "rows": 3,
            "next": nxt, "queue": queue, "goals": goals, "min_moves": len(queue) + merges,
            "rewards": RMERGE[i], "hint_key": "hint.merge_first" if i == 0 else "hint.merge_plain"}

def make_merges():
    s, p, t = "seed_packet", "paper_scraps", "twig_bundle"
    return [
        _merge_level(0, {"flower_pot": 1}, [s] * 4, 1),
        _merge_level(1, {"garden_basket": 1}, [s] * 8, 1),
        _merge_level(2, {"sketch_map": 1}, [p] * 4, 2),
        _merge_level(3, {"flower_pot": 1, "folded_note": 2}, [s, p] * 4, 2),
        _merge_level(4, {"small_stool": 1, "flower_pot": 1}, [t, s] * 4, 3),
        _merge_level(5, {"garden_basket": 1, "illustrated_sign": 1}, [s, p] * 8, 3),
    ]

RMERGE = [
    [{"type": "item", "id": "twig_bundle", "amount": 1}, {"type": "ink", "amount": 8}],
    [{"type": "item", "id": "paper_scraps", "amount": 2}, {"type": "ink", "amount": 10}],
    [{"type": "item", "id": "seed_packet", "amount": 2}, {"type": "ink", "amount": 10}],
    [{"type": "item", "id": "folded_note", "amount": 1}, {"type": "ink", "amount": 12}],
    [{"type": "item", "id": "plank_stack", "amount": 1}, {"type": "ink", "amount": 14}],
    [{"type": "item", "id": "flower_pot", "amount": 1}, {"type": "ink", "amount": 15}],
]

if __name__ == "__main__":
    doc = {"water_path": make_water(), "tool_repair": make_tools(), "pattern_plant": make_patterns(),
           "route_connect": make_routes(), "spot_find": make_spots(), "memory_sequence": make_memory(), "nonogram": make_nonos(), "word_garden": make_words(), "merge_board": make_merges()}
    try:
        old = json.load(open("data/levels/jobs.json"))
        for k, v in old.items():
            if k not in doc: doc[k] = v
    except FileNotFoundError:
        pass
    json.dump(doc, open("data/levels/jobs.json", "w"), indent=1)
    for l in doc["tool_repair"]: print(l["id"], l["tool"], l["cols"], "min", l["min_moves"])
    for l in doc["water_path"]: print(l["id"], l["cols"], l["rows"], "min", l["min_steps"], "plants", len(l["plants"]))
