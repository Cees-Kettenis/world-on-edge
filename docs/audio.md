# Skirmish audio

The game plays local Ogg files. The eight industrial metal songs pair low guitar riffs and a full drum kit with steel strikes and steam vents. Music, Radio and Effects have separate volume controls. Radio captions still appear with the Radio slider at zero. Speech briefly lowers the music and engines.

| Situation | What to listen for |
| --- | --- |
| Main menu | *Signal Rush* (135 BPM), *Ironbound* (126 BPM) and *Fault Line* (130 BPM) play in order |
| Deployment and construction | A quieter version of the selected song, with room for radio calls |
| Shots in view or friendly units taking damage | The heavier arrangement fades up over about 1.3 seconds. After 12 seconds of quiet it fades out over 4.5 seconds. |
| Port Kestrel and Twin Rivers | Water washing over the river banks |
| Copper Basin | Dry brush moving in the wind |
| North Pass and Frostline | Lower winds over snow |
| Victory | *All Clear* plays once |
| Defeat or draw | *Blackout* plays once, with a separate spoken result for a draw |

**Settings → Skirmish music** previews the combat arrangement and saves a preference for *Deadlock* (120 BPM), *Holdfast* (105 BPM), *Short Circuit* (136 BPM), *Undertow* (108 BPM) or *Breakneck* (150 BPM). **Auto mix** opens North Pass with *Holdfast*, Twin Rivers with *Undertow* and Frostline with *Breakneck*. It fades the final chord over half a second before starting the next song. The menu follows the same rule. Each song has its own matching construction and combat arrangements. They start together and stay in time while the player builds, moves and fights.

## The eight songs

Each song opens with two bars of its main riff, then goes straight into an eight-bar chorus. The lead guitar enters within five seconds in both gameplay arrangements. A quiet stereo synth holds one chord per bar underneath the lead. The backing guitar holds pairs of notes between the low riff and the lead melody, then answers when the lead pauses. Both guitar parts change the last two bars on the second pass.

| Song | What changes as it plays |
| --- | --- |
| *Signal Rush* | The kick lands on every beat. Offbeat hats and a marching snare roll lead into the chorus as the guitars open up. |
| *Ironbound* | Low toms follow the clipped menu riff. The second guitar holds the harmony as the lead climbs into a four-bar solo. |
| *Fault Line* | A heavy snare on beat three gives the riff a half-time stomp. Low toms answer the muted guitar pickups. |
| *Deadlock* | The hi-hat accents groups of three, three and two sixteenths. A rimshot jumps ahead of beat four every other bar. |
| *Holdfast* | The snare holds beats two and four under the sliding guitar melody. Listen for the ride bell in combat and the descending tom fill. |
| *Short Circuit* | The snare doubles its pace every other bar. Loose hats mark the beat under the offbeat guitar chords in combat. |
| *Undertow* | The bass, guitars and ride cymbal swing together. A bluesy guitar line climbs in half steps over the low riff. |
| *Breakneck* | Fast palm-muted gallops drive the verses. The drums leave space for the descending chorus melody. |

## Field sounds

Steam vents, metal latches, ore tipping and power-up sounds mark everyday actions. A nearby factory, refinery or power plant adds a low mechanical rhythm. A passing locomotive adds rail noise in the direction of the train. Map ambience follows Effects and recedes during combat. Screen position determines the stereo location and level of nearby combat and movement. The nearest prominent walker supplies footsteps only when zoomed in.

Heavy impacts just outside the camera use three low-pass buses, panned left, centre and right. They fade with distance and stop after 36 cells. Only currently visible terrain can produce this audio. A short cooldown keeps a barrage from drowning out nearby fire.

## Radio

NATO, the Eastern Pact and Independent forces have different command voices. Each mobile unit has at least three selection and movement lines. Male crew roles include the engineer, infantry, driver, scout and pilot. The medic, drone operator and spotter have female voices. Campaign briefings play automatically and can be stopped or replayed with the button beside the speaker. Combat crews also alternate attack responses. New vehicle and infantry variants reuse the movement and firing audio of the related unit defined by `Catalog.archetype`.

