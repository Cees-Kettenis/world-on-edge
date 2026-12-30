#!/usr/bin/env bash
set -euo pipefail

project=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
godot_bin=${GODOT_BIN:-godot}
destination=${1:-$project/dist}

project_version=$(sed -n 's/^config\/version="\([^"]*\)"$/\1/p' "$project/project.godot")
if [[ ! $project_version =~ ^[0-9]+\.[0-9]+(\.[0-9]+)?$ ]]; then
  echo "Set a numeric config/version in project.godot for the desktop bundle." >&2
  exit 1
fi
version="$project_version-beta"
if [[ ${GITHUB_EVENT_NAME:-} == push && ${GITHUB_REF_TYPE:-} == tag && ${GITHUB_REF_NAME:-} != "v$version" ]]; then
  echo "Tag ${GITHUB_REF_NAME:-} does not match the project version v$version." >&2
  exit 1
fi

scratch=$(mktemp -d)
trap 'rm -rf -- "$scratch"' EXIT
install -d "$destination" "$scratch/packages" "$scratch/notices"
destination=$(cd -- "$destination" && pwd)
prefix="World-on-Edge-$version"

run_checked() {
  local log="$scratch/godot.log"
  if ! "$@" >"$log" 2>&1 || grep -Eq 'SCRIPT ERROR:|^ERROR:' "$log"; then
    cat "$log" >&2
    exit 1
  fi
}

engine_build=$("$godot_bin" --version)
engine_version=${engine_build%%.stable.*}
for notice in LICENSE COPYRIGHT; do
  curl --fail --silent --show-error --location --retry 4 \
    "https://raw.githubusercontent.com/godotengine/godot/$engine_version-stable/$notice.txt" \
    -o "$scratch/notices/Godot-$notice.txt"
done
cp "$project/CREDITS.md" "$project/assets/fonts/OFL.txt" "$scratch/notices/"

# Let individual platforms fall back to installed official templates. Stage
# links in a private data directory so editor settings and templates stay intact.
installed="${XDG_DATA_HOME:-$HOME/.local/share}/godot/export_templates/$engine_version.stable"
compact="$project/build/templates/$engine_version.stable"
runtime="$scratch/data/godot/export_templates/$engine_version.stable"
mkdir -p "$runtime"
for name in linux_release.x86_64 windows_release_x86_64.exe windows_release_x86_64_console.exe macos.zip; do
  if [[ ${WOE_STOCK_ENGINE:-0} != 1 && -s "$compact/$name" ]]; then
    echo "Using compact $name"
    ln -s "$compact/$name" "$runtime/$name"
    if [[ $name == macos.zip ]]; then
      cp "$compact/MoltenVK-LICENSE.txt" "$scratch/notices/"
    fi
  elif [[ -s "$installed/$name" ]]; then
    echo "Using installed $name"
    ln -s "$installed/$name" "$runtime/$name"
  elif [[ $name != windows_release_x86_64_console.exe ]]; then
    echo "Missing $name. Build the matching template or install Godot $engine_version templates." >&2
    exit 1
  fi
done
export XDG_DATA_HOME="$scratch/data"

