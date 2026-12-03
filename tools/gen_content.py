#!/usr/bin/env python3
"""One-time content bootstrap for Mossvale. Writes versioned JSON into the engine's Content folder.
The JSON in Packages/MossvaleEngine/Sources/MossvaleEngine/Content is what ships.
Re-running this script overwrites that JSON: use it for whole-economy rebalancing (effort model), and edit JSON directly for small content changes.
Usage: python3 tools/gen_content.py Packages/MossvaleEngine/Sources/MossvaleEngine/Content"""
import json, math, os, sys

OUT = sys.argv[1]
os.makedirs(OUT, exist_ok=True)
CONTENT_VERSION = 8  # 2: villager gifts, 3: gear, 4: talents, 8: crops only in beds, dishes only on stoves, slower farmer

def L(en, es): return {"en": en, "es": es}

# ---------------------------------------------------------------- balance knobs
BAL = {
    "offlineCapHours": 12, "proOfflineCapHours": 24,
    "clockBackwardToleranceSeconds": 300, "maxTimeDebtHours": 24,
    "masteryThresholds": [max(1, int(round(5 * k ** 2.2 / 50))) for k in range(1, 31)],
    "buildingStages": [0.2, 0.4, 0.6, 0.8],
    "masterySpeedPerLevel": 0.005, "masteryDoublePerLevel": 0.004,
    "collectionStars": [5, 50, 500],
    "baseRequestSlots": 3, "startingCoins": 0,
    "friendshipThresholds": [10, 30, 60, 100, 150],
    "proHelperEnabled": True,
}
def xph(level):   # xp per hour of the best activity at a level
    return 9000 * (1 + level / 8)
# The farmer works at a human pace: an action takes about half a minute, so quantities stay in the tens
# and hundreds. Crops grow only in garden beds and dishes cook only on stoves (garden.json, kitchen.json):
# their "duration" is the bed or stove time behind one unit (CROP_EFFORT of it counts as effort, since that
# time needs the player present), and their XP assumes a few beds or stoves running side by side.
SLOW = 10
CROP_EFFORT = 0.75
GARDEN = {c["activity"]: c for c in json.load(open(os.path.join(OUT, "garden.json")))["crops"]}
KITCHEN = {d["activity"]: d for d in json.load(open(os.path.join(OUT, "kitchen.json")))["dishes"]}
def gather_dur(level):
    return round((3.0 + level * 0.05) * SLOW, 1)
def action_xp(level, dur, mult=1.0):
    return max(5, int(round(xph(level) * dur / 3600 * mult)))

# ---------------------------------------------------------------- skills & zones
skills = [
    ("farming", L("Farming", "Cultivo"), "garden_plots", "leaf"),
    ("fishing", L("Fishing", "Pesca"), "mill_creek", "fish"),
    ("foraging", L("Foraging", "Recolección"), "old_woods", "basket"),
    ("woodcutting", L("Woodcutting", "Leñador"), "old_woods", "tree"),
    ("mining", L("Mining", "Minería"), "quarry", "mountain"),
    ("cooking", L("Cooking", "Cocina"), "farmhouse_kitchen", "pot"),
    ("crafting", L("Crafting", "Artesanía"), "farmhouse_kitchen", "hammer"),
    ("husbandry", L("Husbandry", "Ganadería"), "meadow_corral", "hare"),
]
zones = [
    ("garden_plots", L("Garden Plots", "Los Huertos"), L("Soft soil behind the farmhouse, waiting for seeds.", "Tierra blanda tras la granja, esperando semillas."), None),
    ("mill_creek", L("Mill Creek", "Arroyo del Molino"), L("Clear water that still remembers the mill wheel.", "Agua clara que aún recuerda la rueda del molino."), None),
    ("farmhouse_kitchen", L("Farmhouse Kitchen", "Cocina de la Granja"), L("A warm stove, a long table, a window full of light.", "Un fogón tibio, una mesa larga, una ventana llena de luz."), None),
    ("old_woods", L("Old Woods", "Bosque Viejo"), L("Tall oaks and quiet paths across the creek.", "Robles altos y senderos callados al otro lado del arroyo."), "footbridge"),
    ("quarry", L("Hollow Quarry", "Cantera Hueca"), L("Grey cliffs streaked with copper and moss.", "Acantilados grises con vetas de cobre y musgo."), "workshop"),
    ("meadow_corral", L("Meadow Corral", "Corral del Prado"), L("Long grass, a mended fence, and curious animals.", "Hierba alta, una cerca arreglada y animales curiosos."), "stable"),
]

# ---------------------------------------------------------------- items
items = []
def item(id, name, cat, value, coll=None, rare=False, tool=None, desc=None):
    d = {"id": id, "name": name, "category": cat, "value": value, "art": f"item_{id}"}
    if coll: d["collection"] = coll
    if rare: d["rare"] = True
    if tool: d["tool"] = tool
    if desc: d["description"] = desc
    items.append(d)

