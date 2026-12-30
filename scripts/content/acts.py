"""The title of every answer: what to do, in a few words. build.py runs this last.

"Stop now", "Get it checked soon" and "Nothing you need to do" come from the urgency (see Facts.swift).
Everything else is written here, from the steps under it. The package tests check that a title never
disagrees with its steps or with "Can I keep driving?".
"""
import json, sys
from pathlib import Path
import drives

R = Path(__file__).resolve().parents[2] / "Dashwise/Resources/Content"
# What it means -> what the answer's title tells the driver to do. Key may be "urgency|title".
A='''A car is beside you=Look before you move over
care|Don't move over yet=Stay in your lane
Don't move over=Wait until it is clear
Press the brake pedal=Press the brake pedal
You may hit the car ahead=Brake now
You may hit something ahead=Brake now
You are too close=Press the brake now
care|Emergency braking is paused=Leave more room in front
care|Emergency braking is off=Leave more room in front
Put your hands on the wheel=Hold the steering wheel
Downhill help is not holding you=Slow down with the brake
Roads may be icy=Slow down
The road may be icy=Slow down
The car can't sense your key=Check your key
You are drifting out of your lane=Steer back into your lane
You're drifting out of your lane=Steer back into your lane
You are leaving your lane=Steer back into your lane
care|Lane help has a problem=Steer as normal yourself
Read the message on the screen=Read the message on the screen
Parking brake isn't fully on or off=Use the parking brake switch again
Parking crash help is paused=Clean the bumper sensors
Parking sensors are blocked=Clean the bumper sensors
Airbag is off for your passenger=Have your passenger sit upright
care|Passenger airbag is off=Have your passenger sit upright
Both pedals are pressed=Take your foot off the gas
Pedal safety system message=Read the message on the screen
Charging has stopped=Read the message on the screen
The plug isn't fully in=Push the plug all the way in
Rear emergency braking is switched off=Look behind you when backing up
Rear emergency braking is paused=Look behind you when backing up
Something is behind you=Press the brake and hold it
Rear bumper is dirty=Clean the rear bumper
Your key is not recognized=Switch off, then on again
The road is slippery=Slow down and steer gently
care|Skid control is helping you=Slow down and steer gently
Your car can't steer right now=Take the wheel now
Someone is not buckled up=Buckle up
Someone in back isn't buckled=Ask them to buckle up
Parking brake is on=Release the parking brake
The parking brake is on=Shift out of Park to go
You may be getting tired=Stop and take a break
A door or trunk is open=Stop and close every door
A door is open=Stop and close every door
Fuel cap is loose=Park and tighten the fuel cap
A camera or sensor is blocked=Stop and wipe it clean
A tire is low on air=Pull over and check your tires
Check your tire pressure=Pull over and check your tires
The trunk is open=Stop and close the trunk
The car may be too heavy=Lighten the load
Resetting after battery work=Take a short drive
Emergency braking is switched off=Turn it back on
Fuel is running low=Fill up soon
Fuel is low=Fill up soon
The camera is too hot=Cool the car down
All crash help is off=Turn crash help back on
Service is due=Book a service soon
Skid control is turned down=Turn skid control back on
Skid control is switched off=Turn skid control back on
Skid control is off or turned down=Turn skid control back on
Trailer lights found, trailer mode off=Turn on trailer mode if you tow
A signal light may be out=Check your signal lights
Washer fluid is low=Top up the washer fluid
Look this one up=Look it up in your manual
Your car has less power=Read the message on the screen
The big battery is cold=Turn on the heat in the app
The camera checks you're paying attention=Keep your eyes on the road
info|Cruise control is ready=Set a speed to start it
info|Cruise is ready=Set a speed to start it
info|Cruise control is on=Press the brake to cancel it
info|Cruise is set=Stay ready to brake
info|Cruise is on=Stay ready to brake
Cruise speed is set=Stay ready to brake
Cruise control has stopped the car=Check the road, then go
info|High beams are on=Dim them near other cars
Your car is holding the brakes=Press the accelerator to go
info|The car is holding the brakes=Press the gas to go
info|Not ready for an emissions test=Drive normally before the test
Message about your key=Read the message on the screen
info|Lane help is on=Keep both hands on the wheel
Someone is viewing the car's location=Tap it to see more
Parking crash help is off=Brake yourself when parking
Parking sensors are off=Look around when you park
Passenger airbag is off=Check who sits there
Charging is finished=Unplug when you're ready
Plugged in but not charging yet=Check your charging schedule
Talking to the charger=Wait a moment
Highway help is on=Keep both hands on the wheel
Rear traffic alert is off=Look both ways when backing up
The car slows less by itself=Use the brake to slow down
Some crash help is off=Turn it back on in the menu
The car is watching for trouble=Touch it to switch it off
info|Skid control is working=Drive gently
Skid control is off=Turn it back on for normal roads
Highway steering help is waiting=Keep steering yourself
Highway steering help is on=Keep both hands on the wheel
Your car is helping to steer=Keep your hands on the wheel
Trailer mode is on=Leave it on while you tow
Service is coming up=Book a service soon
Service is due now=Book a service now
Car is not in Park=Shift to Park
The car is adding brake force=Keep pressing the brake
The car turned itself off=Start the engine
The tire reset did not start=Park and start it again
Cruise is paused=Keep your own distance
Driving help is off for now=Drive the car yourself
Front camera can't see=Do what the message says
Front sensor can't see=Do what the message says
Too fast for highway steering help=Take the wheel now
The front camera can't see well=Drive the car yourself
Parking brake is still on=Stop and release the parking brake
Cruise control is off=Drive the car yourself
A camera can't see=Clean the cameras after this drive
Parking brake needs a short rest=Wait a minute
Film on the windshield=Drive on to where you're going
The key is not in the car=Find your key before you go
care|Brake hold isn't working=Keep your foot on the brake
The car doesn't know this key=Use this car's own key
Key battery is low=Replace the key battery
Something blocks the seat sensor=Clear the area by the roof lights
Touch the button with your key=Touch the button with your key
The car can't find your key=Use your key card
Put the car in Park=Shift to Park
Dangerous charging adapter=Stop using this adapter
The car is not fully off=Switch the car fully off
Your headlights are still on=Switch the headlights off
Blind spot warning is blocked=Clean the back bumper
It is close to freezing outside=Watch for icy spots
The charging plug is too hot=Check the plug for dirt
The home charger is too hot=Let the charger cool
Blind spot sensors are blocked=Check your blind spots yourself
Blind spot warning is off=Check your blind spots yourself
The car can't read the charger=Try a different charger
Cruise control can't turn on=Release the parking brake
The charger went quiet=Check the charger has power
Cruise control needs your seat belt=Fasten your seat belt
The charger is waiting=Follow the steps on the charger
The road is too slippery=Slow down
The plug isn't locked in=Push the plug all the way in
Cruise or lane help turned off=Drive without them for now
The cable came out while charging=Plug it in again
A storage switch is not pushed in=Push the switch in
The plug may be frozen=Push it in and try again
Check the back seat=Look in the back seat
Ice in the charging socket=Push the plug all the way in
The charging plug is stuck=Release the plug by hand
The charger lost power=Check the charger has power
The outlet can't keep up=Take away extension cords
The camera cannot see well=Park and clean the windshield
Engine oil may be low=Park and check the oil
The key battery is weak=Touch the button with your key
Front sensor is blocked=Pull over and clean the bumper
Service is due soon=Plan your next service
Steering help is hot=Stop turning the wheel for a while
Steering help is cooling down=Turn the wheel less
It may be the wrong gas=Check which gas you use
Some of this is normal=Check the oil regularly
Your brakes are wet=Drive slowly and dry the brakes
The window has lost its position=Reset the window
Dirty glass or worn blades=Clean the windshield and blades
The front motor is off=Get it checked if it comes back
Service is overdue=Get it serviced right away
Parking brake may have a problem=Try the parking brake switch again
Your home wiring is too hot=Get the wiring checked
Your home wiring is getting hot=Get the wiring checked
The back tires are worn=Get the tires checked soon
soon|Problem with the big battery=Don't charge the car
The car is saving power=Get it checked if it comes often
The battery can't fill up fully=Get it checked if it stays
The battery won't charge past 50%=Get it checked if it stays
Exhaust gas may be getting in=Open the windows, get it checked
Fuel may be leaking=Keep flames away and get it fixed
Lever is stuck in Park=Press the brake and try again
Don't drive with it on=Don't drive until it lets go
Battery may be low=Follow the dead battery steps
The tire needs replacing=Get the tire replaced
Possible battery fire=Get away now
A tire may be damaged=Slow down and stop
Headlight problem=Check that your headlights work
Parking sensor problem=Look around when you park
unsure|Something may be leaking=Look for messages on the screen
Cruise control stopped the car=Stay in the car
The cameras are still learning=Keep driving as normal
The car put itself in Park=Buckle up and close the door
Press the brake harder=Press the brake harder
The engine pause is not available=Keep driving as normal
Ready to start=Hold the brake and press start
Time for a break=Take a break if you need one
Windshield camera is too hot=Cool the car down
Anti-lock brakes are working=Keep pressing the brake
info|This is normal=Keep pressing the brake
The anti-lock brakes are working=Keep pressing the brake
Often normal=Get it checked if it won't stop
Usually normal=Get it checked if drops collect
Water mist in the light=Get it checked if water collects
Damp air is inside the car=Turn on the defroster
Smells can build up in the vents=Switch to outside air
A good time to change gear=Change gear when you can'''
A={k.replace("'","\u2019"):v.replace("'","\u2019") for k,v in (l.rsplit('=',1) for l in A.split('\n'))}
# one car says it differently: (file, kind, part of the text or title) -> act
# Where one car needs other words: cars, kind, light, what it means, title.
OV=[(('nissan',),'L','blindSpot','A car is beside you','Don’t move over yet'),(('general',),'L','blindSpot','A car is beside you','Don’t move over yet'),
    (('toyota',),'L','blindSpot','A car is beside you','Look before you change lanes'),(('nissan','general'),'L','passengerAirbag','Airbag is off for your passenger','Stop and have them sit upright'),
    (('toyota',),'L','emergencyBrakeOff','Emergency braking is paused','Read the message on the screen'),(('tesla',),'M',None,'Emergency braking is off','Check again on your next drive')]
