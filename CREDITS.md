# World on Edge credits

## Soundtrack and effects

The eight instrumental songs and two closing themes are original World on Edge arrangements. [The score renderer](tools/rock.py) sequences individual recorded notes and drum hits. It models the guitar amplifier and cabinet and synthesizes the backing keyboard, low bass reinforcement, steel plates, ratchets, press impacts, motor sweeps and steam vents. The game ships the mixed audio. The recording libraries used for this score carry a [CC0 dedication](https://creativecommons.org/publicdomain/zero/1.0/).

- [Black And Green Guitars](https://github.com/sfzinstruments/karoryfer.black-and-green-guitars/releases/tag/v1.000) by Karoryfer Samples. Brian Wood recorded the Gretsch Anniversary and Hofner Club guitars.
- [Growlybass](https://github.com/sfzinstruments/karoryfer.growlybass/releases/tag/v1.002) by Karoryfer Samples supplies the Jazz Bass notes.
- [Big Rusty](https://audizer.com/free-drum-kits/big-rusty/) by Karoryfer Samples supplies the acoustic kit. This score uses the stereo WAV one-shots prepared by Audizer.

`tools/foundry.py` creates the latches, machinery and rail loops, hopper, valve, dynamo and foundation sounds. `tools/score.py` supplies interface sounds and flybys. `tools/soundscape.py` renders the three stereo landscapes. `tools/unit_audio.py` creates the vehicle and aircraft loops.

Close-up footfalls use [42 Snow and Gravel Footsteps](https://opengameart.org/content/42-snow-and-gravel-footsteps) by Corsica_S, released under CC0 by qubodup. To regenerate them, extract the archive and run `python tools/footsteps.py /path/to/extracted/files` with NumPy, SciPy and SoundFile 0.13 or newer.

## Combat recordings

The game uses edited samples from three CC0 collections.

- [The Free Firearm Sound Library](https://opengameart.org/node/21826) by Ben Jaszczak, Brian Nelson, Kevin Heras and Matthew Nanney supplies individual shots and sustained bursts.
- [Cannon Shot](https://freesound.org/people/qubodup/sounds/187767/) by qubodup supplies the two cannon blasts and their echoes.
- [25 CC0 bang / firework SFX](https://opengameart.org/content/25-cc0-bang-firework-sfx) by rubberduck supplies the low end of the cannon and the impact effects.

To regenerate the combat sounds, extract `Prepared SFX Library.7z` and `25-CC0-bang-sfx.zip` into one source directory and save the [high-quality MP3 preview](https://cdn.freesound.org/previews/187/187767_71257-hq.mp3) there as `cannon.mp3`. Install NumPy, SciPy and SoundFile 0.13 or newer. Run `python tools/fire_audio.py /path/to/sources` from the project root, then let Godot reimport the Ogg files.

## Radio

The 385 voice clips use [Kokoro 82M](https://huggingface.co/hexgrad/Kokoro-82M) with [English voices](https://huggingface.co/hexgrad/Kokoro-82M/blob/main/VOICES.md). Heart handles the menu and NATO announcements, Fable handles Eastern Pact command and Sarah handles Independent command. Infantry uses Michael, engineers use George, medics use Bella, pathfinders use Daniel and shield guards use Onyx. The construction crew uses George, miners use Eric, scout cars use Puck, armoured vehicles use Fenrir and carriers use Lewis. Drones use Kore, jets use Echo and airlifters use Liam. Breakers use Echo, Rangers use Liam, Sentinels use George, Spotters use Lily, Mammoths use Onyx, Outriders use Daniel, Wardens use Fenrir and Vaqueros use Puck. Emma, Jessica and Bella voice Marta Voss, June Bell and Inés Luna respectively. The model is released under Apache 2.0. The game ships the rendered audio and captions and runs fully offline.

To regenerate the voices, install NumPy, SciPy, SoundFile and kokoro-onnx 0.6.1 in a Python 3.12 environment. Put `kokoro-v1.0.onnx` and `voices-v1.0.bin` from the [model release](https://github.com/thewh1teagle/kokoro-onnx/releases/tag/model-files-v1.0) together in a directory. Run `python tools/radio.py /path/to/models` from the project root. The [music rendering instructions](docs/audio.md#rendering-the-score) cover the instrumental arrangements. For the interface sounds, machinery and ambience, install FFmpeg and run `python tools/score.py`, `python tools/foundry.py` and `python tools/soundscape.py`. Run `python tools/unit_audio.py` to regenerate vehicle and aircraft loops. Reimport the audio in Godot and keep looping enabled on the menu songs, all ten skirmish arrangements, the two mechanical loops, the three landscapes and the eight engine sounds under `assets/audio/motion`. See the [audio guide](docs/audio.md) for playback and verification.

## Art, type and engine

The building, unit, walk cycle, explosion, ground and scenery artwork was generated with OpenAI image generation for this project. The title map comes from the project's original menu study. Godot draws the interface, effects and terrain. See the [skirmish atlases and prompts](docs/art-atlases.md) for the town, Eastern Pact and faction landmarks.

Rajdhani by Indian Type Foundry is distributed under the SIL Open Font License 1.1. See `assets/fonts/OFL.txt` in the source or `OFL.txt` in the desktop archive.

Built with [Godot Engine](https://godotengine.org/license/). The desktop archives include the MIT license and third-party notices in `Godot-LICENSE.txt` and `Godot-COPYRIGHT.txt`.
