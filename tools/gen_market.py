#!/usr/bin/env python3
"""Authoring helper for Buttonbrook Market data. Idempotent: rewrites the market entries in data/*.json.
Run from the repo root, then run tools/gen_i18n.py. Market puzzles are baked by tests/bake_market.gd."""
import json

def load(f): return json.load(open("data/" + f))
def save(f, d): json.dump(d, open("data/" + f, "w"), indent=1, ensure_ascii=False)
def upsert(lst, new, key="id"):
    ids = {n[key] for n in new}
    lst[:] = [x for x in lst if x[key] not in ids] + new

PAGE = "buttonbrook_market"
ITEMS = [  # id, shape, colour
    ("twine_spool", "scroll", "clay"), ("awning_cloth", "folded", "rose"), ("market_crate", "box", "wood"),
    ("paper_bag", "packet", "sun"), ("brass_scale", "frame", "sun"), ("chalk_sign", "sign", "leaf"),
    ("button_jar", "pot", "sky"), ("ribbon_bolt", "ribbon", "rose"), ("copper_bell", "lantern", "clay")]
items = load("items.json")
upsert(items["items"], [{"id": i, "name_key": "item.%s.name" % i, "shape": s, "color": c,
                         "tags": ["category:tool", "material:none", "theme:market"], "kind": "sortable"} for i, s, c in ITEMS])
save("items.json", items)

def req(*pairs): return [{"item_id": a, "amount": n} for a, n in pairs]
PROJ = [  # id, node, requirements, prerequisites, rewards, resident
    ("mk_awning_project", "awning", req(("awning_cloth", 2), ("twine_spool", 1)), [], [{"type": "ink", "amount": 15}, {"type": "decoration", "id": "bunting"}], "tansy"),
    ("mk_crates_project", "crates", req(("market_crate", 2), ("paper_bag", 1)), ["mk_awning_project"], [{"type": "ink", "amount": 15}], "fig"),
    ("mk_scales_project", "scales", req(("brass_scale", 1), ("chalk_sign", 1), ("paper_bag", 1)), ["mk_crates_project"], [{"type": "ink", "amount": 20}, {"type": "decoration", "id": "spool_stand"}], "tansy"),
    ("mk_buttons_project", "buttons", req(("button_jar", 2), ("ribbon_bolt", 1)), ["mk_scales_project"], [{"type": "ink", "amount": 20}, {"type": "keepsake", "id": "button_jar_keepsake"}, {"type": "outfit", "id": "outfit_fig_ribbon"}], "fig"),
    ("mk_lights_project", "lights", req(("copper_bell", 1), ("twine_spool", 1), ("chalk_sign", 0 + 1)), ["mk_buttons_project"], [{"type": "ink", "amount": 25}, {"type": "keepsake", "id": "market_bell_keepsake"}, {"type": "outfit", "id": "outfit_tansy_scarf"}], "tansy"),
]
pr = load("projects.json")
upsert(pr["projects"], [{"id": p, "page_id": PAGE, "title_key": "project.%s.title" % n, "desc_key": "project.%s.desc" % n, "node": n,
                         "requirements": rq, "prerequisites": pre, "rewards": rw, "resident": r, "reaction_key": "dialog.%s.%s" % (r, n)}
                        for p, n, rq, pre, rw, r in PROJ])
save("projects.json", pr)

res = load("residents.json")
upsert(res["residents"], [
    {"id": "tansy", "name_key": "resident.tansy.name", "color": "clay", "lines": ["dialog.tansy.intro"], "reacts_to": ["mk_awning_project", "mk_scales_project", "mk_lights_project"]},
    {"id": "fig", "name_key": "resident.fig.name", "color": "sky", "lines": ["dialog.fig.intro"], "reacts_to": ["mk_crates_project", "mk_buttons_project"]}])
save("residents.json", res)

