#!/usr/bin/env python3
"""Turns the researched facts into the app's content and checks every word of it.

  python3 scripts/content/build.py [folder with the facts, default research/] [--save-facts]

--save-facts also copies the facts to research/ without `proof` (short quotes from copyrighted manuals, never committed).
Exit code 1 when something must be fixed. Lines that start with "look:" are only hints."""
import json, pathlib, re, sys, unicodedata
from fixes import CAR_WORDS, IDS, MERGE_MESSAGES, NAMES, PATCHES, RESTART, RESTART_NOTE, SIGN_IDS, WORDS, LOW_TIRE
import acts, general, links, questions

HERE = pathlib.Path(__file__).resolve().parent
ROOT = HERE.parents[1]
OUT = ROOT / "Dashwise/Resources/Content"
args = [a for a in sys.argv[1:] if not a.startswith("--")]
FACTS = pathlib.Path(args[0]) if args else ROOT / "research"

URGENCY = ["info", "care", "unsure", "soon", "stop"]
COLORS = {"red", "yellow", "green", "blue", "white"}
WHEN = {"any", "steady", "flashing", "flashThenSteady", "startup"}
GROUPS = {"stop-first", "brakes-tires", "engine", "safety", "driver-help", "lights", "electric", "modes", "other"}
SECTIONS = ["lights", "messages", "gauges", "buttons", "systems", "hood", "specs", "emergencies", "service", "symptoms"]
RULE = "US rule 49 CFR 571.101"
US_COLORS = {"brake": "red", "abs": "yellow", "slip": "yellow", "slipOff": "yellow", "tire": "yellow", "high": "blue", "turn": "green"}
AIDS = {"emergencyBrake", "emergencyBrakeOff", "rearBrake", "lane", "laneAssist", "laneFault", "blindSpot", "steeringAssist", "proPilot", "cruise",
        "cruiseFollow", "cruiseFault", "attention", "safetyFault", "signs", "camera", "parkingSensor"}
PRINTED = {"sense", "basis", "part", "certainty", "cars", "must", "color", "when", "urgency", "kind", "official", "text", "url", "section", "pages", "label", "id", "sign", "signs", "with", "codes", "colorFrom", "looksFrom", "_label"}   # not our own sentences

FORBIDDEN = [r"[—–;!]", r"\bsimply\b", r"\bensure\b", r"\bvehicles?\b", r"\bsafe to drive\b", r"\bmisfir", r"\bmodules?\b", r"\btelltale", r"\bmalfunction", r"\billuminat",
    r"\bABS\b(?! on| light)", r"\b(VSA|VDC|ESC|VSC|TPMS|EPS|EPB|AEB|LKAS|LDW|ACC|ICC|CVT|SRS|MIL|ECU|OBD|EBD|RAB|BSW|RCTA|CMBS)\b", r"\bdepress\b", r"\bignition\b", r"\baccelerat(e|ion)\b",
    r"\bhigh-voltage battery system\b", r"\bpowertrain\b", r"\bbooster\b", r"\bcalibrat", r"\bactivat", r"\bdeactivat", r"\bdisengag", r"\bengaged?\b", r"\bfaulty\b", r"\bfaults?\b",
    r"\bgearbox\b", r"\bdistance cruise\b", r"\bdoor mirror", r"\bamber\b", r"\bdefogger\b", r"\belectrics\b", r"\bauto hold\b", r"\bsonar\b", r"\bradar\b", r"\bunbalanced\b", r"\bcatalytic\b", r"\bdiagnos"]

ALLOWED = ["VDC Setting", "to ACC"]   # words the driver really sees on the screen or switch

problems, hints, applied = [], [], []
def bad(where, what): problems.append(f"{where}: {what}")
def look(where, what): hints.append(f"{where}: {what}")

def load(path): return json.loads(path.read_text())
def out(path, data): save(path, curl(soften(data)))

def soften(x):
    """Our phrase for this urgency is "Get it checked soon", so its steps shouldn't say "right away"."""
    if isinstance(x, list): return [soften(v) for v in x]
    if not isinstance(x, dict): return x
    x = {k: soften(v) for k, v in x.items()}
    if x.get("urgency") == "soon" and x.get("steps"): x["steps"] = [re.sub(r"^(Have .*checked|Have a dealer check it) right away$", r"\1 as soon as you can", s) for s in x["steps"]]
    return x

