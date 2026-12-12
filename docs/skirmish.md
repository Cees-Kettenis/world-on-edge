# Skirmish

The aim is for the first match to teach the rules and the second to give you a reason to change countries. Every country can use every map. Pick opponents freely, including mirror matches. In this alternate present, Russia, China and North Korea form the Eastern Pact to keep their power stations and industrial supply routes running during the blackout crisis. NATO and the Eastern Pact each have three playable countries. Mexico stays independent.

## Seven countries

Each player gets one free ability on a 120 second cooldown. Click the Special ability button below the minimap or press A. The first charge is ready when the barracks opens. Losing the barracks disables the button until rebuilt. Rebuilding never refreshes a charge. Show what the next press will do, how long the effect lasts and when it will be ready again. Explain an unavailable action on hover. Spend the charge only when the effect succeeds. For example, Field service needs a damaged vehicle and Second shift needs a vehicle order. Cancelling placement keeps the charge.

| Side | Country | Ability | When to use it |
| --- | --- | --- | --- |
| NATO | United States | **Reserve company** brings three infantry to headquarters. | Spend early credits on a miner and still have a group to send out. |
| NATO | Germany | **Second shift** doubles vehicle production speed for 20 seconds. | Save up and line up several orders before using it. Normal prices apply. |
| NATO | United Kingdom | **Field service** restores up to half the maximum health of every friendly ground vehicle, including miners. | Keep a damaged fleet working without replacing it. |
| Eastern Pact | Russia | **Deep seam** adds 200 credits to each of the next three ore deliveries. | Secure a mining route and time the deliveries to pay for expansion. |
| Eastern Pact | China | **Modular refinery** places a free refinery near a friendly miner, even outside the base. | Cut the return trip from a distant ore field. Allow 15 power for the new building. |
| Eastern Pact | North Korea | **Reserve grid** supplies 100 extra power for 60 seconds. | Open the operations centre before a second power plant, or buy time after losing a substation. |
| Independent | Mexico | **Public works** sends two engineers to headquarters. | Take two sites early or reclaim them after an opponent moves on. |

### How the Eastern Pact plays

On North Pass, Russia can stay home and earn a bonus on its first three loads. China can send a miner into a side valley and build a drop-off beside the rich ore. North Korea can skip the first trip to a substation and use the workshop route instead. They share the same starting units and build order.

- **Modular refinery.** Show valid footprints within four cells of a friendly miner. Recheck the miner's position, visibility and clear ground on confirmation. The refinery arrives ready to use, takes no queue slot and consumes the usual 15 power. It grants no sale refund or additional building range. The AI favours a rich field with several loads left and a long return trip.
- **Reserve grid.** Show temporary power separately in the gauge. At ten seconds remaining, preview the balance after expiry and sound a warning if it will go negative. At expiry, remove only the bonus and apply normal low-power rules. The AI activates when demand exceeds supply or a queued building will cause a shortfall.

## Art direction for review

