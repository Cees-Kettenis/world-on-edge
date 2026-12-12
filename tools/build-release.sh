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
version="$project_version-alpha"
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

echo "Importing assets and testing skirmish rules and AI matches"
run_checked "$godot_bin" --headless --path "$project" --import
run_checked "$godot_bin" --headless --path "$project" --script tests/rules.gd
run_checked env XDG_DATA_HOME="$scratch/test-data" \
  "$godot_bin" --headless --path "$project" --script tests/duel.gd

cat > "$scratch/notices/START-HERE.txt" <<EOF
World on Edge $version

Extract the whole archive before launching the game.

Linux x86-64: Run ./WorldOnEdge.x86_64.
Windows x86-64: Run WorldOnEdge.exe and keep its .pck beside it.
macOS: Open World on Edge.app on Intel or Apple Silicon.
The macOS alpha uses an ad-hoc signature and has no notarization.

Choose Skirmish, then Start Skirmish. Press D to deploy and build a power plant.
Click the completed building in the sidebar, then click a green footprint to place it.
Left-click to select, right-click to move or interact. Middle-drag to pan.
Build barracks and press A to use the special ability below the minimap.
Press Esc to pause. See Settings on the main menu for controls and audio levels.
EOF

echo "Exporting Linux x86-64"
linux_folder="$scratch/linux/World-on-Edge"
mkdir -p "$linux_folder"
cp "$scratch/notices/"* "$linux_folder/"
linux_bin="$linux_folder/WorldOnEdge.x86_64"
run_checked "$godot_bin" --headless --path "$project" --export-release "Linux x86_64" "$linux_bin"
test -x "$linux_bin"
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
(cd "$scratch/windows" && zip -qr "$scratch/packages/$prefix-windows-x86_64.zip" World-on-Edge)

echo "Exporting macOS Universal"
mac_folder="$scratch/macos/World-on-Edge"
mkdir -p "$mac_folder"
cp "$scratch/notices/"* "$mac_folder/"
mac_app="$mac_folder/World on Edge.app"
run_checked "$godot_bin" --headless --path "$project" --export-release "macOS Universal" "$mac_app"
test -s "$mac_app/Contents/Info.plist"
(cd "$scratch/macos" && zip -qry "$scratch/packages/$prefix-macos-universal.zip" World-on-Edge)

(
  cd "$scratch/packages"
  sha256sum "$prefix-"* > SHA256SUMS.txt
  cp -- "$prefix-"* SHA256SUMS.txt "$destination/"
)
printf 'Built %s in %s\n' "$version" "$destination"
