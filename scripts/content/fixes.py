"""Our wording on top of the raw facts. build.py applies this in order: IDS, WORDS, NAMES, RULES (in build.py), PATCH.
Entries are found by what the raw file says, so a patch that no longer matches is reported by build.py."""

# ---- the same thing has the same id on every car -------------------------------------------------
IDS = {
    "buttons": {
        "rearDefrost": "defrost-rear", "frontDefrost": "defrost-front", "lightSwitch": "light-switch", "highBeam": "high-beam",
        "autoHighBeam": "auto-high-beam", "fogLight": "fog-light", "turnSignal": "turn-signal", "tripReset": "trip-reset",
        "trip": "trip-reset", "screenArrows": "screen-buttons", "seatHeat": "seat-heat", "wheelHeat": "wheel-heat",
        "heated-wheel": "wheel-heat", "steeringAssist": "steering-assist", "parkingBrake": "parking-brake", "autoHold": "auto-hold",
        "proPilot": "highway-help", "cruiseGap": "cruise-gap", "gap": "cruise-gap", "childLock": "child-lock",
        "mirrorFold": "mirror-fold", "doorLock": "door-lock", "laneSwitch": "lane-help", "skidOff": "skid-off",
        "start": "start", "engine-off": "engine-stop", "autoStopOff": "auto-stop-off", "autoClimate": "auto-climate", "hillDescent": "hill-descent", "snowMode": "snow-mode",
    },
    "emergencies": {"stuck-in-park": "gear-stuck", "engine-off-moving": "engine-stop"},
    "specs": {"washer-fluid": "washer"},
    "systems": {},
}

# The Tesla steering wheel picture is steering, not lane lines, and its Sentry icon is not a theft light.
SIGN_IDS = {"tesla-model-y-2020": {"lane": "steeringAssist", "security": "sentry"}, "toyota-rav4-2024": {"key": "keyMissing"}}

# ---- words that change everywhere (not in `official` or in the car's own printed message) ----------
WORDS = [
    (r"\bdoor mirrors\b", "side mirrors"), (r"\bdoor mirror\b", "side mirror"), (r"\bDoor mirrors\b", "Side mirrors"),
    (r"\bBlind spot help\b", "Blind spot warning"), (r"\bblind spot help\b", "blind spot warning"), (r"\bfollowing cruise\b", "cruise that follows traffic"),
    (r"\bFollowing cruise\b", "Cruise"), (r"\bEngine stop and start\b", "Engine pause"),
    (r"\bgearbox\b", "transmission"), (r"\bGearbox\b", "Transmission"),
    (r"\bruns its electrics\b", "runs its electrical parts"), (r"\bthe car's electrics\b", "the car's electrical parts"),
    (r"\bPSI\b", "psi"), (r"\bAmber\b", "Yellow"), (r"\bamber\b", "yellow"),
    (r"\bparking brake or the automatic brake hold\b", "parking brake or the brake hold"),
    (r"\bThe automatic brake hold\b", "Brake hold"), (r"\bauto hold\b", "brake hold"),
    (r"\bthe high-voltage battery system\b", "the big battery system"),
]
CAR_WORDS = {"tesla-model-y-2020": [(r"\bsteering help\b", "highway steering help"), (r"\bSteering help\b", "Highway steering help"),
                                    (r"\b[Hh]ighway [Hh]ighway\b", "highway")]}

