#!/usr/bin/env bash
# Compile once per platform. The release script reuses the versioned binaries.
set -euo pipefail
project=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
version=4.7.2
output="$project/build/templates/$version.stable"
case ${1:-} in
  linux|windows|macos) target=$1 ;;
  *) echo "Usage: bash tools/build-template.sh linux|windows|macos" >&2; exit 2 ;;
esac
mkdir -p "$output"
scratch=$(mktemp -d "$project/build/engine.XXXXXXXX")
trap 'rm -rf -- "$scratch"' EXIT
cd "$scratch"
touch .gdignore

fetch() {
  curl --fail --silent --show-error --location --retry 4 "$1" -o "$2"
  printf '%s  %s\n' "$3" "$2" | shasum -a 256 -c -
}

fetch "https://codeload.github.com/godotengine/godot/tar.gz/refs/tags/$version-stable" source.tar.gz \
  e954996374cbd1cb5d72e0e3781cc537408e6ce73b010b12c6c2f308a820690a
tar -xzf source.tar.gz
cd "godot-$version-stable"

# World on Edge uses AStarGrid2D and its own combat simulation, not the
# physics or navigation servers. Keep the 3D renderer, shaders, fonts and LAN.
build() {
  scons -j"${JOBS:-4}" target=template_release optimize=size debug_symbols=no lto=none \
    scu_build=yes scu_limit=12 accesskit=no disable_xr=yes \
    disable_physics_2d=yes disable_physics_3d=yes disable_navigation_2d=yes disable_navigation_3d=yes \
    modules_enabled_by_default=no module_gdscript_enabled=yes module_glslang_enabled=yes \
    module_noise_enabled=yes module_webp_enabled=yes module_freetype_enabled=yes \
    module_text_server_adv_enabled=yes module_ogg_enabled=yes module_vorbis_enabled=yes \
    module_mbedtls_enabled=yes "$@"
}

case $target in
  linux)
    build platform=linuxbsd arch=x86_64 use_llvm=yes
    install -m755 bin/godot.linuxbsd.template_release.x86_64.llvm "$output/linux_release.x86_64"
    ;;
  windows)
    fetch https://github.com/mstorsjo/llvm-mingw/releases/download/20261215/llvm-mingw-20261215-ucrt-ubuntu-22.04-x86_64.tar.xz \
      ../mingw.tar.xz 7f4e94c4c3a22644d55d161c15c3c0cb4aae2373a83af87e460bb8c0af7058be
    mkdir ../mingw
    tar -xf ../mingw.tar.xz --strip-components=1 -C ../mingw
    export PATH="$scratch/mingw/bin:$PATH"
    build platform=windows arch=x86_64 use_mingw=yes use_llvm=yes mingw_prefix="$scratch/mingw" \
      angle=no d3d12=no winrt=no
    install -m644 bin/godot.windows.template_release.x86_64.llvm.exe "$output/windows_release_x86_64.exe"
    install -m644 bin/godot.windows.template_release.x86_64.llvm.console.exe "$output/windows_release_x86_64_console.exe"
    ;;
  macos)
    fetch https://github.com/KhronosGroup/MoltenVK/releases/download/v1.4.2/MoltenVK-macos.tar \
      ../molten.tar f95765a6229cb7b915990a2890ce12ebe36a730b021545d3d52ae69ce4c4024e
    tar -xf ../molten.tar -C ..
    for arch in x86_64 arm64; do
      build platform=macos arch="$arch" angle=no \
        vulkan_sdk_path="$scratch/MoltenVK/MoltenVK/static/MoltenVK.xcframework"
      # Remove local symbols before lipo. The exporter signs the finished
      # executable and the native library for each distribution separately.
      strip -S -x "bin/godot.macos.template_release.$arch"
    done
    folder=misc/dist/macos_template.app/Contents/MacOS
    mkdir -p "$folder"
    lipo -create bin/godot.macos.template_release.{x86_64,arm64} -output "$folder/godot_macos_release.universal"
    lipo -verify_arch x86_64 arm64 "$folder/godot_macos_release.universal"
    (cd misc/dist && zip -qry "$scratch/macos.zip" macos_template.app)
    cp ../MoltenVK/LICENSE "$output/MoltenVK-LICENSE.txt"
    mv ../macos.zip "$output/macos.zip"
    ;;
esac
