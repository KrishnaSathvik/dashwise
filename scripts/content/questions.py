"""The short interview. `tell` goes into the note for the mechanic, `hint` is something harmless a manual names, `urgency` raises the advice.
An effect can be limited with `signs` and `cars`. No answer ever lowers the urgency and none names a broken part."""
N, R, C, T = "nissan-altima-2019", "honda-cr-v-2024", "honda-civic-2024", "tesla-model-y-2020"
L, M, S, Y, E = "lights", "messages", "systems", "symptoms", "emergencies"
AFTER = "On after the battery was disconnected"

MOST = 6
QUESTIONS = [
 {"id": "pedal", "ask": "How does the brake pedal feel?", "for": ["brake", "brakeYellow", "abs", "parkFault", "holdFault"], "answers": [
   {"id": "normal", "text": "Normal", "effect": {"tell": "The brake pedal feels normal."}},
   {"id": "soft", "text": "Soft, or it sinks", "effect": {"urgency": "stop", "why": "A pedal with little or no resistance can mean the brakes won't work well.", "tell": "The brake pedal feels soft or sinks.",
      "sources": [(R, L, "brake", "Stays on with the parking brake off"), (N, Y, "brake-spongy", None)]}},
   {"id": "hard", "text": "Much harder than usual", "effect": {"urgency": "stop", "why": "A stiff pedal can mean the car has stopped helping you brake. Push harder and stop somewhere safe.", "tell": "The brake pedal is much harder than usual.",
      "sources": [(T, L, "brakeYellow", None), (R, L, "brake", "On together with the yellow brake light")]}},
   {"id": "shakes", "text": "It shakes when I brake hard", "effect": {"hint": "A shaking pedal in a hard stop is normal. Keep pressing and don't pump.", "tell": "The brake pedal shakes in a hard stop.",
      "sources": [(N, Y, "abs-pulse", None), (R, Y, "brake-pulse", None), (T, Y, "pedal-pulse", None)]}}]},

 {"id": "tires", "ask": "Did anything change with the tires?", "for": ["tire", "awd"], "answers": [
   {"id": "no", "text": "No"},
   {"id": "new", "text": "New tires or wheels", "effect": {"hint": "The tire warning may need a reset, or a new wheel may have no sensor.", "tell": "The tires or wheels were changed lately.",
      "sources": [(R, S, "tires", None), (N, L, "tire", "Flashes for a minute, then stays on")]}},
   {"id": "air", "text": "I added air", "effect": {"hint": "The light can stay on until you have driven a little. Some cars need a reset in the settings.", "tell": "Air was added to the tires lately.",
      "sources": [(N, L, "tire", "Comes on while driving and stays on"), (T, L, "tire", "Stays on"), (R, S, "tires", None)]}},
   {"id": "spare", "text": "The spare is on", "effect": {"hint": "The warning is often on while a spare is fitted. Don't go over 50 mph on a small spare.", "tell": "The spare tire is on.",
      "sources": [(N, L, "tire", "Flashes for a minute, then stays on"), (R, L, "tire", "Flashes for a minute, then stays on"), (R, "specs", "spare-pressure", None)]}},
   {"id": "cold", "text": "It got much colder", "effect": {"hint": "Cold weather lowers the air in tires. They still need air.", "tell": "It got much colder before the light came on.",
      "sources": [(N, S, "tires", None), (T, S, "tires", None)]}}]},

 {"id": "fuel", "ask": "Did you just fill up, or run low?", "for": ["engine"], "answers": [
   {"id": "no", "text": "No"},
   {"id": "filled", "text": "I just filled up", "effect": {"hint": "A loose fuel cap can turn this light on. Check that it is tight. The light can take a few trips to go off.", "tell": "The light came on after filling up.",
      "sources": [(N, L, "engine", "Stays on")]}},
   {"id": "empty", "text": "The tank was almost empty", "effect": {"hint": "Running out of fuel can turn this light on. Fill up and see if it goes off.", "tell": "The tank was almost empty.",
      "sources": [(N, L, "engine", "Stays on")]}}]},

 {"id": "view", "ask": "What is the weather like?", "for": ["emergencyBrake", "emergencyBrakeOff", "rearBrake", "safetyFault", "lane", "laneFault", "steeringAssist", "blindSpot", "cruise", "cruiseFollow", "cruiseFault", "camera", "signs"], "answers": [
   {"id": "clear", "text": "Clear and dry", "effect": {"tell": "The weather was clear and dry."}},
   {"id": "wet", "text": "Rain, fog or snow", "effect": {"hint": "Rain, fog, snow or dirt can block the cameras and sensors. The help comes back once they can see.", "tell": "It was raining, foggy or snowing.",
      "sources": [(R, L, "safetyFault", "On when the camera or sensors are dirty"), (N, M, "Unavailable: Side Radar Obstruction", None), (T, M, "Camera blocked or blinded: Clean camera or wait for it to regain visibility", None)]}},
   {"id": "hot", "text": "Very hot", "effect": {"hint": "The windshield camera can switch off when it gets too hot. Cool the car down.", "tell": "It was very hot.",
      "sources": [(R, L, "safetyFault", "On when it is very hot"), (N, M, "Unavailable: High Cabin Temperature", None)]}}]},

 {"id": "acts", "ask": "What is the light doing?", "for": ["*"], "answers": [
   {"id": "steady", "text": "It stays on", "effect": {"tell": "The light stays on."}},
   {"id": "flashing", "text": "It keeps flashing", "effect": {"tell": "The light keeps flashing."}},
   {"id": "flashThenSteady", "text": "It flashed, then stayed on", "effect": {"tell": "The light flashed, then stayed on."}},
   {"id": "comesAndGoes", "text": "It comes and goes", "effect": {"tell": "The light comes and goes."}}]},

 {"id": "when", "ask": "When did it come on?", "for": ["*"], "answers": [
   {"id": "start", "text": "As I started the car", "effect": {"tell": "It came on when the car was started."}},
   {"id": "driving", "text": "While I was driving", "effect": {"tell": "It came on while driving."}},
   {"id": "repair", "text": "After a repair or service", "effect": {"tell": "It came on after a repair or service."}},
   {"id": "battery", "text": "After the battery went flat", "effect": {"hint": "Honda says a short drive above 12 mph should turn this light off after battery work.", "tell": "It came on after the battery went flat or was replaced.",
      "signs": ["parkFault", "slip", "slipOff", "tire", "cruiseFault", "safetyFault"], "cars": [R, C],
      "sources": [(R, L, "parkFault", AFTER), (R, L, "slip", AFTER), (R, L, "tire", AFTER)]}},
   {"id": "bump", "text": "After a bump or a crash", "effect": {"urgency": "stop", "why": "Stop somewhere safe and look under the car for damage or leaks.", "tell": "It came on after a bump or a crash.",
      "sources": [(R, Y, "hit-underneath", None), (C, Y, "hit-underneath", None)]}}]},

 {"id": "senses", "ask": "Do you see, hear or smell anything odd?", "for": ["*"], "answers": [
   {"id": "no", "text": "No", "effect": {"tell": "No odd smell, sound or smoke."}},
   {"id": "steam", "text": "Steam or smoke", "effect": {"urgency": "stop", "why": "Steam can mean the engine is too hot. Stop, turn the engine off and stand back.", "tell": "There was steam or smoke.",
      "sources": [(N, Y, "overheating", None), (R, Y, "steam", None)]}},
   {"id": "gas", "text": "A smell of gas or exhaust", "effect": {"hint": "Open the windows and keep flames away. Nissan says to have this fixed immediately.", "tell": "There was a smell of gas or exhaust.",
      "sources": [(N, Y, "fuel-smell", None), (N, Y, "exhaust-smell", None)]}},
   {"id": "strange", "text": "Another strange smell", "effect": {"urgency": "stop", "why": "Tesla says to stop using the car if you smell something strange while a battery message shows.", "tell": "There was a strange smell.",
      "signs": ["electric", "batteryLow"], "cars": [T], "sources": [(T, Y, "battery-smell", None)]}},
   {"id": "noise", "text": "Scraping or squealing brakes", "effect": {"hint": "This sound can mean the brake pads are worn out. Have them checked soon.", "tell": "The brakes scrape or squeal.",
      "sources": [(N, Y, "brake-screech", None), (R, Y, "brake-grind", None), (T, Y, "brake-squeal", None)]}}]},

 {"id": "feel", "ask": "Does the car feel different?", "for": ["*"], "answers": [
   {"id": "no", "text": "No, it feels normal", "effect": {"tell": "The car felt normal."}},
   {"id": "steering", "text": "The steering is heavy", "effect": {"urgency": "stop", "why": "Honda says to stop somewhere safe and restart the engine when the steering help has a problem.", "tell": "The steering is heavy.",
      "cars": [R, C, "general"], "sources": [(R, L, "steering", "Stays on"), (C, L, "steering", "Stays on")]}},
   {"id": "power", "text": "It has less power or runs rough", "effect": {"urgency": "stop", "why": "Nissan says not to keep driving when the engine runs rough. It can ruin parts of the exhaust.", "tell": "The car has less power or runs rough.",
      "signs": ["engine"], "sources": [(N, Y, "misfire", None)]}},
   {"id": "shaking", "text": "It suddenly started shaking", "effect": {"urgency": "stop", "why": "A sudden shake can mean a tire is damaged. Slow down gently and stop when it is safe.", "tell": "The car suddenly started shaking.",
      "sources": [(T, Y, "sudden-shake", None)]}},
   {"id": "pulls", "text": "It pulls to one side", "effect": {"hint": "Check the air in all tires. If it keeps pulling, have the wheels checked.", "tell": "The car pulls to one side.",
      "sources": [(N, Y, "pulls", None), (T, Y, "pulls-side", None)]}}]},

 {"id": "others", "ask": "Are other lights on too?", "for": ["*"], "answers": [
   {"id": "no", "text": "No, just this one", "effect": {"tell": "No other lights were on."}},
   {"id": "yes", "text": "Yes", "effect": {"tell": "Other lights were on at the same time."}},
   {"id": "message", "text": "Yes, and a message", "effect": {"tell": "Other lights and a message were on at the same time."}}]},

 {"id": "again", "ask": "Has this happened before?", "for": ["*"], "answers": [
   {"id": "first", "text": "No, first time", "effect": {"tell": "This was the first time."}},
   {"id": "few", "text": "Once or twice", "effect": {"tell": "It happened once or twice before."}},
   {"id": "often", "text": "Yes, it keeps coming back", "effect": {"tell": "It keeps coming back."}}]},
]