RESTART=lambda st:any('Turn the car off, then on again' in s for s in st) and any(s.startswith('Pull over') for s in st)
LINKS={'after-battery':'Take a short drive','too-heavy':'Lighten the load','skid-off-braking':'Turn skid control back on','skid-off-cruise':'Turn skid control back on','windshield-camera':'Stop and clean the windshield','front-sensor':'Stop and clean the front bumper'}


def act(car, kind, sign, o):
    t, u, steps = o["title"], o["urgency"], o.get("steps") or []
    for cars, k, s, title, a in OV:
        if car.startswith(cars) and k == kind and s in (None, sign) and title == t: return a
    if kind == "M" and car.startswith("honda") and "attention level" in o["text"]: return "Stop and rest" if "break" in o["text"] else "Plan a break soon"
    if u == "soon" and RESTART(steps): return "Pull over and restart the car"
    if u == "info" and not steps and t not in ("A good time to change gear", "Press the brake harder"): return None
    return A.get(u + "|" + t) or A.get(t)

def put(o, a):
    items = [(k, v) for k, v in o.items() if k != "act"]
    o.clear()
    for k, v in items:
        if k == "title" and a: o["act"] = a
        o[k] = v

def save(path, data): path.write_text(json.dumps(data, indent=1, ensure_ascii=False) + "\n")

def apply():
    missing = []
    for f in sorted((R / "cars").glob("*.json")) + [R / "general.json"]:
        g = json.loads(f.read_text())
        items = [("L", l["sign"], s) for l in g["lights"] for s in l["states"]]
        items += [("M", m.get("sign"), m) for m in g.get("messages") or []] + [("S", s["id"], s) for s in g.get("symptoms") or []]
        for kind, sign, o in items:
            put(o, act(f.name, kind, sign, o))
            if "act" not in o and (o["urgency"] in ("care", "unsure") or o["urgency"] == "info" and o.get("steps")): missing.append(f"{f.stem}: {o['title']}")
        for o in (g.get("messages") or []) + (g.get("symptoms") or []):
            try: drives.put(f.stem, o)
            except KeyError: missing.append(f"driving on, {f.stem}: {o.get('text') or o['name']}")
        save(f, g)
    links = json.loads((R / "links.json").read_text())
    for l in links: put(l, LINKS.get(l["id"]))
    save(R / "links.json", links)
    return missing

if __name__ == "__main__":
    for m in apply(): print("no title for", m)
