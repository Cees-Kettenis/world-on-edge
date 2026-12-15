# Skirmish opponents

Choose a personality for the opponent’s priorities and a difficulty for the pace. Balanced is the default. All seven use the normal production queues, costs, power requirements and country bonuses. They train their national unit and aim to build their national structure alongside their faction landmark.

| Personality | What to look for |
| --- | --- |
| Balanced | Starts with power and a refinery, then develops a mixed army. |
| Defensive | Builds two early defence posts and a second bunker. Tries to keep four ground units home. |
| Aggressive | Opens with a barracks before the refinery. Sends smaller groups at two thirds of the usual interval. |
| Industrial | Adds a second refinery before operations, aims for at least three miners and reserves more army slots for vehicles. |
| Air superiority | Starts an airfield as soon as the factory allows, seeks one extra jet and can fly in the opening wave. |
| Territorial | Uses up to two engineers at once, favours oil pumps and airports and seeks up to three garrisons. |
| Adaptive | Tracks visible aircraft, vehicles and infantry. Can prioritise two Sky Guards, additional breakers or armour accordingly. |

## How much time do I have?

| Difficulty | Earliest attack | Opening group limit | Normal interval | Planning interval |
| --- | --- | --- | --- | --- |
| Relaxed | 8:00 | 4 | 2:30 | 8 seconds |
| Standard | 5:30 | 8 | 1:55 | 4 seconds |
| Hard | 3:55 | 14 | 1:30 | 2 seconds |

The clock measures game time. Aircraft and scouts count toward the same opening limit. Defensive and Industrial add 20 seconds between attacks. Relaxed skips new combat unit orders during two out of every four planning cycles. Construction, economic recruitment and jobs already underway continue.

A defender can react to a visible intruder near its base immediately. Engineers and garrison troops can contest the home half of the map before the first attack. The opponent knows public sites and the opposing start location. It uses current sight for army counts and can return to previously spotted buildings. The normal endgame reveal applies when command is lost under Buildings or Elimination rules.

## Verification

Run `godot --headless --script tests/personalities.gd` for all 21 difficulty and personality combinations, visibility checks and a simulated Industrial versus Territorial opening. Run `godot --headless --script tests/balance.gd` for mirrored openings and simulator controls.
