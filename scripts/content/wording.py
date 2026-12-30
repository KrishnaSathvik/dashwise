"""The last pass over the words. build.py runs it after acts.py, on everything we wrote ourselves.

The facts were first written with no car words at all, and some of that sounds odd: nobody says "swap the tires around". Here each
odd phrase gets the word people and repair shops use, with a plain explanation beside it where the word isn't well known.
Words printed on the car or in its manual are never touched, and nothing here may change what an answer tells the driver to do.
"""
import json, re, sys
from pathlib import Path

C = Path(__file__).resolve().parents[2] / "Dashwise/Resources/Content"
# Not our own sentences, or not shown.
SKIP = {"official", "text", "label", "url", "id", "sign", "signs", "words", "pages", "section", "basis", "color", "when", "urgency", "drive", "code", "source", "sources", "colorFrom", "looksFrom", "edition", "group", "system", "gaps", "id"}
SHOWN = {"text": {"rows", "also", "answers", "startup"}}   # `text` is a car's message, but our own words inside these

RULES = [
    # service and parts
    ("Swap the tires around", "Rotate the tires"), ("to swap the tires around", "to rotate the tires"),
    ("Belt on the engine", "Drive belt"), ("All-wheel drive oils", "All-wheel drive fluids"), ("Brake pads and discs", "Brake pads and rotors"),
    ("Wheel nut", "Lug nut"), ("wheel nut", "lug nut"), ("Most it can tow", "Towing limit"), ("Most the car can carry", "Weight limit"),
    ("Oil needed for a change", "Oil needed for an oil change"), ("Never fit a fuse", "Never use a fuse"), ("after fitting the spare", "after putting on the spare"),
    ("Wrong battery may be fitted", "It may be the wrong battery"), ("while a spare is fitted", "while a spare is on"),
    (r"\bBook a service\b", "Schedule service"), (r"\bBook the service\b", "Schedule the service"), (r"\bBook (service|a cleaning)\b", r"Schedule \1"), (r"\bbook service\b", "schedule service"),
    ("Book it even if the message goes$", "Schedule it even if the message goes away"), ("before booking the test", "before scheduling the test"),
    ("Top up the washer fluid", "Refill the washer fluid"),
    (r"Did the battery go flat lately\?", "Did the battery die lately?"), ("the battery went flat", "the battery died"), ("disconnected or went flat", "disconnected or died"), ("A flat battery in your phone", "A dead battery in your phone"),
    ("Gas with a number that is too low", "Gas with too low an octane number"), ("Gas with a lower number", "Gas with a lower octane number"),
    # systems, by the names people know
    ("Highway steering help", "Highway steering assist"), ("highway steering help", "highway steering assist"), ("Highway driving help", "Highway driving assist"),
    ("The highway steering assist", "Highway steering assist"),
    ("Steering help", "Power steering"), ("steering help", "power steering"),
    ("The system that makes steering easy", "The power steering, which makes the wheel easy to turn,"),
    ("Lane help", "Lane assist"), ("lane help", "lane assist"), ("Hill start help", "Hill start assist"),
    ("Wheel spin help", "Traction control"), ("the wheel spin help", "traction control"), ("Trailer sway help", "Trailer sway control"),
    ("Downhill help", "Downhill speed control"), ("Tired driver alert", "Drowsy driver alert"), ("Car ahead seen", "Car ahead detected"),
    ("^Cruise that follows traffic", "Adaptive cruise control"), ("cruise that follows traffic", "cruise control that follows traffic"),
    ("Parking crash help", "Auto-braking when parking"), ("Crash help", "Crash prevention"), ("crash help", "crash prevention"), ("A driver aid has", "A driver assist system has"),
    ("Brake help", "Brake assist"), ("Reuse inside air", "Recirculate air"), ("^Your own mode", "Custom mode"), ("Your own drive mode", "Your custom drive mode"),
    ("The system that pauses the engine at stops is not", "Auto stop-start, which turns the engine off at stops to save gas, is not"),
    ("^Engine pause at stops", "Auto stop-start"), ("^Engine pause (turned )?off", "Auto stop-start off"), (r"^Engine pause\b", "Auto stop-start"), (r"[Tt]he engine pause\b", "auto stop-start"), ("The pause comes back", "Auto stop-start comes back"),
    # parts a shop will name
    ("The part that sends engine power to the wheels", "The transmission, which sends engine power to the wheels,"),
    (r"The part that (?:charges the battery|keeps your battery charged)", "The charging system, which keeps the battery charged,"),
    ("The part that makes the brake pedal easy to press", "The brake booster, which makes the pedal easy to press,"),
    ("The part that measures engine temperature", "The sensor that measures engine temperature"),
    ("the part that cleans the exhaust", "the catalytic converter, the part that cleans the exhaust"),
    ("The system that keeps the exhaust clean", "The emissions system, which keeps the exhaust clean,"), ("^Exhaust cleaning system problem", "Emissions system problem"), ("^Exhaust cleaning$", "Emissions system"),
    ("the exhaust cleaning parts", "the parts that clean the exhaust"),
    # dials
    ("temperature dial", "temperature gauge"), ("The small dial", "The small gauge"), (r"The dial (can|may)", r"The gauge \1"), ("in thousands of turns a minute", "in thousands of rpm"),
    # the battery that drives an electric car
    ("^Big battery", "High-voltage battery"), ("big battery", "high-voltage battery"),
]
RULES = [(re.compile(a.replace("'", "\u2019")), b.replace("'", "\u2019")) for a, b in RULES]
used = set()

def say(t):
    for r, b in RULES:
        new = r.sub(b, t)
        if new != t: used.add(r.pattern); t = new
    return re.sub(r"(^|\. )auto stop", r"\1Auto stop", t)

def walk(x, key=None, up=None):
    if isinstance(x, dict): return {k: walk(v, k, key) for k, v in x.items()}
    if isinstance(x, list): return [walk(v, key, up) for v in x]
    if not isinstance(x, str) or key in SKIP and up not in SHOWN.get(key, ()): return x
    return say(x)

def apply():
    for f in sorted((C / "cars").glob("*.json")) + [C / n for n in ("general.json", "links.json", "questions.json", "signs.json")]:
        f.write_text(json.dumps(walk(json.loads(f.read_text())), ensure_ascii=False, indent=1) + "\n")
    return [r.pattern for r, _ in RULES if r.pattern not in used]