# Test and export the same staged files. Never re-encode the source recordings
# or let a release change the editor's lossless imports.
stage="$scratch/project"
mkdir -p "$stage"
cp -R "$project"/{assets,game,tests,tools,project.godot,export_presets.cfg} "$stage/"
# Never ship a developer's stale or platform-specific editor binaries.
rm -rf -- "$stage/game/native"
echo "Building native combat for Linux, Windows and macOS"
bash "$project/tools/build-native.sh" "$scratch/native"
mkdir -p "$stage/game/native"
cp "$scratch/native/"{front.gdextension,front.gdextension.uid,libfront.so,front.dll,libfront.dylib} "$stage/game/native/"
cp "$scratch/native/"*LICENSE.txt "$scratch/notices/"
project="$stage"
# Godot 4.7.2 can race while importing both Rajdhani fonts on worker threads.
printf '\n[editor]\nimport/use_multiple_threads=false\n' >> "$project/project.godot"
if [[ ${WOE_ORIGINAL_ASSETS:-0} != 1 ]]; then
  echo "Preparing full-resolution textures and stereo music"
  sed -i -e 's|^compress/mode=0$|compress/mode=1|' \
    -e 's|^compress/lossy_quality=.*|compress/lossy_quality=0.95|' "$project"/assets/art/*.png.import
  # The 13 long menu and skirmish arrangements are the only large recordings.
  # Keep the sample rate, stereo channels and Godot loop metadata for each pair.
  for track in "$project"/assets/audio/*.ogg; do
    if (( $(stat -c %s "$track") > 1048576 )); then
      ffmpeg -nostdin -loglevel error -i "$track" -map_metadata -1 -c:a libvorbis -q:a 2 "$scratch/music.ogg"
      mv "$scratch/music.ogg" "$track"
    fi
  done
fi

WOE_REQUIRE_NATIVE=1 bash "$project/tools/test.sh"

cat > "$scratch/notices/START-HERE.txt" <<EOF
World on Edge $version

Extract the whole archive before launching the game.

Linux x86-64: Run ./WorldOnEdge.x86_64.
Windows x86-64: Run WorldOnEdge.exe and keep its .pck beside it.
macOS: Use arm64 on Apple Silicon, x86_64 on Intel or universal on either.
Open World on Edge.app.
The macOS app uses an ad-hoc signature and has no notarization.

Choose Skirmish, then Start Skirmish. Press D to deploy and build a power plant.
Click the completed building in the sidebar, then click a green footprint to place it.
In Classic RTS, left-click to select, move or interact. Right-click clears selection.
In Modern, right-click to move or interact. Middle-drag to pan in either mode.
Build barracks and press A to use the special ability below the minimap.
Press Esc to pause. Choose Save or Save & Exit in a solo game. Resume from the main menu.
In solo play, Tab pauses for orders. Backspace undoes, Esc cancels, Tab or Enter executes.
In a replay, use [ and ] for battles, F to follow, F8 to hide the HUD and +/- for speed.
Skirmish and campaign saves are separate. See Settings for controls and audio levels.
EOF

echo "Exporting Linux x86-64"
linux_folder="$scratch/linux/World-on-Edge"
mkdir -p "$linux_folder"
cp "$scratch/notices/"* "$linux_folder/"
linux_bin="$linux_folder/WorldOnEdge.x86_64"
run_checked "$godot_bin" --headless --path "$project" --export-release "Linux x86_64" "$linux_bin"
test -x "$linux_bin"
test -s "$linux_folder/libfront.so"
run_checked env XDG_DATA_HOME="$scratch/smoke-data" "$linux_bin" --headless --quit-after 5
tar -czf "$scratch/packages/$prefix-linux-x86_64.tar.gz" -C "$scratch/linux" World-on-Edge

echo "Exporting Windows x86-64"
windows_folder="$scratch/windows/World-on-Edge"
mkdir -p "$windows_folder"
cp "$scratch/notices/"* "$windows_folder/"
windows_bin="$windows_folder/WorldOnEdge.exe"
windows_data="$windows_folder/WorldOnEdge.pck"
run_checked "$godot_bin" --headless --path "$project" --export-release "Windows x86_64" "$windows_bin"
test -s "$windows_bin"
test -s "$windows_data"
test -s "$windows_folder/front.dll"
(cd "$scratch/windows" && zip -qr "$scratch/packages/$prefix-windows-x86_64.zip" World-on-Edge)

echo "Exporting macOS Universal"
mac_folder="$scratch/macos/World-on-Edge"
mkdir -p "$mac_folder"
cp "$scratch/notices/"* "$mac_folder/"
mac_app="$mac_folder/World on Edge.app"
run_checked "$godot_bin" --headless --path "$project" --export-release "macOS Universal" "$mac_app"
test -s "$mac_app/Contents/Info.plist"
test -s "$mac_app/Contents/Frameworks/libfront.dylib"
test -s "$mac_app/Contents/_CodeSignature/CodeResources"
(cd "$scratch/macos" && zip -qry "$scratch/packages/$prefix-macos-universal.zip" World-on-Edge)

# Export and ad-hoc sign each architecture separately. Thinning a signed
# application afterwards would invalidate its signature. Work on a private
# copy of the template, leaving both installed and cached engines alone.
lipo=$(command -v llvm-lipo || command -v llvm-lipo-18 || command -v lipo)
unzip -q "$runtime/macos.zip" -d "$scratch/template"
engine="$scratch/template/macos_template.app/Contents/MacOS/godot_macos_release"
for arch in arm64 x86_64; do
  "$lipo" "$engine.universal" -thin "$arch" -output "$engine.$arch"
  chmod +x "$engine.$arch"
done
rm -f "$engine.universal" "$scratch/template/macos_template.app/Contents/MacOS/godot_macos_debug.universal"
(cd "$scratch/template" && zip -0qry "$scratch/split.zip" macos_template.app)
ln -sfn "$scratch/split.zip" "$runtime/macos.zip"
cp "$project/export_presets.cfg" "$scratch/universal.cfg"
for arch in arm64 x86_64; do
  cp "$scratch/universal.cfg" "$project/export_presets.cfg"
  echo "Exporting macOS $arch"
  folder="$scratch/mac-$arch/World-on-Edge"
  mkdir -p "$folder"
  cp "$scratch/notices/"* "$folder/"
  "$lipo" "$scratch/native/libfront.dylib" -thin "$arch" -output "$project/game/native/libfront.dylib"
  sed -i 's/^binary_format\/architecture="universal"$/binary_format\/architecture="'"$arch"'"/' "$project/export_presets.cfg"
  app="$folder/World on Edge.app"
  run_checked "$godot_bin" --headless --path "$project" --export-release "macOS Universal" "$app"
  test "$("$lipo" -archs "$app/Contents/MacOS/World on Edge" | xargs)" = "$arch"
  test "$("$lipo" -archs "$app/Contents/Frameworks/libfront.dylib" | xargs)" = "$arch"
  test -s "$app/Contents/_CodeSignature/CodeResources"
  (cd "$scratch/mac-$arch" && zip -qry "$scratch/packages/$prefix-macos-$arch.zip" World-on-Edge)
done
(
  cd "$scratch/packages"
  sha256sum "$prefix-"* > SHA256SUMS.txt
  cp -- "$prefix-"* SHA256SUMS.txt "$destination/"
)
printf 'Built %s in %s\n' "$version" "$destination"
