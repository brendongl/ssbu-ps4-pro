#!/usr/bin/env bash
# One command from your own dump to an installable PS4 package, on Ubuntu 24.04 (WSL 2 on Windows, or a Linux PC).
# On Windows, double-click "Build SSBU for PS4.bat" instead: it sets WSL up and runs this.
#
#   builder/build.sh --game <folder> --keys <folder> --firmware <folder>
#
#   --game      your dump: the base game (.xci or .nsp), the update and any DLC you own, in one folder
#   --keys      the folder with your prod.keys and title.keys
#   --firmware  your Switch firmware dump (the six system fonts are read from it), or
#   --fonts     a folder that already holds the six .bfttf fonts
#   --work      where everything is built (default ~/ssbu-ps4-work; ~150 GB, no spaces in the path)
#   --version   the package's version, XX.YY (default: this release's)
#   --jobs      compile jobs (default: from the cores and memory of this PC)
#   --from <stage> / --only <stage>   start again at a stage, or run just one
#   --list      the stages
#
# It stops at the first error; run the same command again and it carries on from the stage that failed. Logs are in
# <work>/logs. Nothing of your game leaves the PC: no part of the dump, keys or build is uploaded anywhere.
# What comes out (<work>/out): SSBU-vXX.YY.pkg and data/SSBU. Both hold code and data from YOUR copy of the game:
# they are for your own console only. Never share them.
set -euo pipefail
REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)"
# shellcheck disable=SC1091
source "$REPO/builder/versions.env"

STAGES=(deps fetch mesa seed libs game eboot shaders stage)
GAME="" KEYS="" FIRMWARE="" FONTS="" WORK="${SSBU_WORK:-$HOME/ssbu-ps4-work}" VERSION="$SSBU_PS4PRO_VERSION"
JOBS="" FROM="" ONLY=""
while [ $# -gt 0 ]; do
    case "$1" in
        --game) GAME="$2"; shift 2 ;;
        --keys) KEYS="$2"; shift 2 ;;
        --firmware) FIRMWARE="$2"; shift 2 ;;
        --fonts) FONTS="$2"; shift 2 ;;
        --work) WORK="$2"; shift 2 ;;
        --version) VERSION="$2"; shift 2 ;;
        --jobs) JOBS="$2"; shift 2 ;;
        --from) FROM="$2"; shift 2 ;;
        --only) ONLY="$2"; shift 2 ;;
        --list) printf '%s\n' "${STAGES[@]}"; exit 0 ;;
        -h|--help) sed -n '2,21p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
        *) echo "unknown option: $1 (--help)" >&2; exit 2 ;;
    esac
done
die() { echo "ERROR: $*" >&2; exit 1; }
say() { printf '\n== %s\n' "$*"; }