# ---- one name for one thing (lights take theirs from signs.txt) ------------------------------------
NAMES = {
    "systems": {
        "antilock": "Anti-lock brakes", "skid": "Skid control", "brakes": "Brakes", "parking-brake": "Parking brake",
        "tires": "Tire pressure warning", "oil": "Engine oil", "cooling": "Engine cooling", "battery": "Battery", "airbags": "Airbags",
        "belts": "Seat belts", "engine-clean": "Exhaust cleaning", "fuel": "Fuel", "steering": "Steering help", "gearbox": "Transmission",
        "awd": "All-wheel drive", "lights": "Lights", "cruise": "Cruise control", "cruise-follow": "Cruise that follows traffic",
        "emergency-braking": "Emergency braking", "rear-braking": "Rear emergency braking", "lane": "Lane help", "lane-warning": "Lane warning",
        "blind-spot": "Blind spot warning", "cross-traffic": "Cars crossing behind you", "security": "Theft protection", "wipers": "Wipers and washer",
        "auto-stop": "Engine pause at stops", "brake-hold": "Brake hold", "charging": "Charging", "driver-alert": "Tired driver alert", "parking-sensors": "Parking sensors",
    },
    "buttons": {
        "defrost-rear": "Rear window defroster", "defrost-front": "Windshield defroster", "high-beam": "High beams",
        "auto-high-beam": "Auto high beams", "auto-hold": "Brake hold", "skid-off": "Skid control off", "recirculate": "Reuse inside air",
        "cruise-gap": "Following gap", "auto-stop-off": "Engine pause off", "eco": "Eco mode", "sport": "Sport mode", "hill-descent": "Downhill speed control", "snow-mode": "Snow mode", "lane-help": "Lane help", "steering-assist": "Highway steering help", "lane": "Highway steering help",
        "child-lock": "Child lock", "window-lock": "Window lock", "wheel-heat": "Heated steering wheel", "hazard": "Hazard lights",
        "parking-brake": "Parking brake", "mirror-fold": "Folding mirrors", "brightness": "Brightness", "trip-reset": "Trip reset",
        "engine-stop": "Emergency engine stop", "mirrors": "Side mirrors", "wipers": "Wipers and washer",
    },
    "hood": {"oil-stick": "Engine oil dipstick", "oil-cap": "Engine oil cap", "brake-fluid": "Brake fluid tank", "washer": "Washer fluid tank",
             "fuses": "Fuse box", "air-filter": "Engine air filter"},
    "specs": {"tire-pressure": "Tire pressure", "spare-pressure": "Spare tire pressure", "fuel-type": "Fuel", "tank": "Fuel tank", "oil-type": "Engine oil",
              "tire-size": "Tire size", "key-battery": "Key battery", "tow": "Pulling a trailer", "washer": "Washer fluid tank"},
    "emergencies": {"flat": "Flat tire", "dead-battery": "Dead battery", "overheat": "Engine too hot", "tow": "Getting towed",
                    "stuck": "Stuck in snow, mud or sand", "locked-out": "Key won't unlock the car", "key-dead": "Key battery is dead",
                    "brake-trouble": "Brake trouble", "wont-start": "Car won't start", "gear-stuck": "Stuck in Park",
                    "engine-stop": "Turn the engine off while moving", "crash": "After a crash"},
    "gauges": {"rpm": "Engine speed", "speed": "Speed", "fuel": "Fuel level", "temp": "Engine temperature", "screen": "Screen"},
}

RESTART = ["Pull over when it's safe", "Turn the car off, then on again", "If it stays on, have it checked"]
RESTART_NOTE = "You only stop so you can restart the car."
LOW_TIRE = ["Slow down and avoid sudden moves", "Pull over somewhere safe"]
AFTER_BATTERY = {"title": "Resetting after battery work"}
TOO_HEAVY = "{} can pause when the car is over its weight limit."

