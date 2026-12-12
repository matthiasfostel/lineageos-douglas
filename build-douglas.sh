#!/usr/bin/env bash
#
# Build LineageOS 18.1 for the Amazon Fire HD 8 2017 (douglas).
#
# Tested host: Ubuntu 26.04, 8 cores, 30 GB RAM, ~450 GB disk.
# Needs >= 300 GB free disk and >= 16 GB RAM (plus swap).
#
# Usage:
#   ./build-douglas.sh deps      # install packages + repo (needs sudo, run once)
#   ./build-douglas.sh sync      # sync LineageOS 18.1 + amazon-oss sources
#   ./build-douglas.sh tree      # copy device/amazon/douglas into the source
#   ./build-douglas.sh vendor    # stage blobs and generate vendor/amazon/douglas
#   ./build-douglas.sh kernel    # build boot.img only (quick first check)
#   ./build-douglas.sh build     # full build (mka bacon)
#   ./build-douglas.sh all       # sync, tree, vendor, build
#
# Environment:
#   SRC_DIR    LineageOS source dir    (default: ~/android/lineage-18.1)
#   STAGE_DIR  blob staging dir        (default: ~/android/douglas-blobs)
#   JOBS       parallel jobs           (default: nproc)
#
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SRC_DIR="${SRC_DIR:-$HOME/android/lineage-18.1}"
TREE_DIR="${TREE_DIR:-$SCRIPT_DIR/device/amazon/douglas}"
STAGE_DIR="${STAGE_DIR:-$HOME/android/douglas-blobs}"
JOBS="${JOBS:-$(nproc --all)}"

DUMP_REPO="https://github.com/r0rt1z2-dumpyard/amazon_douglas_dump"
KARNAK_VENDOR_REPO="https://github.com/mt8163/android_vendor_amazon_karnak"
CHECKERS_VENDOR_REPO="https://github.com/amazon-oss/android_vendor_amazon_checkers"

log() { printf '\n==> %s\n' "$*"; }

# ---------------------------------------------------------------------------
# Host packages
# ---------------------------------------------------------------------------

# Each entry is a list of alternatives; the first one apt knows is installed.
# Newer Ubuntu releases (24.04+, 26.04) renamed or dropped several packages.
PACKAGES=(
    bc bison build-essential ccache curl flex g++-multilib gcc-multilib git
    git-lfs gnupg gperf imagemagick lib32readline-dev lib32z1-dev libelf-dev
    "lz4|liblz4-tool" "libsdl1.2-dev|libsdl1.2-compat-dev" libssl-dev
    "libxml2-16|libxml2" libxml2-utils lzop pngcrush rsync schedtool
    squashfs-tools xsltproc zip zlib1g-dev python3 python-is-python3
    "libncurses-dev|libncurses5-dev" "lib32ncurses-dev|lib32ncurses5-dev"
)

deps() {
    log "Installing build dependencies"
    sudo apt-get update
    local pick=() alt p found c
    for alt in "${PACKAGES[@]}"; do
        found=""
        IFS='|' read -ra opts <<< "$alt"
        for p in "${opts[@]}"; do
            # Require an installable version: 'apt-cache show' also succeeds
            # for packages apt only knows as referenced (no candidate).
            c=$(apt-cache policy "$p" 2>/dev/null | awk '/Candidate:/{print $2}')
            if [ -n "$c" ] && [ "$c" != "(none)" ]; then found="$p"; break; fi
        done
        if [ -n "$found" ]; then pick+=("$found"); else echo "skipped (not available): $alt"; fi
    done
    sudo apt-get install -y "${pick[@]}"

    mkdir -p "$HOME/bin"
    if ! command -v repo >/dev/null && [ ! -x "$HOME/bin/repo" ]; then
        curl -fsSL https://storage.googleapis.com/git-repo-downloads/repo -o "$HOME/bin/repo"
        chmod a+x "$HOME/bin/repo"
        echo 'export PATH="$HOME/bin:$PATH"' >> "$HOME/.bashrc"
    fi
    git config --global user.name  >/dev/null || git config --global user.name  "douglas builder"
    git config --global user.email >/dev/null || git config --global user.email "builder@localhost"
    echo "Done. Open a new shell (or: export PATH=\$HOME/bin:\$PATH) before 'sync'."
}

