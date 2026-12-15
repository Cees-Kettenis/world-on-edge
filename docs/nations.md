# Skirmish countries

Complete a War factory to unlock your national unit and facility. Find the facility in **Q Base** and the unit in **E Units** for infantry or **R Mech** for vehicles. Infantry still need a Barracks. Each player can own one national facility alongside their alliance landmark. Sell or lose it to free the slot.

| Country | Passive | Exclusive unit | Facility |
| --- | --- | --- | --- |
| United States | Aircraft fly 10% faster | Ranger · 325 credits · fast infantry with 15 cells of vision | Flight school · 950 credits · aircraft production runs 25% faster |
| Germany | Armoured vehicles and Sentinels gain 10% health | Sentinel · 1,250 · deals 30% extra damage to armour | Foundry · 1,150 · vehicle production runs 20% faster |
| United Kingdom | Scout cars and recon drones see 3 cells farther | Spotter · 350 · infantry with 22 cells of vision | Signal relay · 900 · mobile units see 4 cells farther |
| Russia | War factories and refineries gain 15% health | Mammoth · 1,500 · slow vehicle with 30% extra damage to buildings | Smelter · 1,250 · earns 10% extra on ore deliveries |
| China | Barracks trains units 10% faster | Outrider · 380 · light scout that counters infantry | Academy · 1,150 · new combat infantry start as Veterans |
| North Korea | Defences gain 20% health | Warden · 425 · infantry with 25% extra damage against ground targets while garrisoned | Grid reserve · 850 · supplies 135 power even when damaged |
| Mexico | Engineers and miners move 15% faster | Vaquero · 625 · fast vehicle with 45% extra damage to scouts | Civic centre · 900 · national ability recharges 50% faster |

These are the default prices. Balance profiles can override them.

The Grid reserve supplies power until destroyed. Other facilities need enough power to work. Losing power stops their bonuses until the grid recovers. Troops keep ranks they have earned. Academy graduates need three actual kills for Elite.

National abilities remain available from the Barracks stage. The Foundry and Second shift stack for 2.4 times normal production speed. A Smelter applies after the Deep seam bonus, so a full 400-credit load is worth 660 while both bonuses apply. A powered Civic centre reduces the full Public works recharge from 120 seconds to 80.

## Testing counters

Every country can train Anti-armour infantry from a Barracks for 300 credits. The open-ground trials use equal spending and swap the starting positions. At 900 credits per side, one Armoured vehicle beats six Infantry, six Infantry beat three Anti-armour, and three Anti-armour beat one Armoured vehicle. At 1,500 credits per side, three Scout cars beat ten Infantry. Garrison cover, veterancy, and national bonuses can change the outcome.

Run `godot --headless --script tests/nations.gd` to test those eight encounters, production requirements, prices, passives, facility bonuses and replacement. The trials exercise the regular match simulation.

## Extending a roster

The `Country` enum in `game/catalog.gd` ties together `NATIONS`, `NATIONAL_UNIT`, `NATIONAL_BUILDING` and `PASSIVE`. Register a unit in its production tab and choose its source building as the first prerequisite. `Base.items()` filters the roster and `Base.missing()` enforces ownership. Keep each visible tab within eight entries.

Assign a familiar visual and sound fallback in `ARCHETYPES`. Register stat defaults, size, power and hints in the catalogue. Put one-time spawn modifiers and damage matchups in `game/simulation/nations.gd`, with ongoing bonuses at the point of use in `Base` or `Match`. Add a country case to the roster test.