def curl(x, key=None):
    """Printed apostrophes, only at the very end, so that every check above still sees the plain ones"""
    if isinstance(x, dict): return {k: curl(v, k) for k, v in x.items()}
    if isinstance(x, list): return [curl(v, key) for v in x]
    return x.replace("'", "\u2019") if isinstance(x, str) and key not in ("words", "url") else x

def save(path, data):
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(data, ensure_ascii=False, indent=1) + "\n")

def tidy(x):
    """drops proof, empty strings and nulls. Empty lists stay, so every entry has the same shape"""
    if isinstance(x, dict):
        d = {k: tidy(v) for k, v in x.items() if k != "proof"}
        return {k: v for k, v in d.items() if v is not None and v != ""}
    return [tidy(v) for v in x] if isinstance(x, list) else x

def reword(x, rules, key=None):
    if isinstance(x, dict): return {k: v if k in PRINTED - {"label"} else reword(v, rules, k) for k, v in x.items()}
    if isinstance(x, list): return [reword(v, rules, key) for v in x]
    if isinstance(x, str):
        for a, b in rules: x = re.sub(a, b, x)
    return x

def fold(t): return "".join(c for c in unicodedata.normalize("NFD", t.lower()) if unicodedata.category(c) != "Mn").strip()

# ---------------------------------------------------------------- signs
def signs():
    out = []
    for n, line in enumerate(x for x in (HERE / "signs.txt").read_text().splitlines() if x and x[0] != "#"):
        i, name, looks, color, other, system, group, std, shapes, words = [x.strip() for x in line.split("|")]
        lst = lambda t: [x.strip() for x in t.split(",") if x.strip()]
        tint = {"yellow": ["yellow", "orange"], "white": ["white", "gray"]}.get(color, [color])
        ws = [f"{c} {s}" for s in lst(shapes) for c in tint] + lst(shapes) + lst(words)
        ws = list(dict.fromkeys(fold(w) for w in ws))[:40]
        out.append({"id": i, "name": name, "looks": looks, "color": color, "otherColors": lst(other), "system": system, "group": group, "order": n + 1, "words": ws, "_std": std == "s"})
    return out
SIGNS = signs()
SIGN = {s["id"]: s for s in SIGNS}

# ---------------------------------------------------------------- cars
def key_of(section, e): return e.get("sign") if section == "lights" else e.get("text") if section == "messages" else e.get("id")

def replace_in(value, pairs, where):
    text = json.dumps(value, ensure_ascii=False)
    for a, b in pairs:
        a, b = json.dumps(a, ensure_ascii=False)[1:-1], json.dumps(b, ensure_ascii=False)[1:-1]
        if a not in text: missed.add((where, a))
        else: hit.add((where, a))
        text = text.replace(a, b)
    return json.loads(text)

hit, missed = set(), set()
def is_pairs(v): return isinstance(v, list) and v and all(isinstance(x, tuple) for x in v)

def patch(entry, change, where):
    for k, v in change.items():
        if k == "states":
            for label, c in v.items():
                found = [s for s in entry["states"] if label in (s["label"], s.get("_label"))]
                (hit if found else missed).add((where, label))
                for s in found: patch(s, c, f"{where} / {label}")
        elif is_pairs(v): entry[k] = replace_in(entry[k], v, f"{where} {k}")
        elif v is None: entry.pop(k, None)
        else: entry[k] = v

def standard_steps(car, where, e):
    """urgency decisions that hold for every car"""
    if e.get("sign") in AIDS and e["urgency"] == "stop":
        e["urgency"] = "soon"; e["steps"] = list(RESTART); e["note"] = RESTART_NOTE; applied.append(f"{where}: driver aid, stop -> soon")
    if e.get("sign") == "tire" and e.get("when") == "steady" and "battery" not in e["label"] and e["urgency"] in ("stop", "care", "soon"):
        if e["urgency"] != "care": applied.append(f"{where}: low tire, {e['urgency']} -> care")
        e["urgency"] = "care"
        if e["steps"][:2] != LOW_TIRE: e["steps"] = LOW_TIRE + [x for x in e["steps"] if re.search(r"(?i)air|fill|tires|reset", x) and not re.search(r"(?i)slow|avoid|stop|pull", x)][:2]
    if e.get("sign") == "passengerAirbag" and "adult" in e.get("label", "") and e["urgency"] == "stop":
        e["urgency"] = "care"; applied.append(f"{where}: passenger airbag off with an adult, stop -> care")