# ---------------------------------------------------------------------------
# Sources
# ---------------------------------------------------------------------------

check_space() {
    local avail_gb
    avail_gb=$(df -BG --output=avail "$(dirname "$SRC_DIR")" 2>/dev/null | tail -1 | tr -dc 0-9)
    if [ -n "$avail_gb" ] && [ "$avail_gb" -lt 250 ]; then
        echo "WARNING: only ${avail_gb} GB free near $SRC_DIR; a full build needs ~300 GB." >&2
    fi
}

sync_src() {
    export PATH="$HOME/bin:$PATH"
    mkdir -p "$SRC_DIR"
    check_space
    log "Syncing LineageOS 18.1 into $SRC_DIR"
    cd "$SRC_DIR"
    if [ ! -d .repo ]; then
        repo init -u https://github.com/LineageOS/android.git -b lineage-18.1 --git-lfs --depth=1
    fi
    if [ ! -d .repo/local_manifests/.git ]; then
        rm -rf .repo/local_manifests
        git clone https://github.com/amazon-oss/local_manifests.git -b lineage-18.1 .repo/local_manifests
    else
        git -C .repo/local_manifests pull --ff-only
    fi
    # amazon-oss/android_hardware_mediatek is no longer public; douglas doesn't use it.
    cp "$SCRIPT_DIR/local_manifests/zz_douglas_skip.xml" .repo/local_manifests/
    repo sync -c --no-clone-bundle --no-tags --optimized-fetch --prune -j"$JOBS"
    log "Applying amazon-oss source patches"
    ./patches/apply.sh
}

tree() {
    log "Installing douglas device tree into $SRC_DIR/device/amazon/douglas"
    [ -f "$TREE_DIR/BoardConfig.mk" ] || { echo "No device tree at $TREE_DIR" >&2; exit 1; }
    mkdir -p "$SRC_DIR/device/amazon"
    rsync -a --delete --exclude .git "$TREE_DIR/" "$SRC_DIR/device/amazon/douglas/"
}

# ---------------------------------------------------------------------------
# Proprietary blobs
# ---------------------------------------------------------------------------

stage_blobs() {
    log "Staging blobs in $STAGE_DIR"
    mkdir -p "$STAGE_DIR"
    cd "$STAGE_DIR"

    # 1. Stock Fire OS 5.6.5.9 system dump for douglas (only the files we need).
    if [ ! -d dump/.git ]; then
        git clone --filter=blob:none --no-checkout --depth 1 "$DUMP_REPO" dump
    fi
    local want=() have=() line src f
    while IFS= read -r line; do
        case "$line" in ''|'#'*) continue ;; esac
        src="${line%%|*}"; src="${src%%:*}"; src="${src#-}"; src="${src#system/}"
        want+=("system/$src")
    done < "$TREE_DIR/proprietary-files.txt"
    # Paths missing from the dump (WMT, checkers camera) are fetched below.
    for f in "${want[@]}"; do
        if git -C dump cat-file -e "HEAD:$f" 2>/dev/null; then have+=("$f"); fi
    done
    git -C dump checkout HEAD -- "${have[@]}"

    # 2. WMT loader/launcher + firmware from the karnak 18.1 vendor repo.
    if [ ! -d karnak/.git ]; then
        git clone --filter=blob:none --no-checkout --depth 1 -b lineage-18.1 "$KARNAK_VENDOR_REPO" karnak
    fi
    git -C karnak checkout HEAD -- proprietary/vendor/bin/wmt_launcher proprietary/vendor/bin/wmt_loader \
        proprietary/vendor/firmware/ROMv2_lm_patch_1_0_hdr.bin proprietary/vendor/firmware/ROMv2_lm_patch_1_1_hdr.bin \
        proprietary/vendor/firmware/WIFI_RAM_CODE_8163 proprietary/vendor/firmware/WMT_SOC.cfg

    # 3. Camera tuning logic from checkers (amazon-oss).
    if [ ! -d checkers/.git ]; then
        git clone --filter=blob:none --no-checkout --depth 1 -b lineage-18.1 "$CHECKERS_VENDOR_REPO" checkers
    fi
    git -C checkers checkout HEAD -- proprietary/vendor/lib/libcameracustom.so

    # Assemble one source dir. Extra files are placed both at <path> and
    # system/<path> because extract_utils may look in either.
    rm -rf src && mkdir -p src
    cp -a dump/system src/system
    for base in src src/system; do
        mkdir -p "$base/vendor/bin" "$base/vendor/firmware" "$base/vendor/lib"
        cp -a karnak/proprietary/vendor/bin/wmt_l* "$base/vendor/bin/"
        cp -a karnak/proprietary/vendor/firmware/. "$base/vendor/firmware/"
    done
    mkdir -p src/system/vendor/lib src/system/system/vendor/lib
    cp -a checkers/proprietary/vendor/lib/libcameracustom.so src/system/vendor/lib/libcameracustom.so
    cp -a checkers/proprietary/vendor/lib/libcameracustom.so src/system/system/vendor/lib/libcameracustom.so
}

