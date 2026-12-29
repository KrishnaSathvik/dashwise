# Light finder

Finds lit symbols in a photo of a dash and ranks which of our drawings each one is. Runs on the phone, in plain Swift
(`LightFinder.swift`). `finder.py` is the same thing in Python and is what the numbers below were measured with.
A test checks that both give the same answers. The driver confirms every match.

## How it works
1. Shrink the photo to at most 1920 px. Mark pixels brighter than their surroundings, at five settings.
2. Keep bright pieces that have a color. Join close pieces of one color (OFF under the car, the dot under a line).
3. Cut each candidate to 48 x 48 gray and ask a small network (6 filter layers, 519 KB, 8 bit): which of 81 drawings, or not a light.
4. The color and the list of lights the car has only shift the ranking. Overlapping finds: the surest one stays.
5. `clear`: at least 90% sure, far ahead of the next guess, at least 17 px, and not a white picture beside a gauge.

The network saw only made-up pictures: our drawings and about 390 common variations (`variants.py`), with blur, glow, noise, tilt and
neighbours (`synth.py`). Some variations come from Material Design Icons (Apache 2.0). No photo was used for training.

## Numbers
| Set | Lights | Noticed | First guess right | "Clear" was right | False finds |
|---|---|---|---|---|---|
| Real photos kept aside, car unknown | 85 in 12 photos | 71% | 67% | 34 of 34 | 8, none clear |
| The same, car known | 85 in 12 photos | 73% | 68% | 37 of 38 | 8, one clear |
| Real photos used while building, car unknown | 85 in 12 photos | 91% | 86% | 48 of 49 | 4, none clear |
| New made-up dashes | 868 in 200 | 85% | 84% | 688 of 690 | 3, one clear |

The first two rows are the ones to believe. The rule about white pictures was added after looking at them. Before it, "clear" was right 34 of 35
times (car unknown) and 38 of 40 (car known). 85 lights is a small set, so treat "about 95%" as the honest figure.
Badly blurred or dark versions of all 24 real photos were turned away every time.

The real photos come from the public set HANTIFARAH/car-dashboard-warning-icons on Hugging Face (listed as CC BY 4.0, but it holds stock pictures).
They are not in this repo. We undid that set's flips and turns, and typed the right answers ourselves.

## Limits
- It misses about 3 in 10 lights in hard photos. The app must let people add one, and must never say "nothing else is on".
- Weak spots: black symbols on a lit red disc (some Opels), symbols crossed by a needle, very small ones (under about 15 px),
  words, unlit-looking lights in sunshine, a stretched photo, strong tilt (over about 20 degrees).
- The pump or thermometer beside a gauge can come up as "not sure". A fuel pump with drops can be taken for plain low fuel, and wrongly be called clear.
- It can't tell steady from flashing.
- Not looked for: dots, plain single letters, NORMAL, padlock, camera, speed signs and other screen pictures (`SKIP` in `variants.py`).

## Make it again
`pip install torch numpy opencv-python-headless resvg-py skia-pathops fonttools`, `npm i @mdi/svg` and set `MDI` to its svg folder. Then
`python3 train.py pool`, `python3 train.py fit`, `python3 export.py`, `python3 measure.py made`, `python3 demo.py PHOTO.png`, `python3 fixtures.py`.
After adding a drawing to `scripts/art/signs.py`, either add it to `SKIP` or train again.