ALTIMA = {
    "lights": {
        "parkFault": {"states": {"Comes on": {"title": "Electric parking brake problem"}}},
        "park": {"states": {"On or flashing with the yellow brake light": {"title": "Electric parking brake problem"}}},
        "tire": {"states": {"Comes on while driving and stays on": {
            "steps": LOW_TIRE + ["Look at all four tires", "Add air to the door label number"],
            "note": "The light goes off only after you add air and drive above 16 mph. If it comes back, a tire may be flat."}}},
        "passengerAirbag": {"states": {"On with an adult in the seat": {"urgency": "care"}}},
        "engine": {"states": {"Flashes": {"title": "The engine isn't burning fuel properly",
            "meaning": "Driving like this can overheat and ruin the parts that clean the exhaust.",
            "note": "Another page in Nissan's manual allows a gentle drive under 45 mph to have it checked. We show the stricter advice."}}},
        "emergencyBrake": {"states": {"On without you turning it off": {"steps": RESTART, "note": RESTART_NOTE}}},
        "rearBrake": {"states": {"On without you turning it off": {"steps": RESTART, "note": RESTART_NOTE}}},
        "steeringAssist": {"states": {
            "Gray": {"title": "Highway steering help is waiting"}, "Green": {"title": "Highway steering help is on"},
            "Yellow or orange": {"title": "Highway steering help has a problem", "steps": RESTART,
                "meaning": "The highway steering help turned itself off. You can still steer the car."}}},
        "lane": {"states": {"Stays on orange": {"meaning": "The car can't help you stay in your lane right now.", "steps": RESTART, "note": RESTART_NOTE}}},
        "blindSpot": {"states": {"Orange picture with a problem message": {"steps": RESTART, "note": RESTART_NOTE, "title": "Blind spot warning has a problem",
            "meaning": "Blind spot warnings and the alert for cars crossing behind you are off."}}},
        "cruiseFollow": {"states": {"Yellow or orange": {"steps": RESTART, "meaning": "Cruise control that follows traffic is not working."}}},
    },
    "messages": {
        "Tire Pressure Low - Add Air": {"urgency": "care", "steps": LOW_TIRE + ["Look at all four tires", "Add air to the door label number"]},
        "Malfunction": {"urgency": "soon", "steps": RESTART, "note": RESTART_NOTE},
        "Malfunction: See Owner's Manual": {"urgency": "soon", "steps": RESTART, "note": RESTART_NOTE},
        "Not Available System Malfunction": {"urgency": "soon", "steps": RESTART, "note": RESTART_NOTE},
        "System Fault": {"urgency": "soon", "steps": RESTART, "note": RESTART_NOTE},
        "Driver Attention Alert Malfunction": {"urgency": "soon", "steps": RESTART, "note": RESTART_NOTE},
        "Not Available Front Radar Blocked": {"urgency": "care",
            "steps": ["Pull over when it's safe", "Clean the front bumper", "Turn the car off, then on again", "If it stays, have it checked"],
            "note": "It can also show on long bridges, in deserts or in snowy fields. Then it is normal and you can turn the help back on later."},
        "Currently Not Available": {"steps": ["Drive without them for now", "Check skid control is on"]},
    },
    "hood": {"*": [("On the middle", "In the middle")]},
    "symptoms": {"misfire": {"meaning": "The engine may not be burning fuel properly. Driving on can overheat and ruin the part that cleans the exhaust."}},
    "service": {"tire-rotation": {"name": "Swap the tires around (2.5 engine)"}, "tire-rotation-turbo": {"name": "Swap the tires around (2.0 turbo engine)"}},
    "buttons": {"start": {"what": "Starts the engine and switches the car on or off."},
                "steering-assist": {"what": "Turns on or off the help that keeps you near the middle of your lane on a highway. Only some cars have it."}},
}

