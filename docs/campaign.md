# Double Sold

Two release orders bear the same serial number. At Port Kestrel, a bridge operator has to decide who gets the generators before the hospital loses power. The paperwork leads to a second shipment on the US–Mexico border.

Open **Campaign** and choose an unlocked mission. The arrow keys change the briefing, Enter starts it and Esc returns to the menu. The green H on the chart is your starting position. The gold dots mark the sites named in the briefing.

In a mission, the top-left panel tracks the current order and remaining time. Click a location beneath the order to centre the camera. Gold rings on the minimap follow the targets, including moving carriers. The clock runs in simulation time, so pausing stops it and changing game speed affects it.

| Mission | Country | Time | Objective |
| --- | --- | --- | --- |
| Night shift | Germany | 6 min | Deploy the MCV, power the barracks, train an engineer and claim the hospital. Park both generator carriers nearby. |
| The other receipt | Russia | 7 min | Garrison the customs warehouse, bring the marked carrier for inspection, reopen the bridge with an engineer and drive to the west quay. |
| Last sailing | United Kingdom | 8 min | The first site your engineer opens sets the exit. The depot restores a short crossing. The airport gives you a different return destination. Bring the rescue carrier within five cells of both crew members, wait for boarding and return with both aboard. |
| The red seal | United States | 8 min | Capture the oil pump, garrison the warehouse and hold both for a full minute. |
| Waterline | Mexico | 10 min | Send your three engineers to the pump, substation and hospital. Protect all three for 90 seconds. Losing a site resets the hold timer. |
| Cut the line | Mexico | 7 min | Sabotage the enemy bridge depot, capture the airport and defend it for 60 seconds. A patrol brings an engineer to retake it. |

Keep the MCV or deployed HQ alive. Losing essential cargo, crew or a required warehouse ends the mission. Destroying the opposing HQ cannot complete an order. Missions use scripted responses and fixed starting forces, with normal skirmish construction, controls and country abilities. In missions four and five, holding the sites starts the opposing waves.

Completing a mission unlocks the next one. Progress lives in `user://double-sold.cfg`, separate from skirmish settings. Replaying an earlier mission preserves later unlocks. A restart begins the current mission again. The save records completed missions only.

## Development

- `game/campaign/story.gd` holds the briefings, site lists, match settings and unlock ledger.
- `game/campaign/briefing.gd` draws charts from the simulation's terrain and landmark data.
- `game/campaign/objectives.gd` replaces the skirmish victory rules for these matches. It evaluates site ownership, proximity, passengers and timers on simulation ticks.
- `game/campaign/battle.gd` extends the skirmish screen with the objective panel, radio captions and debrief.

Run `godot --headless --script tests/campaign.gd` from the project root. The test drives all six missions through the simulation, including both evacuation routes, and checks failure conditions and progression against a disposable profile.
