# Dashwise for iPhone: the plan

## What it is
You see a light on your dash. Dashwise tells you in plain words what it means and what to do. It works without an account and, for everything urgent, without a connection.

## The look
- White in light mode, navy in dark mode. The app follows the phone.
- Blue is the one main action. Green is for "from the manual" and other small touches. Red and amber belong to warning lights and to "stop".
- Lights sit on a dark piece of dashboard in both modes and behave like the real ones: steady, flashing or off. When motion is turned off on the phone, "on" and "off" stand side by side instead.
- The iPhone's own typeface and icons. No gradients, no glow, no decoration.
- All colors, sizes and corners are in `Dashwise/Design/Look.swift`.
- The title of every answer says what to do: "Stop now", "Get it checked soon", "Fill up soon", "Pull over and check your tires", or "Nothing you need to do". It never disagrees with "Can I keep driving?" or the steps under it. The package tests check every light, message and sound.
- A line that opens something has a small picture in front. A page with nothing on it says why and what to do next.

## Rules for the words
**The app never says how the car is.** It can't know. No "no warnings", no "fixed", no "overdue". It says what a light means and what the manual tells you to do. What the driver types stays as their own note. Numbers like tire pressure are shown as what to use, not as readings.

Every sentence must make sense to someone who has never opened a hood. Plain, but normal: we say "rotate the tires" and "power steering", as people and shops do. A shop's word that few drivers know comes with its meaning beside it, and the manual's own name of a light is at the end of its answer. `scripts/content/wording.py` holds these words. We never say a car is safe to drive, never name a broken part as certain, and never suggest a repair at the roadside.

## The flow
A new driver first sees what the app is: "See a light on your dash? Find out what it means", three steps and one button. Then straight to the lights. No car is asked for before the first answer.

What light do you see? > photo, tap it, or describe it > Is it this one? Steady, flashing or not sure > what it means, can I keep driving, what to do > save it or call for help.

- **Not sure** gives the more careful answer and says so. When a light means "stop" only while it flashes (check engine), the app first helps the driver tell: stop somewhere safe, watch it, count to ten. "I still can't tell" then gives the flashing advice and says why.
- **Flashing** and other emergencies get a red "Stop now" screen with the steps, a call, a tow truck nearby and "send my location".
- **Get it checked** answers have "Find a repair shop nearby", which searches Apple Maps. We name no company. Without a connection the app says what still works.
- **Several lights:** pick them all, or confirm them from a photo. If they share one cause the app says so, otherwise the most urgent comes first. Same page as for one light: what to do, can I keep driving, save, call for help.
- **Done** at the top of an answer leads straight home.
- **No car yet:** everything above works with general advice, clearly marked. "Add your car" stands under each of those answers. After adding it, the same answer comes from the car's own manual. The driver picks the make first, so nobody has to look for "another car". The engine is only asked on the service plan and under the hood, where the facts differ.

## Screens
- **Home:** the eight lights people worry about most, all lights and the photo button, large. Small under them: describe it, a message from the car, a sound, smell or feel. The car's name at the top switches cars.
- **Words on the car's screen:** the ones to stop for come first.
- **Saved:** what the driver looked up, their notes, and one page to show a mechanic.
- **Help:** call, send my location, a tow truck or repair shop nearby, get safe, and steps for a flat, dead battery, hot engine and more.
- **My car:** service plan from the manual and service history, safety recalls, tires, fuel and fluids, plug-in code reader, change or add a car. Without a car it says what you get, and the reader and the lessons still work. One line opens **Learn your car:** ask a question, what the gauges show, what each light means, lights at startup, buttons, how things work, under the hood.
- **Settings:** your roadside number, miles or kilometers, where the answers come from, erase everything.

## Cars
The app has the full facts from the owner's manuals of the 2019 Nissan Altima, 2024 Toyota RAV4 (gas), 2024 Honda CR-V (gas), 2024 Honda Civic Sedan and 2020 to 2024 Tesla Model Y. Any other car gets general help: what at least two of these manuals or a US government source agree on. It is always marked as general. See `FACTS.md`.

## How it is built
- **App:** SwiftUI, iPhone, iOS 17 and later. No outside libraries, no accounts, no tracking, no keys.
- **`Packages/DashwiseKit`:** all facts and thinking: search, links between lights, questions, service plan, page for the mechanic, photo finder, fault code reader, car lookup. It has no screens, so it is tested on Linux on every push.
- **Photos:** a small network, trained on our own drawings, finds lit symbols on the phone. It misses some, so the driver confirms every match and can add a light. Numbers are in `scripts/finder/README.md`. Words on the screen are read with Apple's text recognition. Photos never leave the phone.
- **Ask anything:** finds passages in the app's own facts and shows them with their source. It doesn't write answers, so it can't make them up.
- **Car number and recalls:** two free services of the US road safety agency (NHTSA). The app says what will be sent and asks first.
- **Plug-in reader:** reads fault codes over Bluetooth from readers made for iPhone. It only reads, it can't change or clear anything.
- **Storage:** one file and a photo folder on the phone. Everything can be erased in Settings.

## Not part of this version
Website, accounts, Android, diesel and commercial cars, warranty and price estimates, other languages on screen (search understands common Spanish words).