[ "$(uname -s)" = Linux ] || die "this runs on Linux (on Windows: Build SSBU for PS4.bat, which uses WSL 2)"
[ "$(uname -m)" = x86_64 ] || die "an x86-64 PC is needed"
case "$WORK" in *" "*) die "--work must not have a space in its path: $WORK" ;; esac
case "$WORK" in /mnt/[a-z]/*) die "--work is on a Windows drive ($WORK): put it inside WSL (the default ~/ssbu-ps4-work), builds there are several times faster and need hard links" ;; esac
[[ "$VERSION" =~ ^[0-9]{2}\.[0-9]{2}$ ]] || die "--version is XX.YY, e.g. 01.06"
mkdir -p "$WORK/logs" "$WORK/.done" "$WORK/out"
WORK="$(cd "$WORK" && pwd -P)"
BH="$WORK/home"            # the build scripts' HOME: they keep their trees in ~/ssbu-build and ~/ps4kit-build
P="$BH/ssbu-build"
W="$P/src/windowsmash"
mkdir -p "$BH/dl"

if [ -z "$JOBS" ]; then
    cores="$(nproc)"
    mem_gb=$(( $(awk '/MemTotal/{print $2}' /proc/meminfo) / 1048576 ))
    by_mem=$(( mem_gb * 10 / 22 ))                 # ~2.2 GB a compile job (the recompiled game's largest files)
    JOBS=$(( cores < by_mem ? cores : by_mem )); [ "$JOBS" -ge 1 ] || JOBS=1
fi

abs() { [ -n "$1" ] && (cd "$1" 2>/dev/null && pwd -P) || true; }
GAME="$(abs "$GAME")"; KEYS="$(abs "$KEYS")"; FIRMWARE="$(abs "$FIRMWARE")"; FONTS="$(abs "$FONTS")"

fetch() {   # fetch <url> <sha256> <file>: downloaded once, checked every time
    local url="$1" sha="$2" out="$3"
    if [ ! -f "$out" ]; then curl -fL --retry 3 -sS -o "$out.part" "$url"; mv "$out.part" "$out"; fi
    echo "$sha  $out" | sha256sum -c --quiet - || die "$out does not have the expected SHA-256 (delete it and run again)"
}
clone_at() {   # clone_at <url> <dir> <commit or tag>
    local url="$1" dir="$2" rev="$3"
    [ -d "$dir/.git" ] || git clone -q "$url" "$dir"
    git -C "$dir" checkout -q --detach "$rev"
}
as_root() { if [ "$(id -u)" = 0 ]; then "$@"; else sudo "$@"; fi; }

# ---------------------------------------------------------------------------------------------------------------
stage_deps() {   # the compilers and tools (asks for your password: apt and /opt/pacbrew)
    command -v git >/dev/null || as_root apt-get install -y -qq git
    clone_at "$SMW_URL" "$BH/smw" "$SMW_REV"
    as_root bash "$BH/smw/scripts/install-build-deps.sh"
    as_root env DEBIAN_FRONTEND=noninteractive apt-get install -y -qq lld-21 llvm-21 meson glslang-tools pkg-config \
        bison flex zlib1g-dev libexpat1-dev libsdl2-dev libopus-dev libvpx-dev python3-pip unzip rsync file >/dev/null
    for t in clang-21 clang++-21 ld.lld-21 llvm-ar-21 cmake ninja meson glslangValidator python3 curl; do
        command -v "$t" >/dev/null || die "missing after the install: $t"
    done
    [ -x /opt/pacbrew/ps4/openorbis/bin/create-fself ] || die "PacBrew's OpenOrbis is not in /opt/pacbrew"
}

stage_fetch() {   # the sources, each at its pinned version, with this port's patches applied
    clone_at "$PS4KIT_URL" "$BH/ps4-kit" "$PS4KIT_REV"
    fetch "$SDK_URL" "$SDK_SHA256" "$BH/dl/SMW-PS4-SDK-1.tar.xz"
    [ -d "$BH/dl/sdk/smw-ps4-sdk/sysroot" ] || { mkdir -p "$BH/dl/sdk" && tar -xJf "$BH/dl/SMW-PS4-SDK-1.tar.xz" -C "$BH/dl/sdk"; }
    [ -d "$BH/dl/sdk/smw-ps4-sdk/sysroot" ] || die "the SDK archive has no smw-ps4-sdk/sysroot"

    mkdir -p "$P/src" "$P/build" "$P/out" "$P/logs" "$P/oelf" "$P/third_party" "$P/tools" "$P/keys" "$P/host-tools/bin"
    if [ ! -d "$W/.git" ]; then
        git clone -q "$WINDOWSMASH_URL" "$W"
        git -C "$W" checkout -q -b ps4 "$WINDOWSMASH_REV"
        git -C "$W" apply "$REPO/patches/windowsmash-ps4.patch"
    fi
    if [ ! -d "$P/src/dxvk/.git" ]; then
        git clone -q --recursive -b "$DXVK_TAG" "$DXVK_URL" "$P/src/dxvk"
        git -C "$P/src/dxvk" checkout -q -b ps4
        git -C "$P/src/dxvk" apply "$REPO/patches/dxvk-ps4.patch"
    fi
    [ -d "$P/third_party/Vulkan-Headers-1.4.357" ] ||
        git clone -q --depth 1 --branch "$VULKAN_HEADERS_TAG" "$VULKAN_HEADERS_URL" "$P/third_party/Vulkan-Headers-1.4.357"

    # what WindowSmash's Linux installer fetches for its shader compiler (vkd3d) and the D3D headers
    local T="$W/deps/linux-toolchain" D="$BH/dl"
    mkdir -p "$T/src" "$T/dxvk-headers/include/native/directx"
    fetch "$DXVK_SRC_URL" "$DXVK_SRC_SHA256" "$D/dxvk-3.1.1-src.tar.gz"
    fetch "$DXHEADERS_URL" "$DXHEADERS_SHA256" "$D/mingw-directx-headers-9df86f2.tar.gz"
    fetch "$VKD3D_URL" "$VKD3D_SHA256" "$D/vkd3d-2.1.tar.xz"
    fetch "$SPIRV_HEADERS_URL" "$SPIRV_HEADERS_SHA256" "$D/SPIRV-Headers-vulkan-sdk-1.4.363.0.tar.gz"
    tar -xzf "$D/dxvk-3.1.1-src.tar.gz" -C "$T/dxvk-headers/include/native" --strip-components=3 dxvk-3.1.1/include/native/
    tar -xzf "$D/mingw-directx-headers-9df86f2.tar.gz" -C "$T/dxvk-headers/include/native/directx" --strip-components=1
    [ -d "$T/src/vkd3d-2.1" ] || tar -xJf "$D/vkd3d-2.1.tar.xz" -C "$T/src"
    [ -d "$T/src/SPIRV-Headers-vulkan-sdk-1.4.363.0" ] || tar -xzf "$D/SPIRV-Headers-vulkan-sdk-1.4.363.0.tar.gz" -C "$T/src"
    ln -sfn "$T/src/vkd3d-2.1" "$P/src/vkd3d-2.1"
    ln -sfn "$T/src/SPIRV-Headers-vulkan-sdk-1.4.363.0" "$P/src/SPIRV-Headers-vulkan-sdk-1.4.363.0"

    # Mesa: the tag, ps4-kit's PS4 series as commits, this port's two changes on top (uncommitted: the cache's
    # identity is the hash of ps4-kit's series alone)
    local M="$BH/ps4kit-build/src/mesa"
    if [ ! -d "$M/.git" ]; then
        mkdir -p "$BH/ps4kit-build/src"
        git clone -q --depth 1 --branch "$MESA_TAG" "$MESA_URL" "$M"
        git -C "$M" checkout -q -b ps4-kit
        git -C "$M" -c user.name=ps4-kit -c user.email=ps4-kit@localhost am -q "$BH"/ps4-kit/gpu/mesa-patches/*.patch
        git -C "$M" apply "$REPO/patches/mesa-ps4pro.patch"
    fi
}

stage_mesa() {   # RADV for the PS4 (static libraries the eboot links)
    SEED_SYSROOT="$BH/dl/sdk/smw-ps4-sdk/sysroot" bash "$BH/ps4-kit/scripts/seed-build-tree.sh" >/dev/null
    bash "$BH/ps4-kit/gpu/build-mesa.sh"
    local id; id="$(cat "$BH/ps4kit-build/build/mesa/.ps4kit-build-id")"
    [ "$id" = "$MESA_BUILD_ID" ] || die "Mesa's build id is $id, not $MESA_BUILD_ID: ps4-kit's patch series is not the pinned one"
    [ "$(sed -n 's/^BUILD_ID=\([0-9a-f]*\).*/\1/p' "$REPO/scripts/build-mesa.sh")" = "$MESA_BUILD_ID" ] ||
        die "scripts/build-mesa.sh names another Mesa build id than builder/versions.env"
}