Use contemporary industrial architecture and a fixed isometric camera. Keep the same footprint for each type of building across countries. Put national character in the roofline, construction materials and machinery. Reserve a separate stripe and selection marker for player ownership. A player who chooses Russia should be able to play in blue. Use the [revised North Pass study](concepts.md#north-pass-scale-revision) as the scale reference.

| Country | Construction and silhouette | Miner |
| --- | --- | --- |
| United States | Low hangars, broad doors, warm concrete and exposed steel trusses | High cab and a wide open box |
| Germany | Repeated sawtooth roof bays, zinc cladding and graphite frames | Squared cab with split bins |
| United Kingdom | Brick plinths, curved metal roofs and glazed ends | Rounded canopy and short hopper |
| Russia | Tall precast panels, offset service towers and oxide trim | Oversized wheels and a deep ribbed bed |
| China | Modular steel bays, long skylights and a cream roof with jade trim | Flat cab, stepped side panels and a segmented hopper |
| North Korea | Compact concrete halls, raised central roof vents and dark green enamel doors | Narrow cab, squared wheel arches and a high-sided box |
| Mexico | Pale rendered walls, shaded courts, terracotta and solar canopies | Light sun shield over a sloped bed |

The original harbour image was rejected. Compare the factory and miner silhouettes at playing distance before commissioning finished assets. Keep ore bright enough to spot against all three terrains. Show ownership by raising a flag on the captured building.

## Three maps

![Top-down skirmish layouts with headquarters, ore, terrain and engineering sites](boards/maps.svg)

These are blockouts for two players. Read each square as a proposed 100 × 100 cell map viewed from above. Start A at approximately 15,50 and B at 85,50. Rotate gameplay features 180 degrees around the centre. Roads are landmarks. Units can cross open ground, and ridges and water block ground movement. Leave a lane through the central workshop yard on North Pass.

| Map | Opening choice | Map-specific playtest |
| --- | --- | --- |
| Port Kestrel | From A, take the north road to rich ore or head east to the crossing. A nearby substation can replace your second plant. B faces the reverse choice. | Do players use both bridges? Keep both bridges open for the first balance pass. Try a timed drawbridge later as a separate variant. |
| Copper Basin | The central pit has three rich deposits. The side roads offer workshops. Invest pump income in a second miner or send infantry to the pit. | Can a player recover from losing the centre before the first vehicle arrives? |
| North Pass | Send a miner around a ridge to a side valley or take the central workshop. Engineers can take substations on the way out. | Does anyone give up the workshop to claim both valleys? Can two miners pass each other at a gap? |

Test the shortest walk from each start to home ore, the nearest rich deposit and each available site type. Mirror travel time within one simulation tick on an empty map. Keep ore outside the starting clearing and check both routes into the wider map.

## Room to build

Reserve **20 × 20 flat, buildable cells** at each start on all three 100 × 100 maps. That gives each player 4% of the map to grow into. Use columns 5 through 24 for A and 75 through 94 for B, both on rows 40 through 59, counting from zero. Move props and ridge edges clear of this land. Painted tracks stay buildable. The clearing guarantees usable terrain. It gives no free buildings and sets no limit on expansion.

![Example layout with room for three more factories and two separate routes](boards/base-layout.svg)

| Building | Occupied cells |
| --- | --- |
| Headquarters or war factory | 3 × 3 |
| Ore refinery, including the modular version | 3 × 2 |
| Power plant, barracks or operations centre | 2 × 2 |
| Wall segment or defence post | 1 × 1 |

The example fits seven buildings, four posts and a perimeter with two three-cell openings. The three dotted plots each fit another factory. They are examples of usable ground, never fixed building slots. The empty lane between the factory and the lower plots stays open for troops. The refinery faces a separate exit to the ore.

- Keep the model, foundation and collision footprint in agreement. Remove oversized concrete aprons. A painted verge or vehicle track must never block placement.
- Test placement within six clear cells of an eligible building, measured between the nearest footprint edges on each grid axis. Let walls and posts reach ten cells so a player can enclose the clearing. Neither extends construction range. Keep the modular refinery's special placement rule.
- Show the factory exit, refinery approach and existing rally paths during placement. Flag blocked exits before the player commits. Leave routes under player control. Avoid invisible clearance zones. Give the AI the same checks and encourage it to keep a three-cell lane open.
- Offer straight wall runs on W. Preview the total price, leave marked openings clear and charge only for new segments. Keep the individual wall option.

## Economy and build order

Use the [original manual's construction and mining controls](https://manualzz.com/doc/24314810/westwood-studios-red-alert-2-user-manual) and the [refinery and barracks prerequisite for the factory](https://www.scribd.com/document/942336208/Rulesmd-ini-dat). Values below are World on Edge playtest proposals.

Start with 7,000 credits and a mobile construction vehicle. Select the vehicle and click Deploy or press D to deploy the HQ. Both oil pumps start neutral, one near each base. Capture either with an engineer. Each pump pays 50 credits for every five full seconds of continuous ownership. Recapturing a pump restarts its payout timer. A blocked footprint leaves the vehicle mobile. The starting vehicle counts as the HQ for defeat checks. Reveal the starting area and allow orders into unexplored terrain. Remember explored land and last-known buildings, but hide enemy units outside friendly vision.

| Construction | Requires | Credits | Seconds | Power change | Opens |
| --- | --- | ---: | ---: | ---: | --- |
| Power plant | HQ | 400 | 12 | +100 | Barracks and refinery |
| Barracks | Power plant | 500 | 15 | −20 | Infantry, engineers, country ability |
| Ore refinery | Power plant | 1,400 | 25 | −15 | One miner and an ore drop-off |
| War factory | Barracks and ore refinery | 1,000 | 28 | −60 | Scout cars, armour, extra miners |
| Operations centre | War factory | 1,200 | 32 | −50 | Live radar and heavy carriers |
| Radar station | Barracks | 500 | 14 | −20 | Live radar and 28-cell sight radius while powered |
| Airfield | War factory | 1,100 | 26 | −30 | Recon drones, strike jets and airlifters |
| Wall segment | Barracks | 50 | 3 | 0 | Blocks ground movement, no build range |
| Bunker | Barracks | 500 | 16 | 0 | Durable ground defence |
| Sky guard | War factory | 550 | 16 | −15 | Covers airborne units while powered |
| Watchtower | Barracks | 200 | 8 | 0 | 19-cell sight radius |
| Defence post | Barracks | 300 | 10 | −5 | Compact base defence, no build range |

Without interruptions the first four structures cost 3,300 and take 80 seconds plus placement time. Power demand is 95 of 100. One engineer and a scout bring spending to 4,050. That leaves 2,950 credits before the first ore delivery or oil payment. Expect the first scout around 92 seconds. Another plant or a captured substation can cover the operations centre.

### Sidebar construction

1. Use [Q, W, E, R and Y](design.md#camera-and-controls) from anywhere on the map. Left-click a portrait to start work. Show price on hover and a sweep over the portrait as work progresses. Unlock prerequisites on placement. Keep the current world selection.
2. Run one structure slot, one site slot and separate ordered queues for infantry, vehicles and aircraft. Repeated unit clicks append orders and show counts. The W tab contains walls, defence posts, radar and airfields. An ability uses no construction slot.
3. Spend credits as work advances. An order waiting its turn costs nothing. When funds run out, keep progress intact and resume automatically when income arrives. A manual hold stays put through an ore delivery.
4. Right-click the active portrait to hold. Left-click to resume or right-click again to cancel and return exactly what was paid. For repeated unit orders, remove one waiting copy per right-click before holding the active copy. A lost producer pauses its line until replaced.
5. When a structure is ready, announce it and show **Ready** on its portrait. Click it to pick up a footprint. Allow clear, flat ground near an eligible friendly base building. Use green plus a check or red plus a cross. Revalidate at click time. An invalid click keeps the preview. Right-click on the field puts it away, keeping the item ready and its slot occupied. Right-click the ready portrait to discard and refund it once.
6. Left-click a valid footprint to place. A short assembly animation plays at the chosen location. Count the building and its effects exactly once. Select the barracks, factory or airfield, then left-click open ground to place the rally flag. Right-click on the field or minimap also works. A dashed line connects the selected producer to the flag. Setting a flag chooses which building serves that production queue. Each new ground unit takes an open spot near the flag. Click **Clear rally** to reset. Existing orders stay in place.
7. Repair mode toggles paid repairs on damaged structures. Sell mode removes an eligible structure and returns half its paid cost. Protect the sole HQ from sale under the HQ defeat rule. Public sites and free ability buildings have no sale value.

Damaged power plants generate proportionally less power. Under a deficit, halve ground production speed, pause aircraft production and jet servicing, and remove live enemy contacts. The minimap still shows terrain and friendly forces and accepts orders. Restore them as soon as supply recovers. Show demand and supply throughout the outage.

### What the miner does

1. Placing a paid refinery dispatches one miner to the nearest reachable ore field. A captured refinery or China's free modular drop-off grants no miner. Miners consider all deposits on the map, including unexplored areas. The fog clears only as they travel. Right-click a deposit to give it priority while it has ore and remains reachable. After a move or rally order, miners resume work from their new position. Stop or Guard keeps them in place.
2. Show a fill bar and visible cargo. At capacity return to the nearest reachable friendly refinery, unload and resume harvesting. Right-click a refinery to unload early for a proportional payout. The HQ cannot accept ore.
3. Award 400 credits per full home load or 800 for rich ore. Loading takes two seconds on regular ore and four seconds on rich ore. A partial delivery consumes only the ore carried. Clear the cargo exactly once. If the last refinery disappears, hold the load and notify the player. Resume when a refinery becomes available.
4. Aim for a six to nine second round trip with a nearby refinery. The home field starts with four loads and replenishes one every four seconds up to that limit. Each rich patch holds eight loads. If the field runs out or the route closes, switch to the shortest reachable route. When no route is available, alert the player once and retry every two seconds or as soon as the terrain opens.

Replace lost miners through the factory or a new paid refinery. Sell an eligible building or capture an oil pump for emergency funds. The HQ provides no passive income or free replacement miners.

### Units and capture

| Unit | Credits / seconds | Role |
| --- | --- | --- |
| Infantry | 150 / 6 | Inexpensive group for holding ground |
| Engineer | 250 / 9 | Claims one public site and stays there as its operator |
| Medic | 300 / 10 | Restores 12 health per second to one nearby wounded soldier |
| Pathfinder | 225 / 8 | Fast infantry with a 19-cell sight radius |
| Shield guard | 375 / 13 | Slower infantry with 245 health |
| Miner | 650 / 18 | Collects ore automatically |
| Scout car | 500 / 12 | Quick exploration and early map presence |
| Armoured vehicle | 900 / 22 | Durable ground unit for breaking a defended position |
| Recon drone | 450 / 14 | Flies over ridges and water to reveal terrain beyond the front |
| Strike jet | 900 / 20 | Returns after three shots or the last waypoint. D recalls it early. Service takes five powered seconds |
| Airlifter | 800 / 18 | Carries four troops over obstacles. Right-click a parked airlifter to board, then press D after landing to unload |
| Heavy carrier | 1,200 / 30 | Advanced vehicle that transports up to four infantry or engineers |

The barracks trains all five troop types. The factory produces miners, scouts and armoured vehicles. An operations centre unlocks heavy carriers in the factory queue. The airfield runs its own queue under Y Air.

Select an engineer and right-click a neutral or opponent-owned public building. Preview the path and a flag cursor. On arrival the engineer needs four uninterrupted seconds at the entrance. Moving, taking damage or losing the engineer interrupts progress. The first valid completion changes ownership, consumes one engineer and raises a flag. Break same-tick ties by stable unit ID. Other engineers stop outside. A lost site immediately stops its benefit. Sites stay on the map for recapture. Player-built structures are excluded.

| Public site | Benefit while held | Visual cue |
| --- | --- | --- |
| Oil pump | 50 credits every five seconds | Income pop-up and sidebar total |
| Substation | 75 additional power | Insulator bank lights up and the HUD gauge changes |
| Workshop | Restores 3% of maximum health per second to friendly ground vehicles within six cells after five seconds out of combat | Open service bay and a repair marker |

Only one engineer can operate a particular site. Public sites have no sale value and never extend base placement range.

The first balance check compares an engineer's 250-credit cost to 25 seconds of pump ownership. Two extra engineers from Mexico are only valuable if both can reach useful sites. Russia gains 600 credits over three loads, whether the ore is rich or ordinary. Britain's repair amount caps at the unit's maximum health. Pause Germany's timer when the entire game is paused, but keep it running if its queue empties.

## Opponent and match end

The AI pays the same costs, uses the same line of sight and issues the same orders as the player. It knows map landmarks and starting locations. It remembers sightings, never reads hidden movements and sends scouts to refresh stale information. It rebuilds lost prerequisites, replaces a lost miner and uses its country's ability when it would help.

- **Relaxed** gives the player time to expand. Reconsider plans every eight seconds and pursue one objective at a time.
- **Standard** checks every four seconds and splits attention between ore and public sites.
- **Hard** checks every two seconds, changes routes after losses and keeps a reserve to recover. Test Standard first.

Destroy the opposing HQ or its undeployed starting vehicle, or accept surrender to win. Both players losing their last command asset on the same tick is a draw. Keep a match going after a player loses a site or their last miner. Aim for 15 to 25 minutes. Record the first vehicle time, income by source, site ownership, ability activations and winner. Swap starts before changing prices. A playtest succeeds when players can describe a different opening worth trying on the same map.