COLOR_WORDS = {"gray": "white", "orange": "yellow"}
def build_car(raw):
    car = raw["id"]
    d = tidy(raw)
    for section in SECTIONS: d.setdefault(section, [])
    for l in d["lights"]:
        for s in l["states"]: s["_label"] = s["label"]
    rename = SIGN_IDS.get(car, {})
    for e in d["lights"] + d["messages"]:
        if e.get("sign") in rename: e["sign"] = rename[e["sign"]]
    for e in d["systems"]: e["signs"] = [rename.get(x, x) for x in e.get("signs", [])]
    for section, ids in IDS.items():
        for e in d[section]: e["id"] = ids.get(e["id"], e["id"])
    d = {k: reword(v, WORDS + CAR_WORDS.get(car, [])) if k in SECTIONS + ["versions"] else v for k, v in d.items()}
    # a waiting (gray) steering wheel is the same light in another color
    if car in SIGN_IDS:
        wait = next((l for l in d["lights"] if l["sign"] == "laneReady"), None)
        if wait:
            next(l for l in d["lights"] if l["sign"] == "steeringAssist")["states"] += wait["states"]
            d["lights"].remove(wait)
        for e in d["systems"]: e["signs"] = [x for x in dict.fromkeys(e.get("signs", [])) if x != "laneReady" and not (e["id"] == "lane" and x == "steeringAssist")]
    # names
    for l in d["lights"]:
        if l["sign"] in SIGN: l["name"] = SIGN[l["sign"]]["name"]
    for section, names in NAMES.items():
        for e in d[section]: e["name"] = names.get(e["id"], e["name"])
    # colors and pictures
    for l in d["lights"]:
        want = US_COLORS.get(l["sign"])
        if want and not l["colorSure"]: l.update(color=want, colorSure=True, colorFrom=RULE)
        if not l.get("looks") and SIGN.get(l["sign"], {}).get("_std") and (l["sign"] in STANDARD_HERE): l.update(looks=SIGN[l["sign"]]["looks"], looksFrom="standard symbol")
        for s in l["states"]:
            m = re.match(r"(?i)(?:blinking |stays on |light )?(red|yellow|orange|green|blue|white|gray)\b", s["label"])
            if m and (c := COLOR_WORDS.get(m[1].lower(), m[1].lower())) != l["color"]: s["color"] = c
    # merged messages
    for m in MERGE_MESSAGES.get(car, []):
        same = [e for e in d["messages"] if e["text"].startswith(m["text"])]
        if not same: missed.add((car, m["text"])); continue
        m = dict(m, section="; ".join(dict.fromkeys(e["section"] for e in same)).replace("; Troubleshooting Alerts,", ","), url=same[0]["url"])
        at = d["messages"].index(same[0]); d["messages"] = [e for e in d["messages"] if e not in same]; d["messages"].insert(at, m)
    for l in d["lights"]:
        for s in l["states"]:
            s["sign"] = l["sign"]; standard_steps(car, f"{car} {l['sign']} / {s['label']}", s); del s["sign"]
    for e in d["messages"]: standard_steps(car, f"{car} {e['text']}", e)
    # patches
    for group in PATCHES.get(car, []):
        tag = "honda" if group in (PATCHES.get("honda-cr-v-2024", [None])[0], ) else car
        for section, entries in group.items():
            for k, change in entries.items():
                if change is None: continue
                found = d[section] if k == "*" else [e for e in d[section] if key_of(section, e) == k]
                (hit if found else missed).add((f"{tag} {section}", k))
                for e in found:
                    if isinstance(change, list):
                        for f, v in e.items():
                            if isinstance(v, str):
                                for a, b in change: e[f] = e[f].replace(a, b)
                    else: patch(e, change, f"{tag} {section} {k}")
    for l in d["lights"]:
        for s in l["states"]: s.pop("_label")
    d["gaps"] = d.get("gaps", [])
    return tidy(d)

# standard symbols we may describe although the maker's web manual shows them only as pictures
STANDARD_HERE = {"brake", "engine", "charge", "belt", "fuel", "tempCold", "abs", "airbag", "passengerAirbag", "steering", "slip", "slipOff", "tire", "turn", "side", "high", "highAuto", "fog"}

