#!/usr/bin/env bash
set -euo pipefail

ROOT=~/games/opencol

WORKING="$ROOT/build"
SDL_PREFIX="$ROOT/sdl3"
SDL_VERSION="release-3.2.28"
JOBS="$(nproc)"

[[ -d "$WORKING" ]] && {
    echo already exists.
    exit 1
}

mkdir -p "$ROOT" "$SDL_PREFIX"

# This is so that CMake doesn't use our ninja when it is testing
# compilations.
export PATH="/usr/bin:$PATH"

# Install system dependencies.
# sudo apt-get update
# sudo apt-get install -y \
#     build-essential \
#     cmake \
#     ninja-build \
#     git \
#     pkg-config \
#     python3 \
#     libasound2-dev \
#     libpulse-dev \
#     libx11-dev \
#     libxext-dev \
#     libxrandr-dev \
#     libxcursor-dev \
#     libxi-dev \
#     libxfixes-dev \
#     libxss-dev \
#     libxtst-dev \
#     libwayland-dev \
#     libwayland-bin \
#     libxkbcommon-dev \
#     wayland-protocols \
#     libdrm-dev \
#     libgbm-dev \
#     libgl1-mesa-dev \
#     libegl1-mesa-dev \
#     libdbus-1-dev \
#     libudev-dev

# Clone SDL3.
if [[ ! -d "$WORKING/SDL" ]]; then
    git clone --depth 1 --branch "$SDL_VERSION" \
        https://github.com/libsdl-org/SDL.git \
        "$WORKING/SDL"
fi

# Configure SDL3.
cmake -S "$WORKING/SDL" -B "$WORKING/SDL/build" -G Ninja \
    -DCMAKE_BUILD_TYPE=Release \
    -DCMAKE_INSTALL_PREFIX="$SDL_PREFIX" \
    -DCMAKE_EXPORT_COMPILE_COMMANDS=ON \
    -DSDL_SHARED=OFF \
    -DSDL_STATIC=ON \
    -DSDL_TEST_LIBRARY=OFF \
    -DSDL_TESTS=OFF \
    -DSDL_INSTALL=ON

# Build and install SDL3.
cmake --build "$WORKING/SDL/build" -j "$JOBS"
cmake --install "$WORKING/SDL/build"

# Locate the installed SDL3 CMake package.
SDL_CONFIG="$(find "$SDL_PREFIX" \
    -name SDL3Config.cmake -print -quit)"

if [[ -z "$SDL_CONFIG" ]]; then
    echo "ERROR: SDL3 installation failed."
    exit 1
fi

SDL_DIR="$(dirname "$SDL_CONFIG")"

echo "SDL3 package found at: $SDL_DIR"

# Clone OpenCol.
if [[ ! -d "$HOME/dev/opencol" ]]; then
    # This one is just for reading source code.
    git clone https://github.com/OpenCol/OpenCol.git \
        "$HOME/dev/opencol"
fi

if [[ ! -d "$WORKING/opencol" ]]; then
    # This one is for the build.
    git clone https://github.com/OpenCol/OpenCol.git \
        "$WORKING/opencol"
fi

# Remove compiler flag unsupported by GCC 11.
sed -i 's/ -ftrivial-auto-var-init=zero//g' \
    "$WORKING/opencol/CMakeLists.txt"

# Configure OpenCol.
cmake -S "$WORKING/opencol" -B "$WORKING/opencol/build" -G Ninja \
    -DCMAKE_MAKE_PROGRAM=/usr/bin/ninja \
    -DCMAKE_BUILD_TYPE=Release \
    -DCMAKE_EXPORT_COMPILE_COMMANDS=ON \
    -DSDL3_DIR="$SDL_DIR" \
    -DOPENCOL_STATIC_SDL=ON

# Build the graphical executable.
cmake --build "$WORKING/opencol/build" \
    --target opencol -j "$JOBS"

# Verify the executable exists.
EXE="$WORKING/opencol/build/opencol"

if [[ ! -x "$EXE" ]]; then
    echo "ERROR: Graphical executable not found."
    exit 1
fi

RUN_SH="$ROOT/run.sh"

echo "$EXE --game $HOME/games/colonization/data/MPS/COLONIZE" >"$RUN_SH"
chmod u+x "$RUN_SH"

cc_json=~/dev/opencol/compile_commands.json
cp "$ROOT/build/opencol/build/compile_commands.json" "$cc_json"
sed -i -r 's|games/opencol/build/opencol|dev/opencol|g' "$cc_json"
sed -i -r 's| -fno-aggressive-loop-optimizations||g' "$cc_json"

dot_clangd='
Diagnostics:
  UnusedIncludes: None
'
echo "$dot_clangd" >~/dev/opencol/.clangd

echo
echo "========================================"
echo "OpenCol built successfully."
echo "========================================"
echo
echo "Run with:"
echo "run $RUN_SH"