# Dashwise

An iPhone app that tells you what the lights, messages and buttons in your car mean, in plain words, from your car's own owner's manual.

- `docs/PLAN.md`: what is being built and why it is built this way
- `docs/FACTS.md`: where every answer comes from, how urgency is decided, and what is missing
- `CREDITS.md`: sources and licenses

## Run it

Open `Dashwise.xcodeproj` in Xcode 26, pick an iPhone and press Run. There are no outside libraries and nothing to sign up for. To run it on your own iPhone, choose your team under Signing & Capabilities first.

- `Dashwise/`: the app (SwiftUI)
- `Dashwise/Resources/Content/`: the answers, one file for each car
- `Packages/DashwiseKit/`: search, lights that belong together, questions, service dates, the plug-in reader and the photo finder, with tests that also run without a simulator
- `DashwiseUITests/`: walks through every flow as a new driver
- `scripts/screenshots.sh`: takes a picture of every screen, in light and dark
- `scripts/content/build.py`: makes the content files from `research/`

GitHub runs the package tests on every push. Its Macs are used only when a commit message asks: `[build]`, `[tests]`, `[pictures]`, `[release]` or `[all]`.

## Cars it knows

2019 Nissan Altima, 2024 Toyota RAV4, 2024 Honda CR-V, 2024 Honda Civic and Tesla Model Y (2020 to 2024). Any other car gets general advice, and the app says so on every answer.

To add a car: read its official manual, add a file like `research/nissan-altima-2019.json`, run `scripts/content/build.py`, then the package tests. They check that every light has a drawing, an urgency, steps and a source.

## Put it on TestFlight

This needs a paid Apple Developer account, so it is yours to do:

1. In Xcode, open the project, select the Dashwise target, then Signing & Capabilities, and choose your team. Change the bundle identifier if `com.krishnasathvik.dashwise` is taken.
2. In App Store Connect, add a new app with the same bundle identifier.
3. In Xcode, choose Any iOS Device as the destination, then Product, Archive.
4. In the window that opens, choose Distribute App, then TestFlight.
5. In App Store Connect, open TestFlight and add yourself as a tester.

For the privacy questions: the app collects nothing. Looking up a car number or recalls sends the number, or the year, make and model, to the US road safety agency (NHTSA), after the driver asks for it.

## What has been tested

- The app builds on GitHub's Macs with Xcode 26. Walk-throughs in a simulator cover every flow, starting from a new phone: the first light, adding the car after the answer, a car we have no manual for, flashing, not sure, the wrong light, a message on the screen, needing a tow, just curious, no connection, permissions refused and large text. One of them checks that no screen says how the car is. Sixteen passed together in one run on December 30, 2026. The new start, the My car tab and the nearby search came after that run.
- Every screen was photographed in light and in dark and looked at one by one. `scripts/screens.txt` lists all 109.
- The facts and logic have their own tests, which run on every push. One checks that the title of every answer fits its steps and "Can I keep driving?".
- The photo finder noticed about 7 of 10 lights in 12 real photos kept aside for the test. When it called a match clear, it was right 37 of 38 times with the car known, and 34 of 34 without. The driver confirms every match. See `scripts/finder/README.md`.

## What has not been tested

- A real iPhone: camera, microphone, location and calls were only tried in a simulator.
- The plug-in reader works with a made-up reader in the tests, never yet with a real one.
- No light or answer has been checked in a real car.