# ---------------------------------------------------------------- checks
def sentences(e, where):
    for k, v in e.items():
        if k in PRINTED: continue
        for t in ([v] if isinstance(v, str) else [x for x in v if isinstance(x, str)] if isinstance(v, list) else []): yield k, t
        if isinstance(v, list):
            for x in v:
                if isinstance(x, dict): yield from sentences(x, where)

def words_ok(e, where):
    for k, t in sentences(e, where):
        said = t
        for a in ALLOWED: said = said.replace(a, "")
        for pattern in FORBIDDEN:
            if k in ("looks", "value") and ("ABS" in pattern or "VSA" in pattern): continue   # letters on the light, names on a bottle
            if m := re.search(pattern, said, re.I if pattern[2:3].islower() else 0): bad(where, f"'{m[0]}' in {k}: {t}")
        if len(max(re.split(r"(?<=[.?])\s", t), key=len).split()) > 24: look(where, f"long sentence in {k}: {t}")
        if t and t[0].islower(): look(where, f"{k} starts with a small letter: {t}")
    if isinstance(e.get("label"), str) and re.search(r"[—–;!]", e["label"]): bad(where, "character in label")

def advice_ok(e, where, startup=False):
    for f in ("urgency", "title", "meaning"):
        if not e.get(f): bad(where, f"no {f}")
    if e.get("urgency") not in URGENCY: bad(where, f"urgency {e.get('urgency')}")
    if e.get("urgency") in ("stop", "soon", "care") and not e.get("steps"): bad(where, "no steps")
    if len(e.get("steps", [])) > 4: bad(where, "more than 4 steps")
    for x in e.get("steps", []):
        if len(x.split()) > 9: look(where, f"step has {len(x.split())} words: {x}")
        if x.endswith("."): bad(where, f"step ends with a period: {x}")
    if len(e.get("title", "").split()) > 7: look(where, f"long title: {e['title']}")
    for f, most in (("meaning", 3), ("note", 3)):
        if len(re.findall(r"[.?](?:\s|$)", e.get(f, ""))) > most: look(where, f"{f} has more than {most} sentences")

def source_ok(e, where):
    if not (e.get("pages") or e.get("section") or e.get("url")): bad(where, "no page, section or url")

def check_car(d):
    car = d["id"]
    for f in ("make", "model", "years", "fuel", "versions", "manual"):
        if not d.get(f): bad(car, f"no {f}")
    known = {x for y in d["systems"] for x in y.get("signs", [])}
    for section in SECTIONS:
        for e in d.get(section, []):
            where = f"{car} {section} {key_of(section, e)}"
            if section == "lights":
                if e["sign"] not in SIGN: bad(where, "sign not in signs.txt")
                if e["color"] not in COLORS: bad(where, f"color {e['color']}")
                for s in e["states"]:
                    w = f"{where} / {s['label']}"
                    if s["when"] not in WHEN: bad(w, f"when {s['when']}")
                    for x in s.get("with", []):
                        if x not in SIGN: bad(w, f"unknown sign {x}")
                    advice_ok(s, w); source_ok(s, w)
                words_ok(e, where)
                continue
            source_ok(e, where)
            if section == "messages":
                if not e.get("sign"): bad(where, "no sign")
                elif e["sign"] not in SIGN: bad(where, f"unknown sign {e['sign']}")
            if section in ("messages", "symptoms"): advice_ok(e, where)
            if section == "systems":
                for x in e.get("signs", []):
                    if x not in SIGN: bad(where, f"unknown sign {x}")
                if not e.get("what") : bad(where, "no what")
            if section == "emergencies" and len(e["steps"]) > 10: bad(where, "more than 10 steps")
            words_ok(e, where)
    texts = [e["text"] for e in d["messages"]]
    for t in set(texts):
        if texts.count(t) > 1: bad(car, f"message twice: {t}")

# ---------------------------------------------------------------- the rest
def find_source(cars, ref):
    car, section, k, label = ref
    if car not in cars: bad(f"source {ref}", "car not in the facts"); return None
    raw = [e for e in cars[car][section] if (e.get("sign") if section == "lights" else e.get("text") if section == "messages" else e["id"]) == k]
    if not raw: bad(f"source {ref}", "nothing there"); return None
    e = raw[0]
    if section == "lights":
        s = [x for x in e["states"] if label is None or x["label"] == label]
        if not s: bad(f"source {ref}", "no such state"); return None
        e = s[0]
    out = {"car": car}
    out.update({f: e[f] for f in ("pages", "section", "url") if e.get(f)})
    if car.startswith("nissan") and "url" not in out: out["url"] = cars[car]["manual"]["url"]
    return out