HONDA = {
    "lights": {
        "brake": {"states": {
            "Stays on with the parking brake off": {"title": "Brake problem or low brake fluid",
                "meaning": "The brake fluid may be low, or something is wrong with the brakes. If the pedal feels wrong, they may not work well.",
                "note": "Press the pedal lightly to feel it. If it has no resistance, stop right away and use a lower gear to slow down if you need to."},
            "On together with the anti-lock brake light": {"title": "The brakes may be out of balance",
                "note": "For this pair Honda says to see a dealer right away. We say stop to be careful."}}},
        "parkFault": {"name": "Brake system problem", "states": {
            "Comes on while driving": {"title": "Problem with a brake system"},
            "Stays on all the time": {"title": "Parking brake or brake hold problem"},
            "On after the battery was disconnected": AFTER_BATTERY}},
        "engine": {"states": {
            "Stays on": {"title": "Exhaust cleaning system problem"},
            "Keeps flashing while driving": {"title": "The engine isn't burning fuel properly", "meaning": "Honda says to park and let the engine cool."},
            "Flashes five times, then goes off": {"title": "Not ready for an emissions test",
                "meaning": "The car has not finished the checks it needs for an emissions test. This is not a problem with the car."}}},
        "tempCold": {"states": {"Still on when the engine is warm": {"title": "Temperature sensor may be wrong"}}},
        "security": {"states": {"Keeps flashing after you try again": {"title": "Key check problem", "meaning": "The system that checks your key may not be working properly."},
                                "Flashing while parked and locked": {"title": "Theft protection is on"}}},
        "gearbox": {"states": {"Flashing": {"steps": ["Speed up gently", "Have a dealer check it right away"]}}},
        "passengerAirbag": {"states": {"On with an adult in the seat": {"title": "Airbag is off for your passenger"},
                                       "On with an empty seat or small child": {"title": "Passenger airbag is off"}}},
        "slip": {"states": {"On after the battery was disconnected": AFTER_BATTERY}},
        "slipOff": {"states": {"Stays on": {"steps": ["Hold skid control off until it beeps", "Check the light goes off"]},
                               "On after the battery was disconnected": AFTER_BATTERY}},
        "tire": {"states": {
            "Stays on": {"steps": LOW_TIRE + ["Check and fill all four tires", "Reset the tire warning in settings"]},
            "Flashes for a minute, then stays on": {"title": "Tire sensor problem", "steps": ["Check all four tires with a gauge", "Have a dealer check it soon"]},
            "On after the battery was disconnected": AFTER_BATTERY}},
        "cruiseFollow": {"states": {"White": {"title": "Cruise is ready"}, "Green": {"title": "Cruise is working"}}},
        "cruiseFault": {"states": {
            "Comes on while driving": {"title": "Cruise has a problem", "meaning": "The cruise control that follows traffic is not working."},
            "On for a while with a heavy load": {"meaning": TOO_HEAVY.format("Cruise control that follows traffic")},
            "On after the battery was disconnected": AFTER_BATTERY}},
        "safetyFault": {"states": {"On after the battery was disconnected": AFTER_BATTERY}},
        "laneFault": {"states": {"Stays on": {"title": "Lane help has a problem"}}},
        "blindSpot": {"states": {"On in a door mirror": {"label": "Light in a side mirror is on", "title": "A car is beside you"},
                                 "Flashing with three beeps": {"title": "Don't move over yet"}}},
        "cruiseGap": {"states": {"On with distance cruise": {"label": "On with cruise that follows traffic"}}},
    },
    "messages": {
        "Tire pressure monitor system problem. Check tire pressure. See your dealer.": {"title": "Tire sensor problem", "steps": ["Check all four tires with a gauge", "Have a dealer check the car"]},
        "Driver attention level low. Time for a break.": {"sign": "attention"},
        "Driver attention level low": {"sign": "attention"},
        "Blind spot information system not available": {"title": "Blind spot warning is off"},
        "Cruise mode selected": {"title": "Steady speed cruise is on"},
        "Stopped": {"title": "Cruise control stopped the car"},
    },
    "gauges": {"fuel": {"rows": [("Running out can make the engine misfire and damage its exhaust cleaning part.",
                                  "Running out can make the engine run badly and damage the exhaust cleaning parts.")]}},
    "systems": {
        "brakes": {"what": "They slow and stop the car. All four wheels have brakes."},
        "gearbox": {"normal": "The car can pull forward a little more when the engine runs faster at a stop."},
        "cruise": {"name": "Cruise that follows traffic"},
        "engine-clean": {"what": "Keeps the exhaust cleaner."},
    },
    "buttons": {
        "cruise-gap": {"what": "Sets how much room the car keeps to the car ahead when cruise control follows traffic.",
                       "how": "Press to change the gap. Hold it for one second to switch to steady speed cruise control."},
        "auto-stop-off": {"name": "Engine pause off"},
        "drive-mode": {"name": "Drive mode"},
    },
    "hood": {"jump-point": {"spot": "The engine mounting bolt. The manual has a picture of it."}},
    "service": {"gearbox-fluid": {"name": "Transmission fluid"}},
}
CRV = {
    "lights": {"brake": {"states": {"On together with the yellow brake light": {
        "meaning": "There is a problem with the brakes. The pedal can get harder to press, so push harder than usual."}}}},
    "gauges": {},
}
CIVIC = {
    "hood": {"jump-point": {"spot": "A bolt under the hood. The manual has a picture of it."}},
    "emergencies": {"dead-battery": {"steps": [("Clip its other end to the stud bolt on your car, shown in the manual.", "Clip its other end to the bolt on your car that the manual shows.")]}},
}

# three alerts with the same words on the screen become one, with the most careful advice of the three
MERGE_MESSAGES = {"tesla-model-y-2020": [{
    "text": "Vehicle may not restart: Service is required", "sign": "electric", "urgency": "soon", "title": "Problem with the big battery",
    "meaning": "Your car found a problem in the big battery system. It may not charge, drive or start again after you stop.",
    "steps": ["Do not charge the car", "Stop if anything smells or sounds strange", "If so, call Roadside Assistance", "Otherwise book service if it stays"],
    "note": "Three different problems show these same words. This is the most careful advice for all three.",
    "codes": ["BMS_a035", "BMS_a059", "BMS_a151"]}]}

