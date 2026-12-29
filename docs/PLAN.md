# Dashwise for iPhone: the plan

## What it is
You see a light on your dash. Dashwise tells you in plain words what it means and what to do. It works without an account and, for everything urgent, without a connection.

## The look
- The dashboard is the app: a dark dash on top where the real lights glow, a plain white page below that reads like a good manual.
- Color belongs to the lights. Everything else is black and white, so red always means something.
- Lights behave like the real ones: steady, flashing, or off.
- One typeface, Archivo. No cards, no gradients, no decoration. Thin lines, one main button per screen.
- Only five answers: Stop now, Get it checked soon, Take care of it, Just so you know, Not sure yet.

## Rules for the words
Every sentence must make sense to someone who has never opened a hood. The official name of a light appears only where a mechanic needs it. We never say a car is safe to drive, never name a broken part as certain, and never suggest a repair at the roadside.

## Screens
1. **Start:** pick your car, read the number on the car (VIN), your dash is ready.
2. **Find a light:** home, camera, photo results, pick the right match, describe it, all lights.
3. **The answer:** how is it acting, stop now, take care of it or get it checked, normal light, screen messages, the manual page behind it.
4. **Work it out:** several lights with one cause, a few questions, what to do next, roadside help.
5. **Learn:** tap your dash, lights at startup, how a system works, what's this button.
6. **Garage:** your cars, car page, warning history, one warning, mechanic report, works without internet.
7. **More:** service, recalls, under the hood, plug-in reader, ask anything.
8. **When it can't help:** unusable photo, car not covered yet.
9. Also: sounds and smells, settings, no connection, camera, photos, voice, location or Bluetooth refused.

## Flows
- **A light came on:** home, tap the light, say how it acts, get the answer, save it, make a report.
- **I don't know the light:** photo or words, confirm the match, same answer.
- **Several lights:** photo or "more lights are on", shared cause, questions, what to do next, save.
- **At the side of the road:** stop now, call, send my location, steps for a flat, dead battery, hot engine and more.
- **No car added:** everything above still works with general help, clearly marked.

## Cars
The app has the full facts from the owner's manuals of the 2019 Nissan Altima, 2024 Toyota RAV4 (gas), 2024 Honda CR-V (gas), 2024 Honda Civic Sedan and 2020 to 2024 Tesla Model Y. Any other car gets general help: what at least two of these manuals or a US government source agree on. It is always marked as general. See `FACTS.md`.

## How it is built
- **App:** SwiftUI, iPhone, iOS 17 and later. No outside libraries, no accounts, no tracking, no keys.
- **`Packages/DashwiseKit`:** all facts and thinking: search, links between lights, questions, service dates, report, photo finder, fault code reader, car lookup. It has no screens, so it is tested on Linux on every push.
- **Photos:** a small network, trained on our own drawings, finds lit symbols on the phone. It misses some, so the driver confirms every match and can add a light. Numbers are in `scripts/finder/README.md`. Words on the screen are read with Apple's text recognition. Photos never leave the phone.
- **Ask anything:** finds passages in the app's own facts and shows them with their source. It doesn't write answers, so it can't make them up.
- **Car number and recalls:** two free services of the US road safety agency (NHTSA). The app says what will be sent and asks first.
- **Plug-in reader:** reads fault codes over Bluetooth from readers made for iPhone. It only reads, it can't change or clear anything.
- **Storage:** one file and a photo folder on the phone. Everything can be erased in Settings.

## Not part of this version
Website, accounts, Android, diesel and commercial cars, warranty and price estimates, other languages on screen (search understands common Spanish words).