crops = [  # id, name, level, building
    ("turnip", L("Turnip", "Nabo"), 1, None), ("carrot", L("Carrot", "Zanahoria"), 4, None),
    ("potato", L("Potato", "Patata"), 8, None), ("wheat", L("Wheat", "Trigo"), 12, None),
    ("cabbage", L("Cabbage", "Col"), 16, "garden_plots"), ("onion", L("Onion", "Cebolla"), 20, "garden_plots"),
    ("strawberry", L("Strawberry", "Fresa"), 25, "garden_plots"), ("tomato", L("Tomato", "Tomate"), 30, "garden_plots"),
    ("pumpkin", L("Pumpkin", "Calabaza"), 35, "garden_plots"), ("sweetcorn", L("Sweetcorn", "Maíz dulce"), 40, "garden_plots"),
    ("garlic", L("Garlic", "Ajo"), 45, "garden_plots"), ("lavender", L("Lavender", "Lavanda"), 50, "garden_plots"),
    ("sunflower", L("Sunflower", "Girasol"), 55, "garden_plots"), ("moonmelon", L("Moonmelon", "Melón lunar"), 63, "greenhouse"),
    ("honeyberry", L("Honeyberry", "Bayamiel"), 72, "greenhouse"),
]
fish = [
    ("minnow", L("Creek minnow", "Pececillo"), 1, None), ("perch", L("Perch", "Perca"), 5, None),
    ("trout", L("Brook trout", "Trucha de arroyo"), 10, None), ("chub", L("Chub", "Cacho"), 15, None),
    ("carp", L("Mirror carp", "Carpa espejo"), 20, None), ("eel", L("River eel", "Anguila de río"), 26, None),
    ("pike", L("Pike", "Lucio"), 32, None), ("catfish", L("Whiskered catfish", "Siluro bigotudo"), 38, None),
    ("salmon", L("Salmon", "Salmón"), 44, None), ("sunfish", L("Sunfish", "Pez sol"), 50, None),
    ("lake_bass", L("Lake bass", "Lubina de lago"), 56, "lighthouse_dock"), ("glassfin", L("Glassfin", "Aleta de cristal"), 64, "lighthouse_dock"),
    ("lanternfish", L("Lanternfish", "Pez linterna"), 72, "lighthouse_dock"),
]
forage = [
    ("wild_mint", L("Wild mint", "Menta silvestre"), 1), ("blackberries", L("Blackberries", "Moras"), 5),
    ("nettle", L("Nettle", "Ortiga"), 9), ("hazelnuts", L("Hazelnuts", "Avellanas"), 14),
    ("chanterelles", L("Chanterelles", "Rebozuelos"), 19), ("elderflower", L("Elderflower", "Flor de saúco"), 24),
    ("ramsons", L("Ramsons", "Ajo de oso"), 29), ("wood_sorrel", L("Wood sorrel", "Acedera"), 34),
    ("pinecones", L("Pinecones", "Piñas"), 39), ("truffle", L("Woodland truffle", "Trufa del bosque"), 46),
    ("dewmoss", L("Dewmoss", "Musgo de rocío"), 54), ("starpetal", L("Starpetal", "Pétalo estelar"), 62),
]
logs = [
    ("pine_log", L("Pine log", "Tronco de pino"), 1), ("birch_log", L("Birch log", "Tronco de abedul"), 8),
    ("oak_log", L("Oak log", "Tronco de roble"), 16), ("willow_log", L("Willow log", "Tronco de sauce"), 25),
    ("maple_log", L("Maple log", "Tronco de arce"), 35), ("cedar_log", L("Cedar log", "Tronco de cedro"), 45),
    ("silverbark_log", L("Silverbark log", "Tronco de platacorteza"), 58),
]
ores = [
    ("stone", L("Field stone", "Piedra de campo"), 1), ("clay", L("Clay", "Arcilla"), 5),
    ("copper_ore", L("Copper ore", "Mineral de cobre"), 10), ("coal", L("Coal", "Carbón"), 16),
    ("iron_ore", L("Iron ore", "Mineral de hierro"), 24), ("quartz", L("Quartz", "Cuarzo"), 32),
    ("silver_ore", L("Silver ore", "Mineral de plata"), 40), ("amethyst", L("Amethyst", "Amatista"), 50),
    ("moonstone", L("Moonstone", "Piedra lunar"), 60),
]
animals = [  # id, name, level, input, building, activity name
    ("egg", L("Egg", "Huevo"), 1, None, None, L("Tend the hens", "Cuidar las gallinas")),
    ("wool", L("Wool", "Lana"), 8, ("turnip", 1), None, L("Shear the sheep", "Esquilar las ovejas")),
    ("milk", L("Milk", "Leche"), 15, ("cabbage", 1), None, L("Milk Clover the cow", "Ordeñar a Trébol")),
    ("goat_milk", L("Goat milk", "Leche de cabra"), 24, ("carrot", 2), None, L("Mind the goats", "Cuidar las cabras")),
    ("honey", L("Honey", "Miel"), 32, None, "apiary", L("Keep the bees", "Cuidar las abejas")),
    ("angora", L("Angora wool", "Lana de angora"), 42, ("carrot", 2), None, L("Brush the angora rabbits", "Cepillar los conejos de angora")),
    ("duck_egg", L("Duck egg", "Huevo de pato"), 52, ("wheat", 2), None, L("Herd the ducks", "Guiar a los patos")),
]
for id, n, lv, b in crops: item(id, n, "crop", 2 + lv // 3, "crops")
for id, n, lv, b in fish: item(id, n, "fish", 3 + lv // 3, "fish")
for id, n, lv in forage: item(id, n, "forage", 2 + lv // 3, "forage")
for id, n, lv in logs: item(id, n, "log", 2 + lv // 3, "minerals")
for id, n, lv in ores: item(id, n, "ore", 2 + lv // 3, "minerals")
for id, n, lv, *_ in animals: item(id, n, "animal", 4 + lv // 3, "animal")
item("feather", L("Feather", "Pluma"), "animal", 2, "animal")
item("beeswax", L("Beeswax", "Cera de abeja"), "animal", 8, "animal")
item("creek_pebble", L("Creek pebble", "Guijarro del arroyo"), "material", 1)
item("driftwood", L("Driftwood", "Madera de deriva"), "material", 1)

rares = [
    ("four_leaf_clover", L("Four-leaf clover", "Trébol de cuatro hojas"), "farming", 6000),
    ("river_pearl", L("River pearl", "Perla de río"), "fishing", 6500),
    ("fairy_ring_cap", L("Fairy-ring cap", "Seta de corro de hadas"), "foraging", 6000),
    ("owl_feather", L("Owl feather", "Pluma de búho"), "foraging", 12000),
    ("amber_resin", L("Amber resin", "Resina de ámbar"), "woodcutting", 6000),
    ("fossil_shell", L("Fossil shell", "Concha fósil"), "mining", 600),
    ("starglass", L("Starglass", "Vidrio estelar"), "mining", 1500),
    ("golden_egg", L("Golden egg", "Huevo de oro"), "husbandry", 5000),
]
for id, n, sk, ch in rares: item(id, n, "rare", 150, "rare", rare=True)

# dishes / materials / tools
dishes = [  # id, name, level, inputs, building
    ("turnip_soup", L("Turnip soup", "Sopa de nabo"), 1, [("turnip", 2)], None),
    ("grilled_minnow", L("Grilled minnows", "Pececillos a la plancha"), 3, [("minnow", 2)], None),
    ("mint_tea", L("Mint tea", "Té de menta"), 6, [("wild_mint", 2)], None),
    ("baked_potato", L("Baked potato", "Patata asada"), 9, [("potato", 1)], None),
    ("grilled_trout", L("Grilled trout", "Trucha a la brasa"), 12, [("trout", 1)], None),
    ("bramble_jam", L("Bramble jam", "Mermelada de moras"), 15, [("blackberries", 3)], None),
    ("flour", L("Flour", "Harina"), 17, [("wheat", 3)], "mill"),
    ("country_bread", L("Country bread", "Pan de campo"), 19, [("flour", 2)], "bakery"),
    ("omelette", L("Herb omelette", "Tortilla de hierbas"), 22, [("egg", 2), ("onion", 1)], None),
    ("mushroom_stew", L("Mushroom stew", "Guiso de setas"), 26, [("chanterelles", 2), ("potato", 1)], None),
    ("fish_pie", L("Creek fish pie", "Pastel de pescado"), 30, [("carp", 1), ("potato", 2), ("flour", 1)], "bakery"),
    ("carrot_cake", L("Carrot cake", "Bizcocho de zanahoria"), 34, [("carrot", 3), ("flour", 1), ("egg", 1)], "bakery"),
    ("smoked_eel", L("Smoked eel", "Anguila ahumada"), 38, [("eel", 1), ("oak_log", 1)], "smokehouse"),
    ("honey_cake", L("Honey cake", "Pastel de miel"), 44, [("honey", 1), ("flour", 2), ("egg", 1)], "bakery"),
    ("salmon_supper", L("Salmon supper", "Cena de salmón"), 50, [("salmon", 1), ("garlic", 1), ("tomato", 1)], None),
    ("pumpkin_pie", L("Pumpkin pie", "Tarta de calabaza"), 56, [("pumpkin", 1), ("flour", 2), ("milk", 1)], "bakery"),
    ("cheese_wheel", L("Cheese wheel", "Rueda de queso"), 62, [("milk", 4)], None),
    ("festival_feast", L("Festival feast", "Banquete de fiesta"), 70, [("pumpkin_pie", 1), ("honey_cake", 1), ("cheese_wheel", 1), ("salmon_supper", 1)], None),
]
friendship_recipes = {"honey_cake": ("odile", 3), "salmon_supper": ("marisol", 3), "cheese_wheel": ("hollis", 3)}
materials = [
    ("pine_planks", L("Pine planks", "Tablones de pino"), 1, [("pine_log", 2)], None),
    ("nettle_twine", L("Nettle twine", "Cordel de ortiga"), 4, [("nettle", 3)], None),
    ("brick", L("Brick", "Ladrillo"), 8, [("clay", 3)], None),
    ("copper_ingot", L("Copper ingot", "Lingote de cobre"), 10, [("copper_ore", 2)], None),
    ("oak_planks", L("Oak planks", "Tablones de roble"), 16, [("oak_log", 2)], None),
    ("garden_fence", L("Garden fence", "Valla de jardín"), 18, [("pine_planks", 2), ("nettle_twine", 1)], None),
    ("iron_ingot", L("Iron ingot", "Lingote de hierro"), 24, [("iron_ore", 2), ("coal", 1)], None),
    ("pane_of_glass", L("Pane of glass", "Panel de vidrio"), 30, [("quartz", 2), ("coal", 1)], None),
    ("woven_cloth", L("Woven cloth", "Tela tejida"), 34, [("wool", 3)], None),
    ("silver_ingot", L("Silver ingot", "Lingote de plata"), 40, [("silver_ore", 2), ("coal", 1)], None),
    ("beeswax_candle", L("Beeswax candle", "Vela de cera"), 44, [("beeswax", 2), ("nettle_twine", 1)], None),
    ("glass_lantern", L("Glass lantern", "Farol de vidrio"), 52, [("pane_of_glass", 1), ("iron_ingot", 1), ("beeswax_candle", 1)], None),
]
tool_lines = [("hoe", "farming", L("hoe", "azada")), ("rod", "fishing", L("rod", "caña")), ("basket", "foraging", L("basket", "cesta")),
              ("axe", "woodcutting", L("axe", "hacha")), ("pick", "mining", L("pick", "pico"))]
tiers = [("wooden", L("Wooden", "de madera"), 0, 1.0), ("copper", L("Copper", "de cobre"), 1, 0.88),
         ("iron", L("Iron", "de hierro"), 2, 0.76), ("silver", L("Silver", "de plata"), 3, 0.64)]
for id, n, lv, ins, b in dishes:
    item(id, n, "dish" if id != "flour" else "material", 4 + lv // 2 + sum(q for _, q in ins), "dishes" if id != "flour" else None)
for id, n, lv, ins, b in materials: item(id, n, "material", 3 + lv // 2)
tool_recipes = []
for tid, sk, tn in tool_lines:
    for tier, tname, ti, speed in tiers:
        iid = f"{tier}_{tid}"
        name = L(f"{tname['en']} {tn['en']}", f"{tn['es'].capitalize()} {tname['es']}")
        item(iid, name, "tool", 0 if ti == 0 else 20 * ti * ti, tool={"skill": sk, "tier": ti, "speed": speed})
        if ti == 1: tool_recipes.append((iid, 10 + tool_lines.index((tid, sk, tn)), [("copper_ingot", 3), ("pine_planks", 2)], "workshop"))
        if ti == 2: tool_recipes.append((iid, 28 + tool_lines.index((tid, sk, tn)), [("iron_ingot", 4), ("oak_planks", 3)], "workshop"))
        if ti == 3: tool_recipes.append((iid, 46 + tool_lines.index((tid, sk, tn)), [("silver_ingot", 5), ("oak_planks", 3)], "workshop"))

# ---------------------------------------------------------------- activities
acts = []
def act(id, skill, zone, name, level, dur, xp, inputs, outputs, building=None, kind="gather", friendship=None, art=None, station=None):
    a = {"id": id, "skill": skill, "zone": zone, "name": name, "level": level, "duration": dur, "xp": xp,
         "inputs": [{"item": i, "qty": q} for i, q in inputs],
         "outputs": [dict(item=o[0], qty=o[1], **({"chance": o[2]} if len(o) > 2 and o[2] < 1 else {})) for o in outputs],
         "kind": kind, "art": art or f"activity_{id}"}
    if station: a["station"] = station
    if building: a["requires"] = {"building": building}
    if friendship: a.setdefault("requires", {})["friendship"] = {"villager": friendship[0], "level": friendship[1]}
    acts.append(a)
rare_by_skill = {}
for id, n, sk, ch in rares: rare_by_skill.setdefault(sk, []).append((id, 1, round(1 / ch, 5)))

def gname(verb_en, verb_es, n):
    return L(f"{verb_en} {n['en'].lower()}", f"{verb_es} {n['es'].lower()}")
for id, n, lv, b in crops:
    c = GARDEN[f"grow_{id}"]
    per = c["seconds"] / c["yield"]
    act(f"grow_{id}", "farming", "garden_plots", gname("Grow", "Cultivar", n), lv, round(per * CROP_EFFORT, 1), action_xp(lv, per / 12), [], [(id, 1)] + rare_by_skill["farming"], b, station="garden")
for id, n, lv, b in fish:
    d = gather_dur(lv)
    extra = [("creek_pebble", 1, 0.25), ("driftwood", 1, 0.20)] if b is None else []
    act(f"fish_{id}", "fishing", "mill_creek", gname("Fish", "Pescar", n), lv, d, action_xp(lv, d), [], [(id, 1)] + extra + rare_by_skill["fishing"], b)
for id, n, lv in forage:
    d = gather_dur(lv)
    act(f"forage_{id}", "foraging", "old_woods", gname("Gather", "Recoger", n), lv, d, action_xp(lv, d), [], [(id, 1)] + rare_by_skill["foraging"])
for id, n, lv in logs:
    d = gather_dur(lv) + 0.5 * SLOW
    nm = n["en"].replace(" log", "").lower(); nme = n["es"].replace("Tronco de ", "")
    act(f"chop_{id}", "woodcutting", "old_woods", L(f"Chop {nm} trees", f"Talar {nme}"), lv, d, action_xp(lv, d), [], [(id, 1)] + rare_by_skill["woodcutting"])
for id, n, lv in ores:
    d = gather_dur(lv) + 0.5 * SLOW
    act(f"mine_{id}", "mining", "quarry", gname("Mine", "Extraer", n), lv, d, action_xp(lv, d), [], [(id, 1), ("fossil_shell", 1, 1/6000)] + ([("starglass", 1, 1/15000)] if lv >= 30 else []))
for id, n, lv, inp, b, an in animals:
    d = gather_dur(lv) + 1.0 * SLOW
    outs = [(id, 1)]
    if id == "egg": outs.append(("feather", 1, 0.25))
    if id == "honey": outs.append(("beeswax", 1, 0.5))
    outs += rare_by_skill["husbandry"]
    # Animals graze: feeding them crops at the farmer's pace would need more than the garden can grow.
    act(f"tend_{id}", "husbandry", "meadow_corral", an, lv, d, action_xp(lv, d, 1.15 if inp else 1.0), [], outs, b, art=f"activity_tend_{id}")
for id, n, lv, ins, b in dishes:
    k = KITCHEN[f"cook_{id}"]
    per = k["seconds"] / k["portions"]
    fr = friendship_recipes.get(id)
    act(f"cook_{id}", "cooking", "farmhouse_kitchen", L(f"Cook {n['en'].lower()}" if id != "flour" else "Mill flour", f"Cocinar {n['es'].lower()}" if id != "flour" else "Moler harina"),
        lv, round(per * CROP_EFFORT, 1), action_xp(lv, per * 0.8, 1.3 + 0.15 * len(ins)), ins, [(id, 1)], b, kind="craft", friendship=fr, station="stove")
for id, n, lv, ins, b in materials:
    d = (3.0 + lv * 0.03) * SLOW
    act(f"craft_{id}", "crafting", "farmhouse_kitchen", L(f"Craft {n['en'].lower()}", f"Fabricar {n['es'].lower()}"), lv, round(d, 2), action_xp(lv, d, 1.3 + 0.15 * len(ins)), ins, [(id, 1)], b, kind="craft")
for iid, lv, ins, b in tool_recipes:
    nm = next(i["name"] for i in items if i["id"] == iid)
    d = 6.0 * SLOW
    act(f"craft_{iid}", "crafting", "farmhouse_kitchen", L(f"Craft {nm['en'].lower()}", f"Fabricar {nm['es'].lower()}"), lv, d, action_xp(lv, d, 8), ins, [(iid, 1)], b, kind="craft")

# ---------------------------------------------------------------- XP table
# target cumulative hours of *nominal* best-activity training to reach each level
pts = [(1, 0), (2, 0.01), (3, 0.03), (5, 0.1), (10, 0.5), (15, 1.3), (20, 3), (30, 9), (40, 20), (50, 40),
       (60, 75), (70, 130), (80, 220), (90, 360), (99, 550)]
def H(l):
    for (a, ha), (b, hb) in zip(pts, pts[1:]):
        if a <= l <= b: return ha + (hb - ha) * (l - a) / (b - a)
    return pts[-1][1]
xp = [0, 0]
for lv in range(1, 99):
    need = xph(max(1, lv - 2)) * (H(lv + 1) - H(lv))
    xp.append(int(xp[-1] + max(20, round(need / 5) * 5)))
xp_table = {"maxLevel": 99, "cumulativeXP": xp[1:]}  # index 0 = level 1


# ---------------------------------------------------------------- effort model (drives quantities, prices, rewards)
act_by_out = {}
for a in acts:
    for k, o in enumerate(a["outputs"]):
        if k == 0 or o["item"] in ("creek_pebble", "driftwood", "feather", "beeswax"):
            act_by_out.setdefault(o["item"], a)
def tool_factor(lv): return 1.0 if lv < 12 else 0.88 if lv < 30 else 0.76 if lv < 48 else 0.64
_sec = {}
def sec(item_id):
    """Nominal seconds of play to produce one unit, including its ingredients."""
    if item_id in _sec: return _sec[item_id]
    a = act_by_out[item_id]
    chance = next((o.get("chance", 1) for o in a["outputs"] if o["item"] == item_id), 1)
    d = a["duration"] * (tool_factor(a["level"]) * 0.9 if a["kind"] == "gather" else 0.95) / chance
    d += sum(i["qty"] * sec(i["item"]) for i in a["inputs"])
    _sec[item_id] = d
    return d
def item_level(item_id): return act_by_out[item_id]["level"] if item_id in act_by_out else 1
def vps(lv): return 0.2 + lv * 0.015          # coins per second of effort when selling
def nice(q):
    q = max(1, q)
    if q < 10: return int(round(q))
    if q < 50: return int(round(q / 5) * 5)
    if q < 200: return int(round(q / 10) * 10)
    return int(round(q / 25) * 25)
def split(effort_h, ids):
    """Quantities so each listed item takes an equal share of `effort_h` hours. (id, n) pins a fixed amount."""
    out, free = [], [i for i in ids if isinstance(i, str)]
    fixed_t = sum(n * sec(i) for i, n in [x for x in ids if not isinstance(x, str)])
    left = max(0.0, effort_h * 3600 - fixed_t)
    for i in ids:
        if isinstance(i, str): out.append((i, nice(left / len(free) / sec(i))))
        else: out.append(i)
    return out
_vsec = {}
def vsec(item_id):
    """Seconds behind one unit for its *price*: like sec(), but beds and stoves work side by side (about six
    beds, three stoves), so a crop or dish sells for what that share of time earns, not the whole wait."""
    if item_id in _vsec: return _vsec[item_id]
    a = act_by_out[item_id]
    if a.get("station") == "garden":
        d = sec(item_id) / 6
    elif a.get("station") == "stove":
        d = a["duration"] / 3 + sum(i["qty"] * vsec(i["item"]) for i in a["inputs"])
    else:
        chance = next((o.get("chance", 1) for o in a["outputs"] if o["item"] == item_id), 1)
        d = a["duration"] * (tool_factor(a["level"]) * 0.9 if a["kind"] == "gather" else 0.95) / chance
        d += sum(i["qty"] * vsec(i["item"]) for i in a["inputs"])
    _vsec[item_id] = d
    return d
for it in items:
    if it["id"] in act_by_out and it["category"] != "tool":
        it["value"] = max(1, int(round(vsec(it["id"]) * vps(item_level(it["id"])) * (1.0 if act_by_out[it["id"]]["kind"] == "gather" else 1.15))))
def effort(hours, stage_level, *ids):
    its = split(hours, list(ids))
    coins = nice(hours * 3600 * vps(stage_level) * 0.5)
    return {"coins": coins, "items": [{"item": i, "qty": q} for i, q in its]}

# ---------------------------------------------------------------- buildings
def cost(coins, *its): return {"coins": coins, "items": [{"item": i, "qty": q} for i, q in its]}
buildings = [
    dict(id="garden_plots", name=L("Garden Plots", "Los Huertos"), cost={"coins": 10, "items": [{"item": "turnip", "qty": 12}]}, requires={},
         unlocks=[{"type": "text", "text": L("Two more garden beds", "Dos bancales más en el huerto")}, {"type": "speedBonus", "skill": "farming", "value": 0.10}],
         story=L("The beds are turned and the paths are swept. Something green is already peeking out.", "Los bancales están removidos y los caminos barridos. Algo verde ya asoma.")),
    dict(id="footbridge", name=L("Footbridge", "La Pasarela"), cost=effort(0.5, 3, "creek_pebble", "driftwood"), requires={"building": "garden_plots"},
         unlocks=[{"type": "zone", "zone": "old_woods"}],
         story=L("The old stones sit snug again. The far bank, and the woods beyond it, are yours to explore.", "Las viejas piedras vuelven a encajar. La otra orilla, y el bosque, te esperan.")),
    dict(id="workshop", name=L("Workshop", "El Taller"), cost=effort(1.5, 8, "pine_planks", "nettle_twine"), requires={"building": "footbridge"},
         unlocks=[{"type": "zone", "zone": "quarry"}, {"type": "text", "text": L("Tool recipes", "Recetas de herramientas")}],
         story=L("Sawdust, a sharp bench, a lantern hook. The quarry path behind it is open at last.", "Serrín, un banco afilado, un gancho para el farol. El camino a la cantera está abierto.")),
    dict(id="mill", name=L("Mill", "El Molino"), cost=effort(4, 14, "pine_planks", "stone", "wheat"), requires={"building": "workshop"},
         unlocks=[{"type": "text", "text": L("Mill flour on the stoves", "Moler harina en los fogones")}, {"type": "speedBonus", "skill": "farming", "value": 0.05}],
         story=L("The wheel turns, slow and steady. Tomás stands very still and listens.", "La rueda gira, lenta y firme. Tomás se queda quieto, escuchando.")),
    dict(id="stable", name=L("Stable", "El Establo"), cost=effort(8, 20, "oak_planks", "garden_fence", "copper_ingot", "stone"), requires={"building": "mill"},
         unlocks=[{"type": "zone", "zone": "meadow_corral"}],
         story=L("Fresh straw, a mended gate. Hens wander in as if they had been waiting.", "Paja fresca, una puerta arreglada. Las gallinas entran como si esperaran.")),
    dict(id="bakery", name=L("Bakery", "La Panadería"), cost=effort(12, 24, "brick", "oak_planks", "flour", "copper_ingot"), requires={"building": "stable"},
         unlocks=[{"type": "text", "text": L("Bread, pies and cakes", "Pan, tartas y pasteles")}, {"type": "xpBonus", "skill": "cooking", "value": 0.10}],
         story=L("The oven breathes again. The whole valley smells like Sunday.", "El horno respira otra vez. Todo el valle huele a domingo.")),
    dict(id="market", name=L("Market", "El Mercado"), cost=effort(18, 30, "garden_fence", "country_bread", "iron_ingot", "strawberry"), requires={"building": "bakery"},
         unlocks=[{"type": "requestSlots", "value": 1}, {"type": "sellBonus", "value": 0.25}],
         story=L("Striped awnings snap in the breeze. Neighbours stop to chat, and to ask for things.", "Los toldos ondean con la brisa. Los vecinos se paran a charlar, y a pedir cosas.")),
    dict(id="apiary", name=L("Apiary", "El Colmenar"), cost=effort(30, 40, "oak_planks", "lavender", "woven_cloth", "brick", "chanterelles"), requires={"building": "market"},
         unlocks=[{"type": "text", "text": L("Keep the bees (Husbandry 32)", "Cuidar las abejas (Granja 32)")}, {"type": "speedBonus", "skill": "foraging", "value": 0.10}],
         story=L("A low hum settles over the lavender. The hives are full of quiet work.", "Un zumbido suave cubre la lavanda. Las colmenas trabajan en silencio.")),
    dict(id="smokehouse", name=L("Smokehouse", "El Ahumadero"), cost=effort(45, 44, "brick", "oak_log", "iron_ingot", "eel", "willow_log"), requires={"building": "apiary"},
         unlocks=[{"type": "text", "text": L("Smoked eel", "Anguila ahumada")}, {"type": "speedBonus", "skill": "fishing", "value": 0.10}],
         story=L("Thin blue smoke curls from the chimney. Marisol says it smells like her grandfather.", "Un humo azul sale de la chimenea. Marisol dice que huele a su abuelo.")),
    dict(id="greenhouse", name=L("Greenhouse", "El Invernadero"), cost=effort(65, 50, "pane_of_glass", "maple_log", "silver_ingot", "sunflower", "quartz", "garlic"), requires={"building": "smokehouse"},
         unlocks=[{"type": "text", "text": L("Moonmelons, honeyberries and two more beds", "Melones lunares, bayamieles y dos bancales más")}, {"type": "xpBonus", "skill": "farming", "value": 0.10}],
         story=L("Warm glass, fogged at the corners. Strange seeds from Wren's pockets finally have a home.", "Cristal tibio, empañado en las esquinas. Las semillas raras de Wren por fin tienen hogar.")),
    dict(id="lighthouse_dock", name=L("Lighthouse Dock", "Muelle del Faro"), cost=effort(90, 56, "glass_lantern", "cedar_log", "silver_ingot", "salmon", "amethyst", "pinecones"), requires={"building": "greenhouse"},
         unlocks=[{"type": "text", "text": L("Deep-lake fishing", "Pesca en el lago hondo")}],
         story=L("The lamp is lit for the first time in years. Boats on the lake answer with their own small lights.", "El faro se enciende por primera vez en años. Las barcas responden con sus lucecitas.")),
    dict(id="festival_square", name=L("Festival Square", "Plaza de la Fiesta"), cost=effort(130, 65, ("festival_feast", 5), "woven_cloth", "glass_lantern", "sunflower", "honey_cake", "angora", "moonmelon"), requires={"building": "lighthouse_dock"},
         unlocks=[{"type": "xpBonus", "skill": "all", "value": 0.10}, {"type": "cosmetic", "id": "festival_bunting"}],
         story=L("Lanterns, music, a long table for everyone. The valley is not forgotten anymore.", "Faroles, música, una mesa larga para todos. El valle ya no está olvidado.")),
]
MAP = {"garden_plots": (0.83, 0.80), "footbridge": (0.56, 0.78), "workshop": (0.72, 0.56), "mill": (0.55, 0.60),
       "stable": (0.34, 0.58), "bakery": (0.86, 0.57), "market": (0.79, 0.69), "apiary": (0.95, 0.70),
       "smokehouse": (0.64, 0.48), "greenhouse": (0.92, 0.85), "lighthouse_dock": (0.48, 0.29), "festival_square": (0.68, 0.71)}
for i, b in enumerate(buildings):
    b["order"] = i + 1; b["art"] = f"building_{b['id']}"
    b["map"] = {"x": MAP[b["id"]][0], "y": MAP[b["id"]][1]}

# ---------------------------------------------------------------- building upgrades (levels 2-5)
# Each restored building can be upgraded four times: half the effort in its own materials, half in coins.
# Every level adds a small permanent bonus themed on the building, so coins always have something to buy.
THEME = {"garden_plots": ("speedBonus", "farming", 0.05), "footbridge": ("speedBonus", "fishing", 0.05),
         "workshop": ("speedBonus", "crafting", 0.05), "mill": ("xpBonus", "farming", 0.05),
         "stable": ("speedBonus", "husbandry", 0.05), "bakery": ("speedBonus", "cooking", 0.05),
         "market": ("sellBonus", None, 0.05), "apiary": ("speedBonus", "foraging", 0.05),
         "smokehouse": ("xpBonus", "fishing", 0.05), "greenhouse": ("xpBonus", "farming", 0.04),
         "lighthouse_dock": ("xpBonus", "fishing", 0.04), "festival_square": ("xpBonus", "all", 0.03)}
STAGE = {"garden_plots": 1, "footbridge": 3, "workshop": 8, "mill": 14, "stable": 20, "bakery": 24, "market": 30,
         "apiary": 40, "smokehouse": 44, "greenhouse": 50, "lighthouse_dock": 56, "festival_square": 65}
for b in buildings:
    E = sum(c["qty"] * sec(c["item"]) for c in b["cost"]["items"]) / 3600
    mats = [c["item"] for c in b["cost"]["items"] if c["item"] != "festival_feast"][:2]
    t, sk, v = THEME[b["id"]]
    ups = []
    for ul in range(2, 6):
        eff = E * 0.15 * (ul - 1) + 0.25 * (ul - 1)
        its = split(eff * 0.5, mats)
        coins = nice(eff * 0.5 * 3600 * vps(STAGE[b["id"]]))
        effect = {"type": t, "value": v}
        if sk: effect["skill"] = sk
        ups.append({"level": ul, "cost": {"coins": coins, "items": [{"item": i, "qty": q} for i, q in its]}, "effects": [effect]})
    b["upgrades"] = ups

# ---------------------------------------------------------------- valley level (renown)
VALLEY = {
    "thresholds": [0] + [int(round(40 * (n - 1) ** 1.85 / 5) * 5) for n in range(2, 41)],
    "points": {"skillLevel": 5, "discovery": 10, "star": 5, "page": 100, "friendship": 25,
               "requestBase": 20, "requestPerOrder": 15, "restorePerOrder": 100, "upgradePerLevel": 30},
    "rewards": [],
}
for n in range(2, 41):
    VALLEY["rewards"].append({"level": n, "reward": {"type": "coins", "amount": nice(30 * n ** 1.7)}})
for n, eff in [(5, {"type": "requestSlots", "value": 1}), (10, {"type": "xpBonus", "skill": "all", "value": 0.02}),
               (15, {"type": "requestSlots", "value": 1}), (20, {"type": "xpBonus", "skill": "all", "value": 0.02}),
               (25, {"type": "sellBonus", "value": 0.05}), (30, {"type": "xpBonus", "skill": "all", "value": 0.02}),
               (35, {"type": "speedBonus", "skill": "all", "value": 0.03})]:
    VALLEY["rewards"].append({"level": n, "effect": eff})
VALLEY["rewards"].sort(key=lambda r: (r["level"], "effect" in r))

# ---------------------------------------------------------------- villagers
villagers = [
    dict(id="tomas", name="Tomás", requires={}, role=L("The old miller", "El viejo molinero"),
         personality=L("Gentle, wistful, slow to ask for help.", "Amable, nostálgico, le cuesta pedir ayuda."),
         beats={2: L("I whistled while sweeping today. First time in years.", "Hoy he silbado mientras barría. Hacía años."),
                4: L("Elena would have named one of the sails after you.", "Elena le habría puesto tu nombre a una de las aspas."),
                1: L("You remind me of someone who used to farm here. In a good way.", "Me recuerdas a alguien que cultivaba aquí. Para bien."),
                3: L("I kept the mill key all these years. Just in case.", "Guardé la llave del molino todos estos años. Por si acaso."),
                5: L("Take my old cap. It always knew where the wind was going.", "Toma mi gorra vieja. Siempre supo hacia dónde iba el viento.")},
         rewards={2: {"type": "coins", "amount": 150}, 5: {"type": "cosmetic", "id": "millers_cap"}}),
    dict(id="marisol", name="Marisol", requires={}, role=L("Fisher and dreamer", "Pescadora y soñadora"),
         personality=L("Bold, restless, always looking at the far shore.", "Valiente, inquieta, siempre mirando la otra orilla."),
         beats={2: L("I put you on my map. A little X that says ‘good people’.", "Te he puesto en mi mapa. Una X pequeña que dice «buena gente»."),
                4: L("When the wind blows off the sea, it smells like a promise.", "Cuando el viento sopla del mar, huele a promesa."),
                1: L("Most people hear water. I hear directions.", "La gente oye agua. Yo oigo caminos."),
                3: L("My grandfather's salmon recipe. Don't tell anyone it's mostly garlic.", "La receta de salmón de mi abuelo. No digas que es casi todo ajo."),
                5: L("Someday the lighthouse will shine again. I want to be the one who lights it.", "Algún día el faro volverá a brillar. Quiero ser yo quien lo encienda.")},
         rewards={3: {"type": "recipe", "id": "cook_salmon_supper"}, 5: {"type": "pet", "id": "otter"}}),
    dict(id="wren", name="Wren", requires={"building": "footbridge"}, role=L("Young herbalist", "Joven herbolaria"),
         personality=L("Curious, chatty, pockets full of seeds.", "Curiosa, parlanchina, con los bolsillos llenos de semillas."),
         beats={2: L("I pressed a flower for you. It is a bit squashed. That is how pressing works.", "Te he prensado una flor. Está un poco aplastada. Así se prensan."),
                4: L("Grandma would have liked you. She liked patient people.", "A la abuela le habrías caído bien. Le gustaba la gente paciente."),
                1: L("Did you know nettles are nicer when you're polite to them? I'm mostly sure.", "¿Sabías que las ortigas son más amables si les hablas bien? Casi seguro."),
                3: L("This little hedgehog follows me everywhere. I think he likes you more.", "Este erizo me sigue a todas partes. Creo que tú le gustas más."),
                5: L("I wrote your name in my plant book. Under 'good things that grow'.", "Escribí tu nombre en mi libro de plantas. En 'cosas buenas que crecen'.")},
         rewards={3: {"type": "pet", "id": "hedgehog"}, 4: {"type": "coins", "amount": 600}}),
    dict(id="bram", name="Bram", requires={"building": "workshop"}, role=L("The smith", "El herrero"),
         personality=L("Gruff, honest, secretly soft-hearted.", "Gruñón, honrado, tierno en secreto."),
         beats={2: L("You can use my anvil. If you clean it.", "Puedes usar mi yunque. Si lo limpias."),
                4: L("Here, ingots. I had spares. Do not ask.", "Toma, lingotes. Me sobraban. No preguntes."),
                1: L("Hm. Good grip. You can stay.", "Hm. Buen pulso. Puedes quedarte."),
                3: L("Made you an apron. Don't make it a whole thing.", "Te hice un delantal. No hagas un drama."),
                5: L("My father built that bridge. You fixed it. We're even, I suppose.", "Mi padre construyó ese puente. Tú lo arreglaste. Estamos en paz, supongo.")},
         rewards={3: {"type": "cosmetic", "id": "leather_apron"}, 4: {"type": "item", "id": "iron_ingot", "amount": 15}}),
    dict(id="odile", name="Odile", requires={"building": "mill"}, role=L("The baker", "La panadera"),
         personality=L("Warm, loud, laughs before the joke ends.", "Cálida, ruidosa, se ríe antes de que acabe el chiste."),
         beats={2: L("I always save you the biggest bun. Do not tell Wren.", "Siempre te guardo el bollo más grande. No se lo digas a Wren."),
                4: L("You are family now. That means you help with the dishes.", "Ya eres de la familia. Eso significa que ayudas a fregar."),
                1: L("Flour on my nose? Always. It's my signature look.", "¿Harina en la nariz? Siempre. Es mi estilo."),
                3: L("My honey cake recipe. Guard it with your life, or at least your apron.", "Mi receta de pastel de miel. Protégela con tu vida, o al menos con tu delantal."),
                5: L("Here, a scarf. It's dusty, like everything I love.", "Toma, una bufanda. Tiene harina, como todo lo que quiero.")},
         rewards={3: {"type": "recipe", "id": "cook_honey_cake"}, 5: {"type": "cosmetic", "id": "flour_scarf"}}),
    dict(id="hollis", name="Hollis", requires={"building": "stable"}, role=L("The shepherd", "El pastor"),
         personality=L("Quiet, patient, speaks mostly to sheep.", "Callado, paciente, habla sobre todo con ovejas."),
         beats={2: L("The dog wags at you. He hardly ever does.", "El perro te mueve la cola. Casi nunca lo hace."),
                4: L("I will teach you to whistle to the sheep. It is easy. It took me twenty years.", "Te enseñaré a silbarles a las ovejas. Es fácil. Yo tardé veinte años."),
                1: L("The flock trusts you. That's rare.", "El rebaño confía en ti. Eso es raro."),
                3: L("Cheese takes patience. You have plenty.", "El queso pide paciencia. Tú tienes de sobra."),
                5: L("This pup was the smallest of the litter. She chose you.", "Esta cachorra era la más pequeña. Ella te eligió.")},
         rewards={3: {"type": "recipe", "id": "cook_cheese_wheel"}, 5: {"type": "pet", "id": "sheepdog_pup"}}),
]
for v in villagers:
    v["art"] = f"villager_{v['id']}"
    fr = []
    for lvl in range(1, 6):
        e = {"level": lvl}
        if lvl in v["beats"]: e["line"] = v["beats"][lvl]
        if lvl in v["rewards"]: e["reward"] = v["rewards"][lvl]
        fr.append(e)
    v["friendship"] = fr
    del v["beats"]; del v["rewards"]

# ---------------------------------------------------------------- gifts (friendship)
# Villagers sometimes leave a gift at your door. Checked once per simulated hour per present villager with at
# least one heart; the chance grows with friendship and a cooldown keeps it to about one a day at five hearts.
# Each entry: who, from which heart level, weight, what (item + qty range, coins range, or a keepsake cosmetic), line.
GIFTS = {"chancePerHour": [0, 0.03, 0.05, 0.08, 0.12, 0.18], "cooldownHours": 16, "entries": []}
def gift(vid, gid, lvl, w, line, item=None, qty=None, coins=None, cosmetic=None):
    e = {"id": f"{vid}_{gid}", "villager": vid, "minLevel": lvl, "weight": w, "line": line}
    if item: e["item"] = item; e["qty"] = qty
    if coins: e["coins"] = coins
    if cosmetic: e["cosmetic"] = cosmetic
    GIFTS["entries"].append(e)
# Tomás, the miller
gift("tomas", "flour", 1, 10, L("Extra flour from the old stones. Bake something nice.", "Harina de sobra de las piedras viejas. Hornea algo rico."), "flour", [4, 8])
gift("tomas", "wheat", 1, 10, L("The wind bent these too early. Still good for the mill.", "El viento los dobló antes de tiempo. Aún sirven para el molino."), "wheat", [12, 20])
gift("tomas", "coins", 2, 8, L("Found these in a coat I haven't worn in years. Take them.", "Encontré esto en un abrigo que no uso hace años. Tómalo."), coins=[80, 160])
gift("tomas", "planks", 3, 6, L("Spare planks from the mill loft. I won't climb up there again.", "Tablones que sobraban en el altillo del molino. Yo ya no subo ahí."), "oak_planks", [6, 10])
gift("tomas", "clover", 4, 3, L("Found it by the millrace. Luck should be shared.", "La encontré junto al canal del molino. La suerte hay que compartirla."), "four_leaf_clover", [1, 1])
gift("tomas", "keepsake", 5, 8, L("This weathervane sat on the mill for forty years. It should watch over you now.", "Esta veleta estuvo cuarenta años sobre el molino. Ahora que te cuide a ti."), cosmetic="tomas_weathervane")
# Marisol, fisher
gift("marisol", "minnows", 1, 10, L("Caught too many. Don't tell the river.", "Pesqué de más. No se lo digas al río."), "minnow", [10, 20])
gift("marisol", "perch", 1, 10, L("These perch practically jumped into my bucket.", "Estas percas prácticamente saltaron a mi cubo."), "perch", [8, 14])
gift("marisol", "driftwood", 2, 8, L("Driftwood from the far bend. It's travelled more than me. For now.", "Madera de deriva del recodo lejano. Ha viajado más que yo. Por ahora."), "driftwood", [2, 4])
gift("marisol", "trout", 3, 6, L("Grilled them on the bank at sunrise. Saved you some.", "Las asé en la orilla al amanecer. Te guardé unas."), "grilled_trout", [2, 4])
gift("marisol", "pearl", 4, 3, L("A pearl, from the oyster bed nobody believes in. Except us.", "Una perla del banco de ostras en el que nadie cree. Menos nosotras."), "river_pearl", [1, 1])
gift("marisol", "keepsake", 5, 8, L("Sea glass from every shore I've reached. One day there'll be more.", "Vidrio de mar de cada orilla a la que llegué. Algún día habrá más."), cosmetic="marisol_seaglass")
# Wren, herbalist
gift("wren", "mint", 1, 10, L("Mint! I talked to it nicely, so it should be extra minty.", "¡Menta! Le hablé bonito, así que debería estar extra mentolada."), "wild_mint", [10, 18])
gift("wren", "nettle", 1, 10, L("Nettles, picked politely. Mostly no stings.", "Ortigas, recogidas con educación. Casi sin picaduras."), "nettle", [10, 18])
gift("wren", "elderflower", 2, 8, L("Elderflowers smell like the start of summer. I bottled a little.", "Las flores de saúco huelen a comienzo de verano. Embotellé un poquito."), "elderflower", [6, 10])
gift("wren", "tea", 3, 6, L("Mint tea for long days. I wrote the recipe on the jar. Badly.", "Té de menta para días largos. Escribí la receta en el frasco. Mal."), "mint_tea", [2, 4])
gift("wren", "fairy", 4, 3, L("I found a fairy ring! I only took one. They don't mind one.", "¡Encontré un anillo de hadas! Solo tomé uno. Uno no les molesta."), "fairy_ring_cap", [1, 1])
gift("wren", "keepsake", 5, 8, L("A flower crown. It's for you, and also for the flowers.", "Una corona de flores. Es para ti, y también para las flores."), cosmetic="wren_flower_crown")
# Bram, smith
gift("bram", "stone", 1, 10, L("Good stone. Don't waste it.", "Piedra buena. No la desperdicies."), "stone", [15, 25])
gift("bram", "coal", 1, 10, L("Coal. Forge had extra. That's all.", "Carbón. A la forja le sobraba. Eso es todo."), "coal", [8, 12])
gift("bram", "copper", 2, 8, L("Copper bars. Mine were cooling anyway.", "Lingotes de cobre. Los míos se estaban enfriando igual."), "copper_ingot", [3, 5])
gift("bram", "iron", 3, 6, L("Iron. You'll need it. Don't thank me.", "Hierro. Lo vas a necesitar. No me lo agradezcas."), "iron_ingot", [2, 4])
gift("bram", "fossil", 4, 3, L("Split a rock and this was inside. Older than both of us.", "Partí una roca y esto estaba dentro. Más viejo que tú y yo."), "fossil_shell", [1, 1])
gift("bram", "keepsake", 5, 8, L("Forged a horseshoe for your door. For luck. Hm.", "Forjé una herradura para tu puerta. Para la suerte. Hm."), cosmetic="bram_horseshoe")
# Odile, baker
gift("odile", "bread", 1, 10, L("Still warm! Eat it now, not later. Later is for crumbs.", "¡Todavía caliente! Cómelo ahora, no después. Después es para las migas."), "country_bread", [1, 2])
gift("odile", "eggs", 1, 10, L("Eggs! I bought too many again. It's a lifestyle.", "¡Huevos! Volví a comprar de más. Es un estilo de vida."), "egg", [6, 10])
gift("odile", "jam", 2, 8, L("Bramble jam, the jar with the wobbly lid. The best one.", "Mermelada de moras, el frasco de la tapa torcida. El mejor."), "bramble_jam", [2, 3])
gift("odile", "cake", 3, 6, L("A whole honey cake. Don't share it. Okay, share it.", "Un pastel de miel entero. No lo compartas. Bueno, compártelo."), "honey_cake", [1, 1])
gift("odile", "golden", 4, 3, L("One of the hens laid gold! I'm not even joking. Look!", "¡Una gallina puso oro! Y no es broma. ¡Mira!"), "golden_egg", [1, 1])
gift("odile", "keepsake", 5, 8, L("My picnic basket. Fill it with good days.", "Mi cesta de picnic. Llénala de días buenos."), cosmetic="odile_picnic_basket")
# Hollis, shepherd
gift("hollis", "wool", 1, 10, L("Spring wool. The flock wanted you to have it.", "Lana de primavera. El rebaño quería que fuera tuya."), "wool", [4, 8])
gift("hollis", "eggs", 1, 10, L("Eggs. The hens were generous.", "Huevos. Las gallinas fueron generosas."), "egg", [8, 12])
gift("hollis", "milk", 2, 8, L("Fresh milk. Drink it before the cat finds out.", "Leche fresca. Bébela antes de que se entere el gato."), "milk", [4, 6])
gift("hollis", "cheese", 3, 6, L("A wheel of cheese. It took its time. Worth it.", "Una rueda de queso. Se tomó su tiempo. Valió la pena."), "cheese_wheel", [1, 1])
gift("hollis", "owl", 4, 3, L("An owl dropped this over the pasture. She was watching you too.", "Una lechuza dejó caer esto sobre el prado. También te miraba."), "owl_feather", [1, 1])
gift("hollis", "keepsake", 5, 8, L("My old crook. It knows the way home.", "Mi viejo cayado. Conoce el camino a casa."), cosmetic="hollis_crook")

# ---------------------------------------------------------------- gear (equipment with rolled stats)
# Four slots, each with its own main stat (hat: XP, gloves: double harvest, boots: speed, charm: per charm).
# Pieces drop while working (about one per `dropEveryMinutes` of activity, item level = that skill's level) or are
# made at the Workshop (item level = Crafting level). Rarity decides how many stat lines and how strong they are;
# item level scales them: value = random(min..max) * rarity mult * (1 + (ilvl - 1) / ilvlScale), "all skills" lines * allFactor.
GEAR = {
    "dropEveryMinutes": 240, "bagSize": 30, "ilvlScale": 40, "allFactor": 0.5, "allChance": 0.15,
    "craftRequires": "workshop",
    "slots": ["hat", "gloves", "boots", "charm"],
    "rarities": [
        {"id": "common", "name": L("Common", "Común"), "lines": 1, "mult": 1.0, "drop": 60, "craft": 50, "salvage": 15},
        {"id": "uncommon", "name": L("Uncommon", "Poco común"), "lines": 2, "mult": 1.25, "drop": 26, "craft": 30, "salvage": 30},
        {"id": "rare", "name": L("Rare", "Rara"), "lines": 2, "mult": 1.6, "drop": 10, "craft": 14, "salvage": 60},
        {"id": "epic", "name": L("Epic", "Épica"), "lines": 3, "mult": 2.0, "drop": 3.5, "craft": 5, "salvage": 120},
        {"id": "legendary", "name": L("Legendary", "Legendaria"), "lines": 4, "mult": 2.6, "drop": 0.5, "craft": 1, "salvage": 250},
    ],
    "stats": [
        {"id": "speed", "min": 0.02, "max": 0.04},
        {"id": "xp", "min": 0.02, "max": 0.04},
        {"id": "double", "min": 0.01, "max": 0.02},
        {"id": "rare", "min": 0.05, "max": 0.10},
    ],
    "bases": [],
}
def gbase(id, slot, name, skills, main, lvl, coins, items):
    GEAR["bases"].append({"id": id, "slot": slot, "name": name, "skills": skills, "main": main, "art": f"gear_{id}",
                          "craft": {"level": lvl, "coins": coins, "items": [{"item": i, "qty": q} for i, q in items]}})
gbase("straw_hat", "hat", L("Straw hat", "Sombrero de paja"), ["farming", "foraging"], "xp", 1, 60, [("wheat", 20)])
gbase("fishers_cap", "hat", L("Fisher's cap", "Gorra de pescador"), ["fishing"], "xp", 6, 80, [("nettle_twine", 6)])
gbase("miners_helmet", "hat", L("Miner's helmet", "Casco de minero"), ["mining", "woodcutting"], "xp", 12, 150, [("copper_ingot", 8), ("coal", 10)])
gbase("chef_hat", "hat", L("Chef's hat", "Gorro de cocinero"), ["cooking", "husbandry"], "xp", 15, 200, [("woven_cloth", 3)])
gbase("garden_gloves", "gloves", L("Garden gloves", "Guantes de jardín"), ["farming", "husbandry"], "double", 3, 70, [("nettle_twine", 4), ("carrot", 10)])
gbase("oven_mitts", "gloves", L("Oven mitts", "Manoplas de horno"), ["cooking"], "double", 8, 100, [("nettle_twine", 6), ("wheat", 10)])
gbase("work_gloves", "gloves", L("Work gloves", "Guantes de trabajo"), ["woodcutting", "crafting"], "double", 10, 120, [("nettle_twine", 8), ("copper_ingot", 3)])
gbase("wool_gloves", "gloves", L("Wool gloves", "Guantes de lana"), ["fishing", "foraging"], "double", 20, 260, [("wool", 10), ("woven_cloth", 1)])
gbase("clogs", "boots", L("Wooden clogs", "Zuecos de madera"), ["farming", "husbandry"], "speed", 2, 60, [("pine_planks", 8)])
gbase("wading_boots", "boots", L("Wading boots", "Botas de agua"), ["fishing"], "speed", 5, 90, [("pine_planks", 6), ("nettle_twine", 5)])
gbase("hiking_boots", "boots", L("Hiking boots", "Botas de monte"), ["foraging", "woodcutting"], "speed", 9, 120, [("oak_planks", 4), ("nettle_twine", 6)])
gbase("work_boots", "boots", L("Work boots", "Botas de trabajo"), ["mining", "crafting", "cooking"], "speed", 14, 180, [("iron_ingot", 4), ("oak_planks", 6)])
gbase("river_stone", "charm", L("Polished river stone", "Piedra de río pulida"), ["fishing"], "speed", 4, 70, [("creek_pebble", 10), ("nettle_twine", 2)])
gbase("clover_charm", "charm", L("Pressed clover", "Trébol prensado"), ["foraging", "farming"], "rare", 7, 90, [("blackberries", 20), ("nettle_twine", 2)])
gbase("honey_amulet", "charm", L("Honey amulet", "Amuleto de miel"), ["husbandry", "cooking"], "double", 22, 300, [("beeswax", 4), ("honey", 6)])
gbase("moonstone_pendant", "charm", L("Moonstone pendant", "Colgante de piedra lunar"), ["all"], "xp", 30, 500, [("moonstone", 3), ("silver_ingot", 2)])

# ---------------------------------------------------------------- talent tree ("Roots of the valley")
# Points: 1 per Valley level above 1, plus 1 each time a skill reaches a multiple of 10 (computed, never stored).
# Five branches; a tier opens once that many points are spent in the branch. Each rank applies the node's effects once.
# Effect types beyond the usual speedBonus / xpBonus / sellBonus: doubleChance, rareFind, gearDrop (more drops),
# dropLuck / craftLuck (rarer pieces), craftIlvl (+item level when crafting), giftChance, bagSize, offlineHours.
TALENTS = {"tiers": [0, 4, 9], "respecCoinsPerPoint": 60, "pointsPerValleyLevel": 1, "pointsEverySkillLevels": 10, "branches": []}
def branch(id, name, desc, art, nodes):
    TALENTS["branches"].append({"id": id, "name": name, "description": desc, "art": art, "nodes": nodes})
def node(id, tier, name, ranks, effects, keystone=False):
    d = {"id": id, "tier": tier, "name": name, "maxRank": ranks, "effects": effects}
    if keystone: d["keystone"] = True
    return d
def fx(type, value, skill=None):
    e = {"type": type, "value": value}
    if skill: e["skill"] = skill
    return e
branch("harvest", L("Harvest", "Cosecha"), L("Farming and foraging", "Cultivo y recolección"), "skill_farming", [
    node("green_hands", 0, L("Green hands", "Manos verdes"), 5, [fx("speedBonus", 0.02, "farming")]),
    node("forager_eye", 0, L("Forager's eye", "Ojo de recolector"), 5, [fx("speedBonus", 0.02, "foraging")]),
    node("double_furrow", 1, L("Double furrow", "Surco doble"), 5, [fx("doubleChance", 0.01, "farming")]),
    node("generous_basket", 1, L("Generous basket", "Cesta generosa"), 5, [fx("doubleChance", 0.01, "foraging")]),
    node("seasons", 1, L("Know the seasons", "Saber de estaciones"), 3, [fx("xpBonus", 0.03, "farming"), fx("xpBonus", 0.03, "foraging")]),
    node("fertile_ground", 2, L("Fertile ground", "Tierra fértil"), 1, [fx("speedBonus", 0.08, "farming"), fx("speedBonus", 0.08, "foraging")], True),
])
branch("water", L("Water", "Agua"), L("Fishing", "Pesca"), "skill_fishing", [
    node("steady_line", 0, L("Steady line", "Sedal firme"), 5, [fx("speedBonus", 0.02, "fishing")]),
    node("river_lore", 0, L("River lore", "Saber del río"), 5, [fx("xpBonus", 0.02, "fishing")]),
    node("full_net", 1, L("Full net", "Red llena"), 5, [fx("doubleChance", 0.012, "fishing")]),
    node("glint", 1, L("A glint in the water", "Un brillo en el agua"), 5, [fx("rareFind", 0.04)]),
    node("patience", 2, L("Fisher's patience", "Paciencia de pescador"), 1, [fx("speedBonus", 0.10, "fishing")], True),
])
branch("fire", L("Fire", "Fuego"), L("Cooking and crafting", "Cocina y artesanía"), "skill_cooking", [
    node("warm_stove", 0, L("Warm stove", "Fogón tibio"), 5, [fx("speedBonus", 0.02, "cooking")]),
    node("steady_hands", 0, L("Steady hands", "Pulso firme"), 5, [fx("speedBonus", 0.02, "crafting")]),
    node("second_helping", 1, L("Second helping", "Repetir plato"), 5, [fx("doubleChance", 0.01, "cooking"), fx("doubleChance", 0.01, "crafting")]),
    node("makers_luck", 1, L("Maker's luck", "Suerte de artesano"), 5, [fx("craftLuck", 0.12)]),
    node("master_forge", 2, L("Master forge", "Forja maestra"), 1, [fx("craftIlvl", 5), fx("craftLuck", 0.25)], True),
])
branch("earth", L("Earth", "Tierra"), L("Woodcutting and mining", "Leñador y minería"), "skill_mining", [
    node("sharp_edge", 0, L("Sharp edge", "Filo afilado"), 5, [fx("speedBonus", 0.02, "woodcutting")]),
    node("good_swing", 0, L("Good swing", "Buen golpe"), 5, [fx("speedBonus", 0.02, "mining")]),
    node("vein_and_grain", 1, L("Vein and grain", "Veta y fibra"), 5, [fx("doubleChance", 0.01, "woodcutting"), fx("doubleChance", 0.01, "mining")]),
    node("treasure_nose", 1, L("Nose for treasure", "Olfato de tesoro"), 5, [fx("gearDrop", 0.10)]),
    node("lucky_find", 2, L("Lucky find", "Hallazgo afortunado"), 1, [fx("dropLuck", 0.40), fx("gearDrop", 0.20)], True),
])
branch("home", L("Home", "Hogar"), L("Husbandry and the valley", "Granja y el valle"), "skill_husbandry", [
    node("gentle_hand", 0, L("Gentle hand", "Mano suave"), 5, [fx("speedBonus", 0.02, "husbandry")]),
    node("open_door", 0, L("Open door", "Puerta abierta"), 5, [fx("giftChance", 0.10)]),
    node("big_pantry", 1, L("Big chest", "Arcón grande"), 2, [fx("bagSize", 5)]),
    node("market_smile", 1, L("Market smile", "Sonrisa de mercado"), 5, [fx("sellBonus", 0.02)]),
    node("long_nap", 2, L("Long nap", "Siesta larga"), 1, [fx("offlineHours", 2)], True),
])

# ---------------------------------------------------------------- requests (40)
R = []
def shrink(h):
    """Villager asks are a session or two of work, not a whole day: past 24 minutes, only 30% of the planned hours."""
    return h if h <= 0.4 else 0.4 + (h - 0.4) * 0.3
def req(vid, spec, hours, xp_skill, line, req_=None, fr=15):
    """spec: item ids (scaled to `hours` of effort) or (id, n) for fixed amounts. Each request is also a story
    chapter (stories.json). Asks are shrunk; coins shrink less, so helping pays better per minute than before."""
    n = sum(1 for r in R if r["villager"] == vid) + 1
    planned = hours
    hours = shrink(hours)
    coin_hours = hours * (planned / hours) ** 0.5 if hours else 0
    its = split(hours, spec)
    lv = max(item_level(i) for i, _ in its)
    d = {"id": f"{vid}_{n}", "villager": vid, "order": n, "items": [{"item": i, "qty": q} for i, q in its],
         "rewards": {"coins": nice(max(10, (coin_hours or sum(q * sec(i) for i, q in its) / 3600) * 3600 * vps(lv) * 1.6)),
                     "xp": [{"skill": xp_skill, "amount": nice(max(40, (hours or sum(q * sec(i) for i, q in its) / 3600) * xph(lv) * 0.35))}] if xp_skill else [], "friendship": fr},
         "line": line}
    if req_: d["requires"] = req_
    R.append(d)
# Tomás 7
req("tomas", [("turnip", 5)], 0, "farming", L("Five turnips, if you can spare them. My soup pot has been empty for weeks.", "Cinco nabos, si puedes. Mi olla lleva semanas vacía."))
req("tomas", [("turnip_soup", 3)], 0, "cooking", L("Would you cook a little soup for an old man? Three bowls would be a feast.", "¿Cocinarías algo de sopa para un viejo? Tres cuencos serían un banquete."))
req("tomas", ["potato", "carrot"], 0.3, "farming", L("The cellar shelves look lonely. Potatoes and carrots would cheer them up.", "Las estanterías del sótano se ven solas. Patatas y zanahorias las alegrarían."), {"building": "garden_plots"})
req("tomas", ["wheat"], 0.8, "farming", L("Wheat, like the old days. I want to hear it rustle again.", "Trigo, como en los viejos tiempos. Quiero oírlo susurrar otra vez."), {"level": {"skill": "farming", "level": 12}})
req("tomas", ["pine_planks"], 1.5, "crafting", L("The mill door hangs crooked. A stack of planks and it might stand straight again.", "La puerta del molino cuelga torcida. Unos tablones y quizá se enderece."), {"building": "workshop"})
req("tomas", ["flour"], 3, "cooking", L("First flour from my mill in twelve years. Would you bring me some to keep?", "La primera harina de mi molino en doce años. ¿Me traes un poco para guardar?"), {"building": "mill"})
req("tomas", ["pumpkin_pie"], 10, "cooking", L("Pumpkin pie was my wife's favourite. I'd like to share it with the whole village, for her.", "La tarta de calabaza era la favorita de mi esposa. Quiero compartirla con todo el pueblo, por ella."), {"level": {"skill": "cooking", "level": 56}}, fr=25)
# Marisol 7
req("marisol", [("minnow", 8)], 0, "fishing", L("Bait first, dreams later. Eight minnows should do it.", "Primero cebo, luego sueños. Ocho pececillos bastarán."))
req("marisol", [("grilled_minnow", 4)], 0, "cooking", L("I forgot lunch again, and grilled minnows sound perfect. You're a hero.", "Se me olvidó comer otra vez, y unos pececillos a la plancha suenan perfectos. Eres un héroe."))
req("marisol", ["trout"], 0.4, "fishing", L("The trout are back in the deep bend. Prove it to me.", "Las truchas volvieron al recodo hondo. Demuéstramelo."), {"level": {"skill": "fishing", "level": 10}})
req("marisol", ["grilled_trout"], 1.2, "cooking", L("The fishing crew from upriver is visiting. Grilled trout for everyone, please, they eat like bears.", "Viene la cuadrilla de pesca del río. Truchas a la brasa para todos, que comen como osos."), {"level": {"skill": "cooking", "level": 12}})
req("marisol", ["eel", "nettle_twine"], 2.5, "fishing", L("I'm mending my grandfather's nets. Twine, and eels to test them on.", "Estoy remendando las redes de mi abuelo. Cordel, y anguilas para probarlas."), {"level": {"skill": "fishing", "level": 26}})
req("marisol", ["smoked_eel"], 5, "cooking", L("Smoked eel for the long nights at the dock. It keeps the cold away.", "Anguila ahumada para las noches largas en el muelle. Espanta el frío."), {"building": "smokehouse"})
req("marisol", ["glass_lantern", "salmon"], 12, "fishing", L("Lanterns for the lighthouse stairs, and salmon for the keepers. It's really happening.", "Faroles para las escaleras del faro, y salmón para los guardianes. Está pasando de verdad."), {"level": {"skill": "fishing", "level": 44}}, fr=25)
# Wren 7
req("wren", ["wild_mint"], 0.05, "foraging", L("Mint for my tea collection! I have forty jars and none of them is mint.", "¡Menta para mi colección de tés! Tengo cuarenta tarros y ninguno es de menta."))
req("wren", ["blackberries"], 0.3, "foraging", L("The brambles by the creek are ripe. Bring me some before the birds win.", "Las zarzas del arroyo están maduras. Tráeme moras antes de que ganen los pájaros."), {"level": {"skill": "foraging", "level": 5}})
req("wren", ["mint_tea", "bramble_jam"], 0.8, "cooking", L("I'm hosting a tea party for the hedgehogs. They're very particular guests.", "Doy una merienda para los erizos. Son invitados muy exigentes."), {"level": {"skill": "cooking", "level": 15}})
req("wren", ["chanterelles"], 1.5, "foraging", L("Golden chanterelles! I'm drawing every one for my book.", "¡Rebozuelos dorados! Voy a dibujar cada uno para mi libro."), {"level": {"skill": "foraging", "level": 19}})
req("wren", ["elderflower", "ramsons"], 3, "foraging", L("Elderflower cordial and wild garlic pesto. Not together, probably.", "Licor de saúco y pesto de ajo de oso. No juntos, probablemente."), {"level": {"skill": "foraging", "level": 29}})
req("wren", ["lavender", "honey"], 6, "foraging", L("Lavender honey is the best medicine for grumpy smiths. Don't tell Bram.", "La miel de lavanda cura a los herreros gruñones. No se lo digas a Bram."), {"building": "apiary"})
req("wren", ["truffle", "starpetal"], 12, "foraging", L("They say starpetals only open for patient people. Will you look for me?", "Dicen que los pétalos estelares solo se abren para gente paciente. ¿Los buscas por mí?"), {"level": {"skill": "foraging", "level": 62}}, fr=25)
# Bram 6
req("bram", ["stone"], 0.3, "mining", L("I need good stone for a new forge wall. No pebbles.", "Necesito buena piedra para la pared de la fragua. Nada de guijarros."))
req("bram", ["copper_ore", "coal"], 1, "mining", L("Copper and coal. I'll show you how a real ingot sings.", "Cobre y carbón. Te enseñaré cómo canta un buen lingote."), {"level": {"skill": "mining", "level": 16}})
req("bram", [("copper_hoe", 1), ("copper_axe", 1)], 0, "crafting", L("Make your own tools now. I want to see your work, not my own.", "Hazte tus herramientas. Quiero ver tu trabajo, no el mío."), {"level": {"skill": "crafting", "level": 14}})
req("bram", ["iron_ingot"], 3, "crafting", L("Iron for the stable hinges. They'll outlast us both.", "Hierro para las bisagras del establo. Durarán más que nosotros."), {"level": {"skill": "crafting", "level": 24}})
req("bram", ["silver_ore", "quartz"], 6, "mining", L("Silver and quartz, for something nice on Odile's birthday. Not a word.", "Plata y cuarzo, para algo bonito en el cumpleaños de Odile. Ni una palabra."), {"level": {"skill": "mining", "level": 40}})
req("bram", [("silver_pick", 1), "moonstone"], 8, "crafting", L("A silver pick and moonstones. Now that's a smith's apprentice.", "Un pico de plata y piedras lunares. Eso sí es un aprendiz de herrero."), {"level": {"skill": "mining", "level": 60}}, fr=25)
# Odile 7
req("odile", ["flour"], 1, "cooking", L("Bring me flour and I'll bake you something that makes you cry. Happy tears.", "Tráeme harina y te hornearé algo que te hará llorar. De alegría."))
req("odile", ["egg"], 1, "husbandry", L("Eggs, please, lots of them! I'm making the fluffiest thing this valley has ever seen.", "¡Huevos, por favor, muchos! Voy a hacer lo más esponjoso que este valle ha visto."), {"building": "stable"})
req("odile", ["country_bread"], 2, "cooking", L("Bread for every doorstep in the village. Let's surprise them.", "Pan para cada puerta del pueblo. Vamos a darles una sorpresa."), {"building": "bakery"})
req("odile", ["omelette"], 3, "cooking", L("Breakfast for the market builders. Herb omelettes, extra herbs.", "Desayuno para los que montan el mercado. Tortillas de hierbas, con muchas hierbas."), {"level": {"skill": "cooking", "level": 22}})
req("odile", ["carrot_cake", "strawberry"], 5, "cooking", L("A wedding cake! Well, carrot cakes stacked very bravely.", "¡Una tarta de boda! Bueno, bizcochos apilados con mucho valor."), {"level": {"skill": "cooking", "level": 34}})
req("odile", ["honey_cake"], 7, "cooking", L("Make my honey cake for the festival committee. If it's better than mine, I'll pretend it isn't.", "Haz mi pastel de miel para el comité. Si sale mejor que el mío, fingiré que no."), {"friendship": {"villager": "odile", "level": 3}})
req("odile", [("festival_feast", 2)], 0, "cooking", L("Two feasts, one long table, everyone we know. I might cry first this time.", "Dos banquetes, una mesa larga, todos los que conocemos. Esta vez lloro yo primero."), {"level": {"skill": "cooking", "level": 70}}, fr=30)
# Hollis 6
req("hollis", ["wheat"], 0.8, "husbandry", L("Wheat for the hens. They complain in a very polite way.", "Trigo para las gallinas. Se quejan con mucha educación."))
req("hollis", ["wool"], 1.5, "husbandry", L("The spring fleece. Soft as a held breath.", "El vellón de primavera. Suave como un suspiro contenido."), {"level": {"skill": "husbandry", "level": 8}})
req("hollis", ["woven_cloth"], 3, "crafting", L("Blankets for the lambs before the cold nights. Bring all the cloth you can.", "Mantas para los corderos antes de las noches frías. Trae toda la tela que puedas."), {"level": {"skill": "crafting", "level": 34}})
req("hollis", ["milk", "goat_milk"], 5, "husbandry", L("I promised the village cheese. I underestimated how much the village eats.", "Prometí queso al pueblo. Subestimé cuánto come el pueblo."), {"level": {"skill": "husbandry", "level": 24}})
req("hollis", ["angora"], 7, "husbandry", L("Angora for a scarf, for Odile. The sheep said I should.", "Angora para una bufanda, para Odile. Las ovejas dijeron que debía."), {"level": {"skill": "husbandry", "level": 42}})
req("hollis", ["cheese_wheel", "duck_egg"], 12, "husbandry", L("A harvest basket for the festival. The ducks insisted on contributing.", "Una cesta para la fiesta. Los patos insistieron en participar."), {"level": {"skill": "husbandry", "level": 52}}, fr=25)
assert len(R) == 40, len(R)

collections = [
    dict(id="crops", name=L("Crops", "Cultivos"), bonus={"type": "speedBonus", "skill": "farming", "value": 0.05}),
    dict(id="fish", name=L("Fish", "Peces"), bonus={"type": "speedBonus", "skill": "fishing", "value": 0.05}),
    dict(id="forage", name=L("Forageables", "Recolecta"), bonus={"type": "speedBonus", "skill": "foraging", "value": 0.05}),
    dict(id="minerals", name=L("Timber & stone", "Madera y piedra"), bonus={"type": "speedBonus", "skill": "mining", "value": 0.05}),
    dict(id="animal", name=L("Animal goods", "Productos de granja"), bonus={"type": "speedBonus", "skill": "husbandry", "value": 0.05}),
    dict(id="dishes", name=L("Dishes", "Platos"), bonus={"type": "xpBonus", "skill": "cooking", "value": 0.05}),
    dict(id="rare", name=L("Rare finds", "Hallazgos raros"), bonus={"type": "xpBonus", "skill": "all", "value": 0.05}),
]
cosmetics = [
    {"id": "millers_cap", "name": L("Miller's cap", "Gorra de molinero"), "source": "friendship"},
    {"id": "leather_apron", "name": L("Leather apron", "Delantal de cuero"), "source": "friendship"},
    {"id": "flour_scarf", "name": L("Flour-dusted scarf", "Bufanda enharinada"), "source": "friendship"},
    {"id": "festival_bunting", "name": L("Festival bunting", "Banderines de fiesta"), "source": "building"},
    {"id": "tomas_weathervane", "name": L("Mill weathervane", "Veleta del molino"), "source": "gift"},
    {"id": "marisol_seaglass", "name": L("Sea-glass necklace", "Collar de vidrio de mar"), "source": "gift"},
    {"id": "wren_flower_crown", "name": L("Flower crown", "Corona de flores"), "source": "gift"},
    {"id": "bram_horseshoe", "name": L("Lucky horseshoe", "Herradura de la suerte"), "source": "gift"},
    {"id": "odile_picnic_basket", "name": L("Picnic basket", "Cesta de picnic"), "source": "gift"},
    {"id": "hollis_crook", "name": L("Shepherd's crook", "Cayado de pastor"), "source": "gift"},
    {"id": "pro_lantern_set", "name": L("Lantern-keeper set", "Conjunto de farolero"), "source": "pro"},
    {"id": "pack_autumn", "name": L("Autumn outfit", "Ropa de otoño"), "source": "purchase", "product": "cosmetic.autumn"},
    {"id": "pack_meadow", "name": L("Meadow decorations", "Adornos de pradera"), "source": "purchase", "product": "cosmetic.meadow"},
]
pets = [{"id": "otter", "name": L("Otter", "Nutria")}, {"id": "hedgehog", "name": L("Hedgehog", "Erizo")}, {"id": "sheepdog_pup", "name": L("Sheepdog pup", "Cachorra pastora")}]

def dump(name, obj):
    with open(os.path.join(OUT, name), "w") as f:
        json.dump(obj, f, ensure_ascii=False, indent=1)
dump("manifest.json", {"contentVersion": CONTENT_VERSION, "schemaVersion": 1, "files": ["balance", "skills", "zones", "items", "activities", "xp_table", "buildings", "villagers", "requests", "collections", "cosmetics", "board", "valley", "gifts", "gear", "talents", "garden", "kitchen", "stories", "fishing", "stations"]})
dump("balance.json", BAL)
dump("skills.json", [{"id": i, "name": n, "zone": z, "symbol": s, "art": f"skill_{i}"} for i, n, z, s in skills])
dump("zones.json", [dict(id=i, name=n, description=d, art=f"zone_{i}", ambient=f"amb_{i}", **({"unlockedBy": u} if u else {})) for i, n, d, u in zones])
dump("items.json", items)
dump("activities.json", acts)
dump("xp_table.json", xp_table)
dump("buildings.json", buildings)
dump("villagers.json", villagers)
dump("requests.json", R)
dump("collections.json", collections)
dump("cosmetics.json", {"cosmetics": cosmetics, "pets": pets})
dump("valley.json", VALLEY)
dump("gifts.json", GIFTS)
dump("gear.json", GEAR)
dump("talents.json", TALENTS)
for r in []: print(r["id"], [(i["item"], i["qty"]) for i in r["items"]], r["rewards"]["coins"], r["rewards"]["xp"][0]["amount"] if r["rewards"]["xp"] else 0)

print(f"items={len(items)} activities={len(acts)} recipes={sum(1 for a in acts if a['kind']=='craft')} buildings={len(buildings)} requests={len(R)}")
print("xp L10,20,40,60,99:", xp_table["cumulativeXP"][9], xp_table["cumulativeXP"][19], xp_table["cumulativeXP"][39], xp_table["cumulativeXP"][59], xp_table["cumulativeXP"][98])