TESLA = {
    "lights": {
        "brake": {"looks": "The word BRAKE in red"},
        "brakeYellow": {"looks": "The word BRAKE in yellow", "states": {"Yellow BRAKE on the screen": {
            "note": "The light can also show when the motors can't help slow the car."}}},
        "tire": {"states": {"Stays on": {"title": "Check your tire pressure",
            "steps": LOW_TIRE + ["Look at all four tires", "Add air to the door label number"],
            "note": "The light stays on until you add air and drive above 15 mph. If a tire is flat or has a hole, do not drive on it."},
            "Flashes for about a minute, then stays on": {"title": "Tire sensor problem"}}},
        "steering": None,
        "side": {"name": "Parking lights on"},
        "belt": {"looks": "A person wearing a seat belt"},
        "cruise": {"states": {"Blue number on the screen": {"title": "Cruise control is on"}}},
        "steeringAssist": {"states": {"Blue wheel on the screen": {"title": "Your car is helping to steer"}}},
        "takeOver": {"states": {"Shown with a warning chime": {"meaning": "The highway steering help has stopped working. You need to steer."}}},
        "slip": {"states": {"Stays on": {"title": "Skid control needs checking"}}},
        "abs": {"states": {"Stays on or comes on later": {"title": "Anti-lock brakes are off"}}},
        "passengerAirbag": {"states": {"Shows OFF at the top of the screen": {"title": "Passenger airbag is off"}}},
    },
    "messages": {
        "Power limited - OK to drive: Vehicle may not restart after this drive": {"title": "Problem with the big battery"},
        "Unable to charge: Service is required": {"title": "Problem with the big battery",
            "steps": ["Do not charge the car", "Stop if anything smells or sounds strange", "If so, call Roadside Assistance", "Otherwise book service if it stays"]},
        "Gearbox fluid service recommended: Schedule Service": {"title": "The transmission oil needs checking"},
        "Autosteer speed limit exceeded: Take control of steering wheel": {"title": "Too fast for highway steering help"},
        "Self-Driving features temporarily unavailable: Features may be restored on next drive": {"title": "Driving help is off for now",
            "meaning": "Highway steering help, cruise control, emergency braking and crash warnings may not work on this drive."},
        "Rear tire tread depth low - Schedule service: Inspect tires for rotation/replacement": {"steps": ["Look at how worn all tires are", "Book service to swap the tires around"]},
    },
    "symptoms": {"pulls-side": {"steps": ["Have the wheels checked"]}},
    "buttons": {"skid-off": {"name": "Getting unstuck"}, "window-lock": {"name": "Rear window lock"}, "brightness": {"name": "Screen brightness"}, "trip-reset": {"name": "Trip details"}},
    "systems": {"battery": {"name": "Big battery"}, "lights": {"name": "Automatic lights"}},
    "specs": {"tow": {"name": "Most it can tow"}},
    "gauges": {"screen": {"name": "Touchscreen"}},
}