stage_seed() {   # ~/ssbu-build as the port's scripts expect it
    [ -d "$P/sysroot" ] || cp -a "$BH/dl/sdk/smw-ps4-sdk/sysroot" "$P/sysroot"
    PSB="$P" bash "$REPO/toolchain/ssbu-overlay.sh" >/dev/null
    [ -e "$BH/ssbu" ] || ln -s "$REPO" "$BH/ssbu"                       # (a space-free path to this repository)
    ln -sfn "$BH/ps4kit-build/build/mesa" "$P/build/mesa-cache"
    ln -sfn "$BH/ps4kit-build/src/mesa" "$P/src/mesa"
    mkdir -p "$BH/cemups4-build"; ln -sfn "$BH/ps4kit-build/mesa-venv" "$BH/cemups4-build/mesa-venv"
    ln -sf "$(command -v glslangValidator)" "$P/host-tools/bin/glslangValidator"
    ln -sf "$(command -v glslang || command -v glslangValidator)" "$P/host-tools/bin/glslang"
    [ -x "$P/venv/bin/python" ] || python3 -m venv "$P/venv"
    "$P/venv/bin/pip" install -q -r "$W/requirements.txt" pillow meson
    printf '# DXVK options for the SSBU PS4 port (https://github.com/doitsujin/dxvk/blob/master/dxvk.conf)\ndxvk.numCompilerThreads = 2\n' \
        > "$P/console-dxvk.conf"
    mkdir -p "$P/shaderpack"; cp "$P/console-dxvk.conf" "$P/shaderpack/console-dxvk.conf"
}

