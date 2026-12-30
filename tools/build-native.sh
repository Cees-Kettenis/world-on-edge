#!/usr/bin/env bash
# Build the same GDExtension for all desktop releases on a Linux host.
# A checkout can also run the portable GDScript path without any compiler.
set -euo pipefail
root=$(cd "$(dirname "$0")/.." && pwd)
cache="$root/build/native"
out=${1:-$root/game/native}
mkdir -p "$cache" "$out"
out=$(cd "$out" && pwd)
touch "$cache/.gdignore"
cd "$cache"
if [[ ! -e cpp-4.5.tar.gz ]]; then
  curl -fsSL --retry 3 https://codeload.github.com/godotengine/godot-cpp/tar.gz/refs/tags/godot-4.5-stable -o cpp-4.5.tar.gz
fi
echo 'ac78539c0042554c494ea419549d2de88758d448721aeb0e5d41129aa87e339c  cpp-4.5.tar.gz' | sha256sum -c -
if [[ ! -x env/bin/python ]]; then python3 -m venv env; fi
if ! env/bin/python -c 'import ziglang' 2>/dev/null; then
  env/bin/python -m pip install --disable-pip-version-check ziglang==0.14.1
fi
zig=$(realpath env/lib/python*/site-packages/ziglang/zig)
export ZIG_GLOBAL_CACHE_DIR="$cache/zig"
mkdir -p cpp
tar xzf cpp-4.5.tar.gz --strip-components=1 -C cpp
cd cpp
python3 build_profile.py "$root/native/profile.json" gdextension/extension_api.json api.json
python3 -c 'from binding_generator import generate_bindings; generate_bindings("api.json", False)'
# godot-cpp has a small, fixed list of sources with this class profile. Compile
# them together so its template headers are parsed once per architecture.
find src gen/src -name '*.cpp' | LC_ALL=C sort | sed 's/^/#include "/; s/$/"/' > all.cpp
flags=(-std=c++17 -Os -DNDEBUG -fno-exceptions -ffp-contract=off -fvisibility=hidden -I. -Iinclude -Igen/include -Igdextension)
build() {
  local target=$1 file=$2
  shift 2
  "$zig" c++ -target "$target" "${flags[@]}" "$@" -shared -s all.cpp "$root/native/front.cpp" -o "$file"
}
# Drop unused godot-cpp methods and their host-specific libm imports.
g++ "${flags[@]}" -fno-math-errno -ffunction-sections -fdata-sections -fvisibility-inlines-hidden \
  -Wl,--gc-sections -fPIC -shared -s all.cpp "$root/native/front.cpp" -o "$out/libfront.so"
build x86_64-windows-gnu front.dll
cp front.dll "$out/"
# Reserve load-command space for the exporter's ad-hoc code signature.
build aarch64-macos.12.0 arm64.dylib -Wl,-headerpad,1000
build x86_64-macos.12.0 intel.dylib -Wl,-headerpad,1000
lipo=$(command -v llvm-lipo || command -v llvm-lipo-18 || command -v lipo)
"$lipo" -create arm64.dylib intel.dylib -output "$out/libfront.dylib"
cp "$root/native/front.gdextension"{,.uid} "$out"
cp LICENSE.md "$out/godot-cpp-LICENSE.txt"
cp "$(dirname "$zig")/lib/libcxx/LICENSE.TXT" "$out/libcxx-LICENSE.txt"
