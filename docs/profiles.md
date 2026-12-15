# Balance profiles

Open **Settings** and select the balance editor. Choose a preset or type a value directly into the table. Hover over a field to see its bundled value and limits. Tab moves through editable cells. Green values differ from Standard. Correct red entries before changing tabs or applying the draft.

| Preset | Effect |
| --- | --- |
| Standard | Restores all bundled values |
| Quick | Reduces build times by 25%, rounded to whole seconds |
| Resilient | Gives buildings and civilian shelters 25% more health |

**Apply & Save** writes the changes to `user://balance.override.json` and activates them for new offline matches and simulations. Both sides use the same base values before country bonuses, ranks and matchup modifiers. To return to the shipped balance, choose **Standard** and then **Apply & Save**. **Undo All** returns the draft to the active profile. LAN uses the bundled catalog and leaves your saved profile intact.

## Compare a change

Start with one value and keep the matchup, map, pilots and seed fixed. To test infantry training time, save the following object as `trial.json`.

```json
{
  "seconds": {"infantry": 7}
}
```

From the project root, run both trials. The terminal uses Standard unless you pass a profile.

```sh
godot --headless --no-header --script tools/simulate.gd -- --trace=1 --balance=standard
godot --headless --no-header --script tools/simulate.gd -- --trace=1 --balance=trial.json
```

Compare the number of troops trained at the same game time. Longer matches give both sides more time to build. For individual unit matchups, use `--mode=troops` with health or damage changes. Training time only matters when a queue produces the units.

The `--balance` option accepts `standard`, `quick`, `resilient`, a JSON file path or `user://balance.override.json`. Reports include the active overrides under `profile`. Save that object as a standalone JSON file to repeat the test on the same game version.

## File format

Each table maps internal item IDs from [the catalog](../game/catalog.gd) to numeric overrides. Leave unchanged entries out. The loader applies each profile over the shipped defaults. It rejects unknown fields and values outside these limits before changing any live tables.

| Table | Allowed range | Units |
| --- | --- | --- |
| cost | 1 to 9,999 | Whole credits |
| seconds | 1 to 300 | Whole seconds |
| health | 1 to 9,999 | Whole health points |
| damage | 1 to 1,000 | Whole points per hit before modifiers |
| range | 1 to 9 | Cells |
| speed | 0.5 to 10 | Cells per second |

Use `godot --headless --script tests/profiles.gd` to check presets, invalid inputs, persistence, production and unit statistics. The test uses a temporary profile path.