stage_libs() {   # DXVK for the PS4, and the PC copies of RADV and DXVK that compile the shader pack
    local LD="$P/host-libdrm"
    if [ ! -f "$LD/lib/x86_64-linux-gnu/pkgconfig/libdrm_amdgpu.pc" ]; then
        "$BH/ps4kit-build/mesa-venv/bin/meson" setup "$P/build/libdrm-host" "$BH/ps4kit-build/src/libdrm" --prefix="$LD" \
            --libdir=lib/x86_64-linux-gnu -Dbuildtype=release -Damdgpu=enabled -Dintel=disabled -Dradeon=disabled \
            -Dnouveau=disabled -Dvmwgfx=disabled -Dtests=false -Dman-pages=disabled -Dcairo-tests=disabled \
            -Dvalgrind=disabled >/dev/null
        ninja -C "$P/build/libdrm-host" install >/dev/null
    fi
    HOST_LIBDRM="$LD" bash "$BH/ssbu/scripts/build-mesa-host.sh"
    bash "$BH/ssbu/scripts/build-dxvk.sh" | tail -3
    bash "$BH/ssbu/scripts/build-dxvk-host.sh" | tail -3
}

stage_game() {   # your dump: decrypted, the update applied, then recompiled to C (about 6 GB)
    [ -n "$GAME" ] || die "--game <folder with your dump> is needed"
    [ -f "$KEYS/prod.keys" ] && [ -f "$KEYS/title.keys" ] || die "--keys <folder> must hold prod.keys and title.keys"
    install -m 600 "$KEYS/prod.keys" "$KEYS/title.keys" "$P/keys/"
    cd "$W"
    if [ -n "$FONTS" ]; then
        mkdir -p "$P/fonts"; cp "$FONTS"/*.bfttf "$P/fonts/"
    elif [ -n "$FIRMWARE" ]; then
        "$P/venv/bin/python" - "$FIRMWARE" "$P/keys" <<'EOF'
import sys
sys.path.insert(0, "tools")
import build_game as B
if B.missing_fonts(B.FONTS):
    B.extract_fonts(sys.argv[1], sys.argv[2])
missing = B.missing_fonts(B.FONTS)
if missing:
    sys.exit(f"the firmware folder did not give these fonts: {missing}")
print("fonts: the six system fonts, from your firmware")
EOF
    else
        die "--firmware <your firmware dump> or --fonts <folder with the six .bfttf fonts> is needed"
    fi
    "$P/venv/bin/python" "$BH/ssbu/scripts/prepare-game.py" --game "$GAME" --keys "$P/keys" --fonts "$P/fonts"
    "$P/venv/bin/python" tools/recomp.py all dump/exefs --out build --generate-only
}

stage_eboot() {   # the long one: the recompiled game compiled for the PS4, linked and packaged
    cd "$BH/ssbu"
    SSBU_VERSION="$VERSION" SSBU_JOBS="$JOBS" bash scripts/build-ssbu.sh
    cp -f "$BH/ssbu/out/SSBU-v$VERSION.pkg" "$WORK/out/"
}

stage_shaders() {   # every shader of the game, compiled on the PC into the caches the console reads
    cd "$W"
    "$P/venv/bin/python" tools/shader_aot.py --jobs "$JOBS"
    mkdir -p "$P/shaderpack/stage/dump"
    python3 "$BH/ssbu/scripts/pack-shadercache.py" "$P/shaderpack/stage/dump/shadercache.pak" "$W/dump/shadercache"
    cd "$BH/ssbu"
    SHADERPACK_THREADS="$JOBS" bash scripts/build-shaderpack.sh | tail -8
}

stage_stage() {   # <work>/out/data/SSBU: what goes to /data/SSBU on the console (hard links, no copies)
    local OUT="$WORK/out/data/SSBU" SP="$P/shaderpack"
    bash "$BH/ssbu/scripts/stage-data.sh" "$OUT"
    ln -f "$SP/stage/dump/shadercache.pak" "$OUT/dump/shadercache.pak" 2>/dev/null || cp -f "$SP/stage/dump/shadercache.pak" "$OUT/dump/"
    # RADV's pack: next to the cache's own files, under the names the port reads (ps4/ssbu_port.cpp)
    local foz; foz="$(find "$SP/out/mesa/mesa_shader_cache_sf" -name foz_cache.foz | head -1)"
    [ -n "$foz" ] || die "no RADV shader pack in $SP/out/mesa"
    local rel; rel="$(dirname "${foz#"$SP/out/"}")"
    mkdir -p "$OUT/$rel" "$OUT/dxvk"
    cp -f "$foz" "$OUT/$rel/ssbu_pack.foz"
    cp -f "$(dirname "$foz")/foz_cache_idx.foz" "$OUT/$rel/ssbu_pack_idx.foz"
    # DXVK's cache: named after the console's /eboot.bin
    cp -f "$SP"/out/dxvk/*.dxvk.bin "$OUT/dxvk/cdc70b6c9a46842e.dxvk.bin"
    cp -f "$SP"/out/dxvk/*.dxvk.lut "$OUT/dxvk/cdc70b6c9a46842e.dxvk.lut"
    # the settings this release was measured with (README: Settings)
    cp -f "$REPO/builder/console/env.txt" "$REPO/builder/console/knobs.txt" "$OUT/"
    du -sh "$OUT" | sed 's/^/data: /'
    ls -la "$WORK/out/"*.pkg
}
# ---------------------------------------------------------------------------------------------------------------

known=0; for s in "${STAGES[@]}"; do [ "$s" = "${ONLY:-$s}" ] && [ "$s" = "${FROM:-$s}" ] && known=1; done
[ "$known" = 1 ] || die "no such stage (--list)"
if [ -n "$FROM" ]; then   # from a stage on: it and every later one again
    drop=0; for s in "${STAGES[@]}"; do [ "$s" = "$FROM" ] && drop=1; [ "$drop" = 1 ] && rm -f "$WORK/.done/$s"; done
fi
[ -n "$ONLY" ] && rm -f "$WORK/.done/$ONLY"

free_gb=$(( $(df -Pk "$WORK" | awk 'NR==2{print $4}') / 1048576 ))
echo "SSBU for PS4 Pro, builder for v$VERSION"
echo "  work folder $WORK (${free_gb} GB free), $JOBS compile jobs, $(nproc) cores"
[ -f "$WORK/.done/eboot" ] || [ "$free_gb" -ge 120 ] || echo "  WARNING: less than 120 GB free: the build may run out of space"

export PATH="$P/venv/bin:$PATH"
T0=$SECONDS
for s in "${STAGES[@]}"; do
    [ -n "$ONLY" ] && [ "$s" != "$ONLY" ] && continue
    if [ -f "$WORK/.done/$s" ]; then echo "== $s: done before"; continue; fi
    say "$s  (log: $WORK/logs/$s.log)"
    t=$SECONDS
    if [ "$s" = deps ]; then
        ( stage_deps ) 2>&1 | tee "$WORK/logs/$s.log"
    else
        ( export HOME="$BH"; "stage_$s" ) 2>&1 | tee "$WORK/logs/$s.log"
    fi
    touch "$WORK/.done/$s"
    echo "== $s: $(( (SECONDS - t) / 60 )) min"
done
[ -n "$ONLY" ] && exit 0
cat <<EOF

Done in $(( (SECONDS - T0) / 60 )) min. In $WORK/out:
  SSBU-v$VERSION.pkg     copy to /data/pkg on the PS4, install with GoldHEN's Package Installer
  data/SSBU/             copy its contents to /data/SSBU on the PS4 (FTP, port 2121)
Or let the builder send both:  builder/upload.sh --host <your PS4's address>
Both are made from YOUR copy of the game. They are for your own console only: never share them.
EOF
