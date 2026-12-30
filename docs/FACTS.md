# Where the car facts come from

## Sources
| Car | Manual | Read |
|---|---|---|
| 2019 Nissan Altima | Official PDF with the October 2018 supplement | 2026-12-29 |
| 2024 Honda CR-V | Official web manual, 00X31-3A0-6100 | 2026-12-29 |
| 2024 Honda Civic Sedan | Official web manual, 00X31-T20-6200 | 2026-12-29 |
| 2020 to 2024 Tesla Model Y | Official web manual, software 2026.44.25 | 2026-12-29 |
| 2024 Toyota RAV4 (gas) | Official digital manual, OM42F42U | 2026-12-29 |

Help for all other cars also uses the NHTSA page on tires and the US rules 49 CFR 571.126 (skid control), 571.135 (brakes) and 571.138 (tire pressure).

## How they are made
1. One reader per car wrote the facts from that car's own manual, with the page or section for every entry. Nothing comes from forums or other cars.
2. The raw facts are in `research/`. The short quotes that backed each entry are not in this public repo, because the manuals are copyrighted.
3. `scripts/content/build.py` turns them into `Dashwise/Resources/Content/`. Our wording lives in `fixes.py`, the lights in `signs.txt`, and the general help, the links between lights and the questions in their own files. `wording.py` goes over all of it last and puts in the words people really use. A fix that no longer matches a fact is reported, never skipped silently.
4. The same script checks fields, urgency, sign names, forbidden words, step length and that every entry has a page, section or address.

Run it again after any change: `python3 scripts/content/build.py`

## Urgency
It comes from what the manual tells the driver to do, never from the light's color. These are our own decisions:

| Case | We say | Why |
|---|---|---|
| Low tire pressure, steady | Pull over and check your tires | Nissan, Toyota and Tesla say to stop and check. The first steps still say slow down and pull over somewhere safe. |
| Emergency braking, rear braking, lane help, blind spot, highway steering or cruise problem | Pull over and restart the car (Altima), others Get it checked soon | Nissan asks the driver to stop only to restart the car. The steps say so. |
| Front sensor blocked (Altima) | Pull over and clean the bumper | The driver cleans the bumper. |
| Passenger airbag off with an adult in the seat | Stop and have them sit upright | The step to stop when it is safe stays. |
| Red brake light with the anti-lock light (Honda) | Stop | More careful than Honda's own line, which says to see a dealer right away. |
| Flashing check engine light (Altima) | Stop | One page allows a gentle drive under 45 mph, another says not to keep driving. |
| Tesla message "Power limited - OK to drive" (BMS_a027) | Stop | The manual says not to drive, although the message says OK. |
| Tesla "Vehicle may not restart: Service is required" | Don't charge the car | Three alerts show the same words, so we show one entry with the most careful advice. |

## "Can I keep driving?"
For lights, `Drive.swift` answers it from the urgency and the steps above, nothing else:
- Stop: "No. Pull over and stop".
- The steps tell the driver to stop, pull over or do something before driving: the answer says to do that first.
- Get it checked, with no such step: "Yes, for now", because the manual asks for a check, not a stop.
- The manual says to have it checked immediately: the title is "Get it checked right away" and the answer "Only to get it checked".
- When a light means "stop" as soon as it flashes, the answer for the steady light says so in red.
- For things to do this second, such as taking the wheel, the question is left out.

For sounds, smells, feelings and messages it is decided one by one in `scripts/content/drives.py`, from what that car's manual says about driving on. For example, Nissan says to drive with all windows open when exhaust gets in, and to avoid high speeds with wet brakes. Where a manual only says to have it checked, the answer is "The manual doesn't say. If in doubt, don't". A message that sends the driver to a dealer says "Only to get it checked". The question is left out where the car is parked, plugged in or won't start. `build.py` stops when a new entry has no decision.

## Help for other cars
- An entry needs two manuals, or one manual and a US government page. `basis` lists them. The rest say "Look this one up".
- When carmakers differ we use the most careful one. That makes the airbag light and the yellow brake light "Stop", because Tesla says so. The note says what the others say.
- Engine paused at a stop, engine still cold and eco mode rest mostly on the two Honda manuals.
- The step to call 911 for a fire after a crash is only in Tesla's manual.

## Links between lights
`certainty: "manual"` means a manual says it. `"likely"` means it is our own best guess, and the text says so. No link may calm the driver down: the screen always uses the most urgent advice it has.

## Colors and pictures
- `colorSure: false` means the manual didn't name the color.
- `colorFrom` marks colors that US rules fix: brake red, anti-lock, skid control and tire pressure yellow, turn signals green, high beams blue or green. We could read this in 49 CFR 571.108, 571.135 and 571.138 and in NHTSA papers. The table in 571.101 is only published as a picture, so the high beam color was not read there.
- `looksFrom: "standard symbol"` means Honda's web manual shows the light only as a picture, so we describe the standard symbol.

## Known gaps
- **Altima:** many colors are not stated. It has no engine temperature light, only the dial. Places under the hood were measured by eye from the drawings. Audio, camera and navigation pages were not read.
- **CR-V and Civic:** pictures could not be opened, so button places and under-hood places are mostly missing. The web manual has no full list of screen messages. The pages on manual Civics were only partly read, and the tire repair kit is not covered.
- **Model Y:** the alerts page is cut off, so the list of messages is not complete. Tire pressures are only on the car's own label. Screens change with software updates.
- **RAV4:** only the book for cars built in Japan through June 2024 was read. Hybrid, Prime and cars built in Canada have their own. The pages on driver aids were read only in part, and there are no service intervals or lockout steps. Button places come from small drawings.
- Nobody has checked the facts against a real car yet.