NOW = "Pull over somewhere safe right away"
RAV4 = {
    "lights": {
        "temp": {"states": {"Comes on, with a message and a buzzer": {"steps": [NOW, "Turn the engine off", "Keep the hood shut while it steams", "Let the engine cool down fully"]}}},
        "parkFault": {"states": {"Comes on in yellow": {"title": "Problem with the parking brake"}}},
        "engine": {"states": {"Comes on while driving": {"title": "Something in the engine needs checking", "steps": ["Fill up if the tank is empty", "Tighten the fuel cap", "Have the car checked right away"]}}},
        "abs": {"states": {"Stays on": {"title": "Problem with the anti-lock brakes"}}},
        "steering": {"states": {"Comes on in red, with a buzzer": {"title": "Steering help is off"}}},
        "tire": {"states": {"Comes on and stays on": {"steps": LOW_TIRE + ["Look at all four tires", "Change a flat tire, or add air"],
                    "note": "Let the tires cool before you set the air."},
                 "Blinks for 1 minute, then stays on": {"title": "Tire sensor problem", "steps": ["Check all four tires with a gauge", "Have the system checked"]}}},
        "slip": {"states": {"Stays on": {"title": "Skid control needs checking"}}},
        "autoStopFault": {"states": {"Flashes": {"title": "Engine pause has a problem"}}},
        "autoStopOff": {"states": {"Stays on": {"title": "The engine pause is turned off"}}},
        "parkBrakeOff": {"states": {"Flashes, with a buzzer": {"title": "Parking crash help has a problem"}, "Flashes, no buzzer": {"title": "Parking crash help is paused"},
                                    "Stays on": {"title": "Parking crash help is off"}}},
        "hold": {"states": {"Stays on while stopped": {"title": "The car is holding the brakes"}}},
        "brake": {"states": {"Comes on, with a buzzer": {"note": None}}},
        "park": {"states": {"Stays on": {"note": None}, "Flashes": {"title": "Parking brake isn't fully on or off"}}},
        "keyMissing": {"name": "Key message"},
        "cruiseFollow": {"states": {"Stays on": {"title": "Cruise is on"}}},
        "blindSpotOn": {"states": {"Stays on": {"title": "Blind spot warning is on"}}},
        "snow": {"states": {"Stays on": {"title": "Snow mode is on"}}}, "eco": {"states": {"Stays on": {"title": "Fuel saving mode is on"}}},
        "sport": {"states": {"Stays on": {"title": "Sport mode is on"}}},
        "hillDescent": {"states": {"Stays on": {"title": "Downhill speed control is on"}}},
        "belt": {"states": {"On or flashing": {"title": "Someone is not buckled up"}}},
        "fuel": {"states": {"Comes on": {"title": "Fuel is low", "steps": ["Fill up soon"]}}},
        "security": {"states": {"Flashes when the car is off": {"title": "Theft protection is on"}}},
        "ice": {"states": {"Flashes 10 seconds, then stays on": {"meaning": "It is about 37 degrees Fahrenheit or colder outside."}}},
    },
    "messages": {
        "Engine Coolant Temp High Stop in a Safe Place See Owner's Manual": {"steps": [NOW, "Turn the engine off", "Let the engine cool down fully", "Have the car checked right away"]},
        "A message that tells you to visit your dealer": {"sign": "master"},
        "Radar Cruise Control Unavailable See Owner's Manual": {"title": "Cruise is paused"},
        "Radar Cruise Control Unavailable": {"title": "Cruise is paused"},
        "A message about the front camera": {"meaning": "Emergency braking, lane help, auto high beams, sign reading and cruise that follows traffic may stop working for now."},
        "A message about the radar sensor": {"title": "Front sensor can't see", "meaning": "Emergency braking, lane help and cruise that follows traffic may stop working for now."},
        "AWD System Overheated Switching to 2WD Mode": {"sign": "awd"}, "AWD System Overheated 2WD Mode Engaged": {"sign": "awd"},
        "AWD System Malfunction 2WD Mode Engaged Visit Your Dealer": {"sign": "awd"},
        "Traction Control Turned OFF": {"steps": ["Stop somewhere safe if you picked mud or rock", "Wait there until the message goes away", "Otherwise press the skid control off button"]},
        "Parking Brake ON": {"title": "Parking brake is still on"},
        "Stop & Start System Unavailable": {"title": "The engine pause is not available"},
        "Blind Spot Monitor Unavailable": {"title": "Blind spot warning is blocked"}, "Blind Spot Monitor Malfunction Visit Your Dealer": {"title": "Blind spot warning has a problem"},
        "Headlight System Malfunction Visit Your Dealer": {"sign": "headlightFault"},
        "Smart Key System Malfunction": {"title": "Key system problem"},
    },
    "systems": {
        "cruise": {"name": "Cruise that follows traffic", "how": [("A radar looks", "A sensor looks")]},
        "emergency-braking": {"how": [("A radar and a front camera look", "A sensor and a front camera look")]},
    },
    "buttons": {"trip-reset": {"name": "Trip reset"}, "auto-climate": {"name": "Automatic climate"}},
    "symptoms": {"pulls": {"title": "The car doesn't go straight"}},
}

# two or more dicts per car: every patch must match somewhere in the group
PATCHES = {
    "nissan-altima-2019": [ALTIMA],
    "honda-cr-v-2024": [HONDA, CRV],
    "honda-civic-2024": [HONDA, CIVIC],
    "tesla-model-y-2020": [TESLA],
    "toyota-rav4-2024": [RAV4],
}