Headquarters danger interrupts ordinary orders. The radio retains at most one pending line and expires delayed acknowledgements after 950 milliseconds. Radio calls distinguish refinery, power and airfield damage, bridge repairs, pump captures, reinforcements and garrison changes. Enemy air contact requires an airborne plane visible to the local player.

Scouts report contact. Tank crews call out hull damage, and infantry call for cover or a medic. Each of the five new field reports has two takes, including the bridge crossing call. Routine combat reports leave at least 18 seconds of game time between calls and wait for a clear radio channel.

## Rendering the score

Install NumPy, SciPy, SoundFile and FFmpeg. Download the three archives linked in the [music credits](../CREDITS.md#soundtrack-and-effects). Extract them outside the project. The sample directory should contain these folders directly.

- `Samples/black` and `Samples/green` from Black And Green Guitars
- `Growlybass/sustain` from Growlybass
- `Big Rusty - Audizer Free Drum Kit` with the WAV subfolders

Run the first command to render everything. The second example renders just one song and both of its gameplay arrangements.

```sh
python tools/rock.py /path/to/samples
python tools/rock.py /path/to/samples Holdfast
```

Dictionary keys are stable audio asset IDs. Use the song title to select a track. Each entry in `SONGS` defines the tempo, tonic and order of four-bar sections after the two-bar intro. Start `form` with `CC` for the full opening chorus. For an instrumental break, use `S` in the form and provide four bars in `solo`. Set `shuffle=True` to give eighth notes a two-to-one swing across the whole band. The `response` phrases replace the last two bars of the repeated melody. Each chord in `voicings` uses semitone offsets one octave above the tonic. A repeated riff uses the chord offsets in `reprise`. The `style` selects the drum pattern and machinery accents. Durations count sixteenth notes in 4/4. The matching entry in `DRUMS` sets the kick pattern, two alternating bars of snare and toms, cymbals, breakdown and fill. Each group of four strokes represents one beat. `STROKES` maps each symbol to a recorded hit. A dot marks a rest and `m` marks a muted stroke. Add `!` to put an extra kick on a bass note in both arrangements or `+` to add the kick during combat. Combat adds cymbals and carries the full lead melody through later choruses. Use `endings` to render the two closing themes. Import and test the new recordings with the commands below.

The renderer doubles the low rhythm guitar and gives the lead and backing guitar separate parts. Each entry in `BACKING` defines two riff bars, four chorus bars and two bars for the repeat. For example, `7/12:8` plays notes seven and twelve semitones above the root for two beats. The riff follows the chord changes. Chorus notes count from the song's tonic. The backing guitarist uses medium-strength picks and sits slightly to the right.

The renderer models a valve amplifier and speaker cabinet and mixes in some of the dry pick sound. It shapes the kick drum's low thump and beater attack separately. The bass guitar dips briefly on each kick, then recovers within 80 milliseconds. Snare and tom hits share a short stereo room sound. The timing of each drum stroke depends on its instrument and position in the song so shared hits stay aligned during a crossfade. All of this processing happens offline.

## Adding audio

See [credits](../CREDITS.md) for models, dependencies and regeneration commands. Add command text to the Heart lines in `tools/radio.py` to generate all three command voices. Add unit lines to `CAST`, `EXTRA`, `READY` and optionally `ATTACK_ALTERNATES`. Use `python tools/radio.py /path/to/models --missing` for entirely new lines. Omit the flag when changing existing words so the recordings stay in sync with the captions.

Run these commands from the project root. Keep the Godot import files with each clip. Enable looping on `brass_horizon`, `ironbound`, `undertow`, `undertow_works`, `breakneck`, `breakneck_works`, `riveters`, `riveters_works`, `overpressure`, `overpressure_works`, `works`, `freight`, `cold_iron`, `pressure`, `night_shift`, `river`, `pass`, `basin` and the engine loops. Leave looping off on spoken lines, footsteps, impacts and end themes.

```sh
godot --headless --import
godot --headless --script tests/audio.gd
godot --audio-driver Dummy --script tests/audio.gd
```

The second command checks resources, captions, map and faction choices, and sight requirements. The last requires a display and checks stream playback, stereo routing, radio priority, transitions, endings and cleanup with no sound output. For an audible check, play a match with headphones, move the camera across a firefight and then wait for the construction theme to return.
