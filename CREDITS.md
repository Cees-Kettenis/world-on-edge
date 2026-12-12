# World on Edge credits

## Soundtrack and effects

*Cold Iron* (112 BPM) and *Pressure* (128 BPM) are original instrumental industrial metal compositions for the menu and skirmish. The synth guitars, bass, drums, metallic percussion and six effects come from the offline generator in `tools/score.py`. No external song recordings or sampled game dialogue are included.

## Radio

Command uses [Cori high](https://huggingface.co/rhasspy/piper-voices/tree/main/en/en_GB/cori/high) and field units use [Bryce medium](https://huggingface.co/rhasspy/piper-voices/tree/main/en/en_US/bryce/medium). Both synthetic voices are listed as public domain in [Bryce Beattie's voice catalogue](https://brycebeattie.com/files/tts/). Piper generated the 38 original lines offline. The game ships rendered audio and captions. Neither the inference engine nor model weights are included.

To regenerate audio from the project root, use Python 3.12 with NumPy, SciPy, SoundFile, piper-tts 1.9.1 and FFmpeg. Place each ONNX model and its matching configuration together in a directory as `cori.onnx`, `cori.onnx.json`, `bryce.onnx` and `bryce.onnx.json`. Run `python tools/radio.py /path/to/models` and `python tools/score.py`, then reimport in Godot. Keep looping enabled for the two songs.

## Art, type and engine

The building, unit, ground and scenery artwork was generated with OpenAI image generation for this project. The title map comes from the project's original menu study. Godot draws the interface, effects and terrain.

Rajdhani by Indian Type Foundry is distributed under the SIL Open Font License 1.1. See `assets/fonts/OFL.txt` in the source or `OFL.txt` in the desktop archive.

Built with [Godot Engine](https://godotengine.org/license/). The desktop archives include the MIT license and third-party notices in `Godot-LICENSE.txt` and `Godot-COPYRIGHT.txt`.
