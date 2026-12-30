# Skirmish fairness

Run these checks from the project root. The first command checks opening decisions and simultaneous combat. The second runs four complete Standard US mirrors on North Pass. The third reports simulation time with 200 idle infantry.

```sh
godot --headless --script tests/fairness.gd
godot --headless --script tests/fairness.gd -- --full
godot --headless --script tests/fairness.gd -- --benchmark
```

## What should stay the same

Reversing the order in which two AI controllers register should leave the match unchanged. Swapping team labels while keeping the same countries, controllers and starting locations should exchange the reported team results. The test compares the tick, outcome, balances, match statistics and unit state by physical starting position.

A mirror match can still have a winner. Navigation, terrain and contested sites can favour one starting position. Run both orientations before drawing conclusions about a country or pilot.

## Long matches

After four waves the stock AI prioritises a visible victory objective. Aircraft with a direct attack order save their rounds for that target. A jet that loses sight of its target resumes an ordinary advance. Relaxed sends jets with ground waves. Hard can send serviced jets back between waves after four attacks. Standard waits until eight. All levels still need an airfield, available aircraft, power for servicing and sight of the objective for these repeat sorties.

## How a tick works

* Initial IDs follow starting position. When both controllers are due to think, first choice alternates between the two starting positions. Production orders finishing on the same tick alternate priority separately. Each player retains their own queue, credit costs and build time.
* Ground units choose targets before anyone on the ground moves. Combat stores the damage at the time each shot is committed. Occupants can return fire on the tick they evacuate. A lethal exchange can eliminate both sides, and several hits on one victim give one kill.
* A Ranger who fires outside a building and earns a kill recovers 20 health after the volley, provided the Ranger survived the return fire.
* Surviving units move and interact with buildings after those hits resolve. Engineers still have to reach the building and complete the capture. The normal visibility, occupancy and evacuation rules apply.
* Automatic target searches use a local grid of opposing units. Candidates stay in their original order, and normal sight, range and target filters make the final decision. Direct commands and ground suppression use their own target checks.

## Measuring performance

The benchmark warms up for 20 ticks, then times 1,500 ticks with 100 infantry near each starting location. Compare runs on the same machine with similar background load. This isolates simulation cost. It does not measure rendering, busy battles, input latency or frame rate at 1080p.
