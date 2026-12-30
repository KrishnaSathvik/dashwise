"""The answer to "Can I keep driving?" for sounds, smells, feelings and the car's messages. acts.py runs this.

Lights get theirs from their urgency and steps (see Drive.swift). A sound or a message says less, so each one is decided here
by hand, from what that car's manual says about driving on. Where the manual only says to have it checked, the answer says that
the manual doesn't say, and to be careful. A reason is given where the answer isn't plain from the steps.
Nothing is asked where the car is parked, plugged in or won't start: those are listed under PARKED.
"""
FORNOW, YES, SLOW, SELF = "Yes, for now", "Yes", "Yes, but slowly", "Yes, if you steer yourself"
BUCKLED, STOP, STEPS, SHOP = "Yes, once everyone is buckled up", "Stop somewhere safe first", "Do the steps below first", "Only to get it checked"
UNSAID = "The manual doesn\u2019t say. If in doubt, don\u2019t"
N, R, H, V = "nissan", "toyota", "honda", "tesla"

SYMPTOMS = {
 N: {"exhaust-smell": "Only with all windows open",   # "drive with all windows fully open, and have the vehicle inspected immediately"
     "abs-pulse": YES, "brake-squeak": YES, "foggy-lamps": YES,   # the manual calls these normal
     "wet-brakes": SLOW,   # no high speeds until the brakes feel normal
     "brakefluid-drops": "Not if the level is below MIN",
     "oil-drops": "Not if the oil is below L",   # too little oil can damage the engine
     "wiper-chatter": STEPS,
     **dict.fromkeys("exhaust-sound lever-stuck heavy-steering brake-screech brake-pedal coolant-drops brake-spongy pulls shake fuel-smell puddle knock tire-bulge steering-loose".split(), UNSAID)},
 R: {"abs-pulse": YES, "musty-vents": YES, "heavy-steering": YES,   # turn the wheel less, or stop and let it cool
     "parkbrake-stuck": "Not until the brake lets go", "flat-look": "Not on a flat tire", "runs-hot": "Not if it reaches the red zone at H",
     "foggy-windows": STEPS,
     **dict.fromkeys("leak exhaust-sound tire-squeal bump-noise engine-ping rough weak pulls-braking pulls brake-spongy".split(), UNSAID)},
 H: {"brake-pulse": YES, "heavy-steering": STEPS,
     **dict.fromkeys("brake-grind vibration tire-bulge exhaust-noise knocking".split(), UNSAID)},
 V: {"pedal-pulse": YES, "foggy-lamps": YES, "stiff-pedal": "Not if a brake light is on", "window-stuck": STEPS,
     **dict.fromkeys("brake-squeal pedal-pulls wheel-shake pulls-side no-walker-sound leak".split(), UNSAID)},
}
# The start of the words on the screen.
MESSAGES = {
 N: {"Tire Pressure Low": STOP, "Malfunction": STOP, "Not Available System Malfunction": STOP, "System Fault": STOP, "Driver Attention Alert Malfunction": STOP,
     "Not Available Front Radar": STOP, "Loose Fuel Cap": STOP, "Release Parking Brake": STOP, "Door Open": STOP, "Trunk Open": STOP, "Driver Attention Alert - Take": STOP,
     "CVT Error": SHOP, "Chassis Control": SHOP, "AWD Error": SLOW, "TPMS Error": FORNOW,   # as its light
     "Key System Error": "Yes, if the engine is running",   # "you can drive the vehicle"
     "Headlight System Error": UNSAID, "Parking Sensor Error": UNSAID,
     "Low Fuel": YES, "Low Washer": YES, "Key Battery Low": YES, "Low Outside": YES, "Unavailable: ": YES, "Currently Not": YES, "Timer Alert": YES,
     "No Key Detected": STEPS, "Not Available Parking Brake": STEPS, "Shipping Mode": STEPS, "Not Available Seat Belt": BUCKLED, "Not Available Poor Road": SLOW},
 R: {"Smart Key": SHOP, "Engine Maintenance": SHOP, "A message that tells you to visit": SHOP, "AWD System": SHOP, "Brake Hold Malfunction": SHOP, "Non-Dedicated": SHOP, "Blind Spot Monitor Malfunction": SHOP,
     "High Power": UNSAID, "Headlight System": UNSAID, "Engine Oil Level": STOP, "Parking Brake ON": STOP, "Parking Brake Unavailable": STEPS,
     "Maintenance Required": YES, "Radar Cruise": YES, "A message about": YES, "Parking Brake Temporarily": YES, "Press Brake More": YES, "Stop & Start": YES, "Blind Spot Monitor Unavailable": YES},
 H: {"Tire pressure monitor": FORNOW, "Driver attention level low. Time": STOP, "Driver attention level low": YES, "Some driver assist systems cannot operate: Camera": YES,
     "Some driver assist systems cannot operate: Clean": STOP, "Blind spot": YES, "Maintenance Due": YES, "Maintenance Past Due": SHOP, "Calibration failed": STEPS, "Lane departure": SELF, "Stopped": YES},
 V: {"Powertrain issue": SHOP,   # the car may have to shut down while driving
     "Unable to charge: Service": UNSAID, "Vehicle may not restart": UNSAID, "Assist for low brake": UNSAID, "Rear tire tread": "Not on worn out tires",
     # Tesla says that the car can be driven
     "High voltage battery": FORNOW, "Maximum battery": FORNOW, "Unable to charge - Maximum": FORNOW, "Front motor": FORNOW, "Gearbox fluid": FORNOW,
     "Automatic Emergency": YES, "Self-Driving": YES, "Cruise control": YES, "Camera blocked": YES, "Front camera": YES, "Vehicle Hold": YES,
     "Autosteer speed": SELF, "Take over": SELF, "Vehicle automatically parked": STEPS, "Cabin occupancy": STEPS},
}
PARKED = {
 N: ["Key ID Incorrect", "Engine start picture", "Shift to Park", "Push ignition", "Reminder: Turn OFF", "Check Back Seat", "Push brake and start"],
 R: ["slow-crank", "Shift to P", "Auto Power OFF"], H: ["To start, touch"],
 V: ["Drive Disabled", "Charging", "Unable to charge - ", "Charge ", "Cable blocked"],
}
ANSWERS = {FORNOW, YES, SLOW, SELF, BUCKLED, STOP, STEPS, SHOP, UNSAID}

def drive(car, o):
    """The answer, None where the question makes no sense, or KeyError where nobody has decided yet"""
    brand, name = car.split("-")[0], (o.get("text") or o["id"]).replace("\u2019", "'")
    if o["urgency"] == "stop" or o["urgency"] == "info" and not o.get("act"): return None
    if "text" not in o: found = {name: SYMPTOMS[brand][name]} if name in SYMPTOMS[brand] else {}
    else: found = {k: v for k, v in MESSAGES[brand].items() if name.startswith(k)}
    parked = [k for k in PARKED[brand] if name.startswith(k)]
    best = max(found, key=len, default="")
    if parked and max(map(len, parked)) >= len(best): return None
    return found[best]

def put(car, o):
    items = [(k, v) for k, v in o.items() if k != "drive"]
    d = drive(car, o)
    o.clear()
    for k, v in items:
        o[k] = v
        if k == "steps" and d: o["drive"] = d
    if d and "drive" not in o: o["drive"] = d