vendor() {
    stage_blobs
    log "Generating vendor/amazon/douglas"
    cd "$SRC_DIR/device/amazon/douglas"
    ./extract-files.sh --only-target "$STAGE_DIR/src"
}

# ---------------------------------------------------------------------------
# Host workarounds for newer Ubuntu (24.04+ / 26.04)
# ---------------------------------------------------------------------------

# Old host tools in Android 11 (prebuilt clang-3289846 for RenderScript, and
# llvm-tblgen built from source) link against libncurses.so.5/libtinfo.so.5,
# which newer Ubuntu no longer ships. They only use a few basic terminfo calls,
# so point them at ncurses 6. Links go in the build's own lib dirs only.
ncurses_compat() {
    if ldconfig -p | grep -q 'libncurses\.so\.5 '; then return 0; fi
    local libdir=/usr/lib/x86_64-linux-gnu d
    [ -e "$libdir/libncurses.so.6" ] || { echo "WARNING: $libdir/libncurses.so.6 not found" >&2; return 0; }
    log "Adding ncurses 5 compatibility links"
    for d in prebuilts/clang/host/linux-x86/clang-3289846/lib64 \
             out/soong/host/linux-x86/lib64 \
             out/host/linux-x86/lib64; do
        mkdir -p "$SRC_DIR/$d"
        ln -sf "$libdir/libncurses.so.6" "$SRC_DIR/$d/libncurses.so.5"
        ln -sf "$libdir/libtinfo.so.6"   "$SRC_DIR/$d/libtinfo.so.5"
    done
}

# Android 11's bundled mke2fs (1.45) rejects features that newer host
# /etc/mke2fs.conf files enable (orphan_file). Use a private copy without them.
# BoardConfig.mk lets MKE2FS_CONFIG through to the build steps.
mke2fs_compat() {
    local conf="$SCRIPT_DIR/mke2fs.conf"
    if [ -f /etc/mke2fs.conf ] && grep -q orphan_file /etc/mke2fs.conf; then
        sed -e 's/,orphan_file//g' -e 's/orphan_file,//g' -e 's/orphan_file//g' /etc/mke2fs.conf > "$conf"
        export MKE2FS_CONFIG="$conf"
    fi
}

# ---------------------------------------------------------------------------
# Build
# ---------------------------------------------------------------------------

envsetup() {
    cd "$SRC_DIR"
    ncurses_compat
    mke2fs_compat
    set +u
    # shellcheck disable=SC1091
    source build/envsetup.sh
    export USE_CCACHE=1 CCACHE_EXEC=/usr/bin/ccache
    ccache -M 50G >/dev/null 2>&1 || true
    lunch lineage_douglas-userdebug
    set -u
}

kernel() {
    envsetup
    log "Building boot.img"
    set +u; mka -j"$JOBS" bootimage; set -u
    ls -l "$OUT/boot.img"
}

build() {
    envsetup
    log "Full build"
    set +u; mka -j"$JOBS" bacon; set -u
    ls -l "$OUT"/lineage-18.1-*-douglas.zip
}

case "${1:-}" in
    deps)   deps ;;
    sync)   sync_src ;;
    tree)   tree ;;
    vendor) vendor ;;
    kernel) kernel ;;
    build)  build ;;
    all)    sync_src; tree; vendor; build ;;
    *) sed -n '2,20p' "$0"; exit 1 ;;
esac