def build_general(cars):
    def based(e, where, least=2):
        b = e["basis"]
        for x in b:
            if x not in cars and x not in general.SOURCES: bad(where, f"unknown basis {x}")
        if 0 < len(b) < least: bad(where, "fewer than two sources")
    lights = []
    for sign, (basis, states) in general.LIGHTS.items():
        s = SIGN[sign]; where = f"general {sign}"
        e = {"sign": sign, "name": s["name"], "looks": s["looks"], "color": s["color"], "colorSure": sign in US_COLORS or sum(any(l["sign"] == sign and l["colorSure"] and l["color"] == s["color"] for l in c["lights"]) for c in cars.values()) > 1,
             "states": states or [dict(general.UNSURE)], "basis": basis}
        if sign in US_COLORS: e["colorFrom"] = RULE
        based(e, where)
        for b in basis:   # the manual must really speak of this sign or a close one
            if b in cars and not any(sign == x for x in signs_in(cars[b])): look(where, f"{b} has no light or message of its own for this sign")
        for st in e["states"]: advice_ok(st, where)
        words_ok(e, where)
        lights.append(e if basis else {k: v for k, v in e.items() if k != "basis"})
    for group in (general.EMERGENCIES, general.SYSTEMS, general.GAUGES):
        for e in group: based(e, f"general {e['id']}"); words_ok(e, f"general {e['id']}")
    for e in general.STARTUP: based(e, f"general startup {e['sign']}")
    lights.sort(key=lambda e: SIGN[e["sign"]]["order"])
    manuals = {i: {"title": c["manual"]["title"], "url": c["manual"]["url"], "read": c["manual"]["read"]} for i, c in cars.items()}
    return {"id": "general", "name": "Any car", "note": general.NOTE, "sources": manuals | general.SOURCES, "lights": lights, "startup": general.STARTUP, "gauges": general.GAUGES, "systems": general.SYSTEMS, "emergencies": general.EMERGENCIES}

def signs_in(raw):
    return {l["sign"] for l in raw["lights"]} | {m.get("sign") for m in raw["messages"]} | {x for y in raw["systems"] for x in y.get("signs", [])}

def build_links(cars):
    out = []
    for r in links.LINKS:
        r = dict(r); where = f"link {r['id']}"
        r["sources"] = [x for x in (find_source(cars, s) for s in r["sources"]) if x]
        for x in r["signs"] + r.get("must", []) + [a["sign"] for a in r.get("also", [])]:
            if x not in SIGN: bad(where, f"unknown sign {x}")
        if set(r.get("must", [])) - set(r["signs"]): bad(where, "must is not among signs")
        if len(r["title"].split()) > 6: bad(where, "title over 6 words")
        if r["certainty"] == "likely" and not re.search(r"(?i)likely|best guess", r["why"]): bad(where, "a guess has to say so")
        for c in r["cars"]:
            if c not in cars and c not in ("*", "general"): bad(where, f"unknown car {c}")
            elif c in cars and len(set(r["signs"]) & (signs_in(cars[c]))) < r["needs"]: bad(where, f"{c} doesn't have enough of these lights")
        if not r["sources"]: bad(where, "no source")
        advice_ok(dict(r, meaning=r["why"]), where)
        words_ok({k: v for k, v in r.items() if k != "sources"}, where)
        out.append(r)
    return out

def build_questions(cars):
    out = []
    for q in questions.QUESTIONS:
        q = json.loads(json.dumps(q)); where = f"question {q['id']}"
        for x in q["for"]:
            if x != "*" and x not in SIGN: bad(where, f"unknown sign {x}")
        for a in q["answers"]:
            e = a.get("effect")
            if not e: continue
            if "sources" in e: e["sources"] = [x for x in (find_source(cars, s) for s in e["sources"]) if x]
            if ("urgency" in e or "hint" in e) and not e.get("sources"): bad(where, f"{a['id']} needs a source")
            if "urgency" in e and (e["urgency"] != "stop" or not e.get("why")): bad(where, f"{a['id']} urgency")
            words_ok({k: v for k, v in e.items() if k in ("why", "hint", "tell")}, f"{where} {a['id']}")
        out.append(q)
    return {"most": questions.MOST, "questions": out}