ks = load("keepsakes.json")
upsert(ks["keepsakes"], [
    {"id": "button_jar_keepsake", "name_key": "keepsake.button_jar_keepsake", "place_id": PAGE, "shape": "pot", "color": "sky"},
    {"id": "market_bell_keepsake", "name_key": "keepsake.market_bell_keepsake", "place_id": PAGE, "shape": "lantern", "color": "clay"}])
save("keepsakes.json", ks)

ou = load("outfits.json")
upsert(ou["outfits"], [
    {"id": "outfit_tansy_scarf", "name_key": "outfit.tansy_scarf", "resident_id": "tansy", "shape": "scarf", "color": "sun"},
    {"id": "outfit_fig_ribbon", "name_key": "outfit.fig_ribbon", "resident_id": "fig", "shape": "ribbon", "color": "sky"}])
save("outfits.json", ou)

de = load("decorations.json")
upsert(de["decorations"], [
    {"id": "bunting", "name_key": "deco.bunting", "shape": "ribbon", "color": "rose", "category": "garden"},
    {"id": "spool_stand", "name_key": "deco.spool_stand", "shape": "scroll", "color": "clay", "category": "garden"}])
save("decorations.json", de)

st = load("story.json")
upsert(st["letters"], [
    {"id": "l_mk_awning", "from": "tansy", "after": "mk_awning_project", "title_key": "letter.mk_awning.title", "body_key": "letter.mk_awning.body"},
    {"id": "l_mk_crates", "from": "fig", "after": "mk_crates_project", "title_key": "letter.mk_crates.title", "body_key": "letter.mk_crates.body"},
    {"id": "l_mk_scales", "from": "tansy", "after": "mk_scales_project", "title_key": "letter.mk_scales.title", "body_key": "letter.mk_scales.body"},
    {"id": "l_mk_lights", "from": "fig", "after": "mk_lights_project", "title_key": "letter.mk_lights.title", "body_key": "letter.mk_lights.body"},
    {"id": "l_olive", "from": "visitor:olive", "after_visitor": "olive", "title_key": "letter.olive.title", "body_key": "letter.olive.body"},
    {"id": "l_basil", "from": "visitor:basil", "after_visitor": "basil", "title_key": "letter.basil.title", "body_key": "letter.basil.body"}])
upsert(st["visitors"], [
    {"id": "olive", "place": PAGE, "name_key": "visitor.olive.name", "after": "mk_awning_project", "wants": {"item_id": "twig_bundle", "amount": 1}, "ask_key": "visitor.olive.ask", "thanks_key": "visitor.olive.thanks", "look": {"body": "leaf", "hat": "rose"}, "rewards": [{"type": "ink", "amount": 12}, {"type": "stickers", "amount": 2}]},
    {"id": "basil", "place": PAGE, "name_key": "visitor.basil.name", "after": "mk_scales_project", "wants": {"item_id": "paper_scraps", "amount": 2}, "ask_key": "visitor.basil.ask", "thanks_key": "visitor.basil.thanks", "look": {"body": "clay", "hat": "sky"}, "rewards": [{"type": "ink", "amount": 15}, {"type": "stickers", "amount": 2}]}])
upsert(st["talk"], [
    {"resident": "tansy", "needs": 12, "key": "talk.tansy.1"}, {"resident": "fig", "needs": 13, "key": "talk.fig.1"},
    {"resident": "tansy", "needs": 15, "key": "talk.tansy.2"}, {"resident": "fig", "needs": 17, "key": "talk.fig.2"}], key="key")
save("story.json", st)

pg = load("pages.json")
for p in pg["pages"]:
    if p["id"] == PAGE:
        p.clear()
        p.update({"id": PAGE, "name_key": "page.buttonbrook_market", "available": True, "scene": "market",
                  "unlock_after": "shop_counter_project", "residents": ["tansy", "fig"], "projects": [x[0] for x in PROJ]})
save("pages.json", pg)
print("market data written")
