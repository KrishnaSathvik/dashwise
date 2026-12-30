"""How lights relate, for the screen that shows several lights at once.
A source is (car, section, sign or id or text, label or None): build.py looks up its page, section and address in the facts.
The first rule that fits wins. `needs` is how many of `signs` must be lit, and every sign in `must` has to be one of them.
The screen always uses the most urgent of: the rule, its `also` lines and each light by itself."""
N, R, C, T, V = "nissan-altima-2019", "honda-cr-v-2024", "honda-civic-2024", "tesla-model-y-2020", "toyota-rav4-2024"
L, M, S = "lights", "messages", "systems"
AFTER = "On after the battery was disconnected"
LOAD = "On for a while with a heavy load"

LINKS = [
 {"id": "brake-abs", "signs": ["brake", "abs"], "needs": 2, "title": "Two lights, one brake problem",
  "why": "The red light means the brakes need attention now. Honda says that with both lights on, braking may be shared badly between the front and back wheels.",
  "works": "You can still brake, but maybe not as well as usual.", "lost": "The anti-lock help, and maybe more of the brakes.",
  "urgency": "stop", "steps": ["Avoid hard braking", "Stop somewhere safe", "Look at the brake fluid level", "Call for help"],
  "part": "brakes", "partName": "Brakes", "certainty": "manual", "cars": ["*"],
  "sources": [(R, L, "brake", "On together with the anti-lock brake light"), (C, L, "brake", "On together with the anti-lock brake light"), (N, L, "brake", "On with the parking brake released")]},

 {"id": "brake-both-colors", "signs": ["brake", "parkFault"], "needs": 2, "title": "Red and yellow brake lights together",
  "why": "Together these two mean there is a problem with the brake system. The pedal can get harder to press.",
  "works": "You can still brake, but you may need to push harder.", "lost": "Some of the help the car gives your brakes, and maybe the parking brake.",
  "urgency": "stop", "steps": ["Stop somewhere safe right away", "Release the parking brake", "Shift to Park", "Call a dealer"],
  "part": "brakes", "partName": "Brakes", "certainty": "manual", "cars": [R, C],
  "sources": [(R, L, "brake", "On together with the yellow brake light"), (C, L, "brake", "On together with the yellow brake light"), (R, L, "brake", "Flashing with the yellow brake light")]},

 {"id": "engine-stopped", "signs": ["oil", "charge", "steering", "engine"], "needs": 3, "title": "The engine may have stopped",
  "why": "These lights are normally on whenever the car is on but the engine is not running. Our best guess is that the engine has stopped.",
  "works": "You can still steer and brake, but both take much more effort.", "lost": "The engine's help with steering and braking.",
  "urgency": "stop", "steps": ["Hold the wheel firmly", "Press the brake hard and steadily", "Stop somewhere safe", "Call for help if it won't restart"],
  "part": "engine", "partName": "Engine", "certainty": "likely", "cars": [N, "general"],
  "also": [{"sign": "oil", "text": "Engine still running? Turn it off now. Low oil pressure can ruin it."}],
  "sources": [(N, L, "oil", None), (N, L, "steering", None), (N, L, "engine", None), (N, S, "steering", None), (N, S, "brakes", None)]},

 # Nissan says to have both checked. Toyota and Honda say right away.
 {"id": "abs-slip", "signs": ["abs", "slip", "slipOff"], "needs": 2, "must": ["abs"], "title": "These lights likely share one cause",
  "why": "Anti-lock brakes and skid control both work through the brakes at each wheel. Our best guess is one shared problem, such as a part that measures how fast a wheel turns.",
  "works": "Your normal brakes and steering still work.", "lost": "Help against locked wheels in a hard stop, and help if the car slides.",
  "urgency": "soon", "steps": ["Leave more room and brake gently", "Slow down on wet or icy roads", "Have it checked as soon as you can"],
  "part": "wheel-sensor", "partName": "Wheel sensors", "certainty": "likely", "cars": [N],
  "also": [{"sign": "brake", "text": "Red brake light on too? Stop the car."}],
  "sources": [(N, L, "abs", None), (N, S, "antilock", None), (N, S, "skid", None)]},
 {"id": "abs-slip", "signs": ["abs", "slip", "slipOff"], "needs": 2, "must": ["abs"], "title": "These lights likely share one cause",
  "why": "Anti-lock brakes and skid control both work through the brakes at each wheel. Our best guess is one shared problem, such as a part that measures how fast a wheel turns.",
  "works": "Your normal brakes and steering still work.", "lost": "Help against locked wheels in a hard stop, and help if the car slides.",
  "urgency": "soon", "steps": ["Leave more room and brake gently", "Slow down on wet or icy roads", "Have it checked right away"],
  "part": "wheel-sensor", "partName": "Wheel sensors", "certainty": "likely", "cars": ["*"],
  "also": [{"sign": "brake", "text": "Red brake light on too? Stop the car."}],
  "sources": [(N, L, "abs", None), (N, S, "antilock", None), (N, S, "skid", None), (R, S, "antilock", None), (R, S, "skid", None)]},

 {"id": "skid-pair", "signs": ["slip", "slipOff"], "needs": 2, "title": "Skid control needs checking",
  "why": "Nissan says that when both of these stay on while you drive, skid control needs to be checked.",
  "works": "Your normal brakes and steering still work.", "lost": "Help if the car starts to slide.",
  "urgency": "soon", "steps": ["Drive gently", "Have it checked"], "part": "none", "partName": "Skid control", "certainty": "manual", "cars": [N],
  "sources": [(N, L, "slip", "Stays on with the skid control off light"), (N, L, "slipOff", "Stays on, or on with the skid light")]},

 {"id": "after-battery", "signs": ["parkFault", "slip", "slipOff", "tire", "cruiseFault", "safetyFault"], "needs": 3, "title": "Did the battery go flat lately?",
  "why": "Honda says these lights can come on together after the battery was disconnected or went flat. A short drive above 12 mph should turn them off.",
  "works": "Your normal brakes and steering still work.", "lost": "Some of the help systems, until they have reset.",
  "urgency": "soon", "steps": ["Drive a short distance above 12 mph", "Check that the lights go off", "If any stay on, see a dealer"],
  "part": "battery", "partName": "Battery", "certainty": "manual", "cars": [R, C],
  "also": [{"sign": "brake", "text": "Red brake light on too? Stop the car."}, {"sign": "charge", "text": "Battery light on too? Stop somewhere safe and call for help."}],
  "sources": [(R, L, "parkFault", AFTER), (R, L, "slip", AFTER), (R, L, "tire", AFTER), (R, L, "cruiseFault", AFTER), (R, L, "safetyFault", AFTER), (C, L, "slipOff", AFTER)]},

 {"id": "too-heavy", "signs": ["parkFault", "cruiseFault", "laneFault", "safetyFault"], "needs": 3, "must": ["parkFault"], "title": "Is the car very full?",
  "why": "Honda says these lights can come on together for a while when the car is over its weight limit.",
  "works": "Your normal brakes and steering still work.", "lost": "Some help systems, while the car is too heavy.",
  "urgency": "soon", "steps": ["Lighten the load", "If they stay on, see a dealer"], "part": "none", "partName": "Heavy load", "certainty": "manual", "cars": [R],
  "also": [{"sign": "brake", "text": "Red brake light on too? Stop the car."}],
  "sources": [(R, L, "parkFault", LOAD), (R, L, "cruiseFault", LOAD), (R, L, "laneFault", LOAD), (R, L, "safetyFault", LOAD)]},

 {"id": "skid-off-braking", "signs": ["slipOff", "emergencyBrakeOff"], "needs": 2, "title": "Skid control off limits emergency braking",
  "why": "Toyota says the emergency braking light also shows when skid control is switched off. The car then only warns you and no longer brakes for you.",
  "works": "Your normal brakes and steering still work.", "lost": "Skid control and emergency braking.",
  "urgency": "care", "steps": ["Turn skid control back on", "Leave more room in front"],
  "part": "none", "partName": "Skid control", "certainty": "manual", "cars": [V],
  "sources": [(V, L, "emergencyBrakeOff", None), (V, S, "skid", None)]},

 {"id": "windshield-camera", "signs": ["laneFault", "cruiseFault", "safetyFault", "emergencyBrakeOff"], "needs": 2, "title": "The windshield camera may be blocked",
  "why": "One camera at the top of the windshield does several of these jobs. Dirt, snow, fog or heat can switch them off together, so our best guess is the camera.",
  "works": "Your normal brakes and steering still work.", "lost": "The help that relies on the camera.",
  "urgency": "soon", "steps": ["Stop somewhere safe", "Clean the top of the windshield", "Let a hot car cool down", "If they stay on, have it checked"],
  "part": "windshield-camera", "partName": "Windshield camera", "certainty": "likely", "cars": ["*"],
  "sources": [(R, L, "safetyFault", "On when the camera or sensors are dirty"), (R, L, "safetyFault", "On when it is very hot"), (N, M, "Unavailable: High Camera Temperature", None), (N, M, "Unavailable: High Cabin Temperature", None), (N, S, "lane", None), (T, M, "Cruise control unavailable: Reduced front camera visibility", None), (V, M, "A message about the front camera", None)]},

 {"id": "front-sensor", "signs": ["emergencyBrake", "cruiseFollow"], "needs": 2, "title": "The front sensor may be blocked",
  "why": "Emergency braking and the cruise control that follows traffic use the same sensor at the front. If something covers it, both can switch off.",
  "works": "Your normal brakes still work.", "lost": "Emergency braking and cruise control that follows traffic.",
  "urgency": "soon", "steps": ["Stop somewhere safe", "Clean the front bumper", "Turn the car off, then on again", "If they stay on, have it checked"],
  "part": "front-sensor", "partName": "Front sensor", "certainty": "manual", "cars": [N],
  "sources": [(N, M, "Not Available Front Radar Blocked", None), (N, S, "cruise-follow", None), (N, S, "emergency-braking", None)]},

 {"id": "skid-off-cruise", "signs": ["slipOff", "cruiseFollow", "lane"], "needs": 2, "must": ["slipOff"], "title": "Skid control off, other help off",
  "why": "Nissan says cruise control and lane help stop working when a wheel slips or skid control is switched off.",
  "works": "Your normal brakes and steering still work.", "lost": "Skid control, cruise control and lane help.",
  "urgency": "care", "steps": ["Turn skid control back on", "Drive without cruise control for now"],
  "part": "none", "partName": "Skid control", "certainty": "manual", "cars": [N],
  "sources": [(N, M, "Currently Not Available", None), (N, L, "slipOff", "On after you turned it off")]},

 {"id": "tire-awd", "signs": ["tire", "awd"], "needs": 2, "title": "Low air can upset all-wheel drive",
  "why": "Nissan says tires that are low on air, very worn or of different sizes can upset the all-wheel drive.",
  "works": "Your normal brakes and steering still work.", "lost": "Maybe the all-wheel drive.",
  "urgency": "stop", "steps": ["Pull over somewhere safe", "Look at all four tires", "Add air to the door label number", "If it stays on, have it checked"],
  "part": "tires", "partName": "Tires", "certainty": "manual", "cars": [N],
  "sources": [(N, M, "AWD Tire Size Incorrect: See Owner's Manual", None), (N, S, "awd", None)]},

 {"id": "low-power", "signs": ["charge", "abs", "slip", "steering", "steeringYellow", "airbag", "parkFault", "cruiseFault", "safetyFault"], "needs": 2, "must": ["charge"], "title": "Follow the battery light first",
  "why": "When the battery is not charging, the car can run out of power. Toyota says a weak battery can also turn the steering light on, so our best guess is that low power is behind the others too.",
  "works": "Nothing you should count on for long.", "lost": "More and more systems as the power runs down.",
  "urgency": "stop", "steps": ["Pull over somewhere safe", "Call a dealer or repair shop"],
  "part": "battery", "partName": "Battery", "certainty": "likely", "cars": ["*"],
  "also": [{"sign": "brake", "text": "Red brake light on too? Do not drive on."}],
  "sources": [(N, L, "charge", None), (R, L, "charge", None), (V, L, "steering", None)]},

 {"id": "brake-hold", "signs": ["holdFault", "parkFault"], "needs": 2, "title": "Brake hold and parking brake problem",
  "why": "Honda uses one yellow light for both the parking brake and brake hold. Our best guess is that these two share a problem.",
  "works": "Your brake pedal still works.", "lost": "Brake hold, and maybe the parking brake.",
  "urgency": "soon", "steps": ["Keep your foot on the brake when stopped", "Shift to Park when you stop", "Have it checked right away"],
  "part": "brakes", "partName": "Parking brake", "certainty": "likely", "cars": ["*"],
  "also": [{"sign": "brake", "text": "Red brake light on too? Stop the car."}],
  "sources": [(R, L, "parkFault", "Stays on all the time"), (N, M, "Chassis Control System Error: See Owner's Manual", None)]},
]