STOP = set("a an the with in on of into each other to and it light lights symbol my is under above from at like looks".split())
def search(text, color_weight=1):
    """the simplest possible search, only to prove the words are good enough. The app has its own."""
    toks = [t for t in re.split(r"[^a-z0-9]+", fold(text)) if t and t not in STOP]
    def stem(t): return re.sub(r"(ing|ed|s)$", "", t) if len(t) > 4 else t
    q = {stem(t) for t in toks}; score = {}
    for s in SIGNS:
        best = 0
        for w in s["words"]:
            ws = {stem(t) for t in re.split(r"[^a-z0-9]+", w) if t and t not in STOP}
            if ws and ws <= q: best = max(best, len(ws) + sum(.1 for t in ws if t not in COLORS))
        score[s["id"]] = best + .05 * len({stem(t) for w in s["words"] for t in w.split()} & q)
    return sorted(score, key=lambda i: (-score[i], SIGN[i]["order"]))[:3]

EXAMPLES = {"yellow car with squiggly lines": "slip", "orange horseshoe with an exclamation mark": "tire", "red oil container": "oil", "two cars crashing into each other": "emergencyBrake",
    "steering wheel with an exclamation mark": "steering", "red thermometer floating above water": "temp", "green foot pressing a pedal": "brakePedal", "blue headlight symbol": "high",
    "orange engine-shaped light": "engine", "genie lamp": "oil", "exclamation point in a u": "tire", "person with a ball": "airbag", "turtle": "limited", "blue thermometer": "tempCold", "coffee cup": "attention",
    "car with squiggly lines and off": "slipOff", "letter p in a circle red": "park", "triangle with exclamation mark": "master", "llanta baja": "tire", "aceite": "oil", "green leaf": "eco", "red battery": "charge"}

def main():
    raws = {d["id"]: d for d in (load(p) for p in sorted(FACTS.glob("*.json")))}
    if not raws: sys.exit(f"no facts in {FACTS}")
    if "--save-facts" in sys.argv:
        def strip(x): return {k: strip(v) for k, v in x.items() if k != "proof"} if isinstance(x, dict) else [strip(v) for v in x] if isinstance(x, list) else x
        for i, d in raws.items(): save(ROOT / "research" / f"{i}.json", strip(d))
    print(f"{'car':22}" + "".join(f"{s[:9]:>10}" for s in SECTIONS))
    for i, raw in raws.items():
        d = build_car(raw); check_car(d); out(OUT / "cars" / f"{i}.json", d)
        print(f"{i:22}" + "".join(f"{len(d[s]):>10}" for s in SECTIONS))
        if i not in PATCHES: look(i, "no patches in fixes.py yet, read every entry")
    for where, what in sorted(missed - hit): bad(f"fixes.py {where}", f"nothing matches '{what}'")
    for s in SIGNS:
        if s["color"] not in COLORS or set(s["otherColors"]) - COLORS: bad(f"sign {s['id']}", "color")
        if s["group"] not in GROUPS: bad(f"sign {s['id']}", f"group {s['group']}")
        if not 15 <= len(s["words"]) <= 40: bad(f"sign {s['id']}", f"{len(s['words'])} words")
        words_ok({k: s[k] for k in ("name", "looks")}, f"sign {s['id']}")
    out(OUT / "signs.json", [{k: v for k, v in s.items() if k[0] != "_"} for s in SIGNS])
    g, l, q = build_general(raws), build_links(raws), build_questions(raws)
    out(OUT / "general.json", g); out(OUT / "links.json", l); out(OUT / "questions.json", q)
    for m in acts.apply(): bad("acts.py", f"no title for {m}")
    for text, want in EXAMPLES.items():
        got = search(text)
        if got[0] != want: bad(f"search '{text}'", f"wanted {want}, got {got}")
    print(f"\n{len(SIGNS)} signs, {len(g['lights'])} general lights, {len(l)} links, {len(q['questions'])} questions")
    for a in applied: print("rule:", a)
    for h in hints: print("look:", h)
    for p in problems: print("PROBLEM:", p)
    print(f"{len(problems)} problems, {len(hints)} hints")
    sys.exit(bool(problems))

if __name__ == "__main__": main()
