#!/usr/bin/env bash
# Usage: scripts/ui-sim.sh setup|test [forever|retail|all]
#        scripts/ui-sim.sh shots [forever|retail|all] [--eui] [--addons] [page ...]
#        scripts/ui-sim.sh store [forever] [--save | --plain | --addons] [page ...]
set -euo pipefail
cd "$(dirname "$0")/.."

VERSION=0.1.42
MIRROR=https://github.com/Gethe/wow-ui-source
MIRROR_COMMIT=aff0d8cd53bf4d9ef1c1dd2786b94461a276fb16
ROOT="${KLH_UI_SIM_DIR:-$HOME/.cache/klh/ui-sim}"
WOW_DIR="${WOW_ROOT:-/mnt/stuff/Games/World of Warcraft}"
OUT="$ROOT/out"
STAGE="$ROOT/stage"
ADDED="$STAGE/with-addons"
LIMIT="${KLH_UI_SIM_LIMIT:-$([[ -n "${CI:-}" ]] && echo 240 || echo 90)}"
KIT=(.tools/ui-sim/{kit,items,samples,store}.lua)

usage() { sed -n '2,4s/^# //p' "$0" >&2; exit 1; }

command="${1:-}"
[[ -n "$command" ]] && shift
clients=(forever retail)
case "${1:-}" in
    forever|retail) clients=("$1"); shift ;;
    all) shift ;;
esac
look="" others=() save=""
while [[ "${1:-}" == --* ]]; do
    [[ "$command" == shots || "$command" == store ]] || usage
    case "$1" in
        --eui) others+=('Ellesmere*' 'Tust_EUI*'); look+="-eui" ;;
        --addons) others+=(Questie QuestieDB TomTom Auctionator TradeSkillMaster); look+="-addons" ;;
        --plain) [[ "$command" == store ]] || usage; look+="-plain" ;;
        --save) [[ "$command" == store ]] || usage; save=yes ;;
        *) usage ;;
    esac
    shift
done
[[ -z "$save" || "$look" != *-@(addons|plain)* ]] || { echo "--save draws the sample data with EllesmereUI: leave out --addons and --plain" >&2; exit 1; }
if [[ "$command" == store && "$look" != *-@(eui|plain)* ]]; then others+=('Ellesmere*' 'Tust_EUI*'); look+="-eui"; fi

asset() { [[ "$1" == forever ]] && echo "wow-ui-sim-v$VERSION-forever-linux-x86_64" || echo "wow-ui-sim-v$VERSION-linux-x86_64"; }
checksum() {
    [[ "$1" == forever ]] && echo 30d33f9f1753a2d6ff970ec5f8bd6eb4bc63c729a259a8bf4d2654dff3eda178 \
        || echo f8f619f1a3cec588bc4c2febdbd47451a71e5dbd7b75c9fd965f835dec834efa
}
interface() { [[ "$1" == forever ]] && echo "$ROOT/home/.cache/wow-ui-sim/blizzard-ui/wowforever/AddOns" || echo "$ROOT/home/.cache/wow-ui-sim/blizzard-ui/retail/AddOns"; }

# sim <client> <network: yes|no> <game art: yes|no> args...
sim() {
    local client="$1" network="$2" art="$3" bin env=()
    shift 3
    bin="${KLH_UI_SIM_PROGRAM:-$ROOT/$(asset "$client")}"
    env=(PATH=/usr/bin:/bin WOW_SIM_NO_SOUND=1 WOW_SIM_SOFTWARE_RENDER=1 WOW_SIM_NO_SAVED_VARS=1 "WOW_SIM_MAX_CORES=$(nproc)"
        WOW_SIM_ADDONS_PATH_EXCLUSIVE=1)
    [[ "$art" == yes ]] || env+=(WOW_SIM_CASC=0)
    if [[ -n "${CI:-}" ]]; then
        (cd "$bin" && env -i "${env[@]}" HOME="$ROOT/home" WOW_SIM_ADDONS_PATH="$STAGE/_${client}_/Interface/AddOns" \
            timeout "$LIMIT" ./wow-sim --allow-ui-version-mismatch "$@")
        return
    fi
    local box=(--unshare-all --die-with-parent --new-session --clearenv --ro-bind /usr /usr
        --symlink usr/bin /bin --symlink usr/lib /lib --symlink usr/lib /lib64 --ro-bind /etc/fonts /etc/fonts
        --ro-bind /etc/ld.so.cache /etc/ld.so.cache --proc /proc --dev /dev --tmpfs /tmp --ro-bind "$bin" /sim
        --bind "$OUT" /out --ro-bind "$STAGE/_${client}_/Interface/AddOns" /addons)
    # Parallel runs lock each other out of the simulator's cache, so they write to a throwaway layer.
    if [[ -n "${THROWAWAY:-}" ]]; then
        box+=(--overlay-src "$ROOT/home" --tmp-overlay /home/sim)
    else
        box+=(--bind "$ROOT/home" /home/sim)
    fi
    if [[ "$network" == yes ]]; then
        box+=(--share-net --ro-bind /etc/resolv.conf /etc/resolv.conf --ro-bind /etc/ssl /etc/ssl
            --ro-bind /etc/ca-certificates /etc/ca-certificates)
    fi
    if [[ "$art" == yes ]]; then
        env+=(WOW_INSTALL_PATH=/wow)
        box+=(--ro-bind "$WOW_DIR/Data" /wow/Data --ro-bind "$WOW_DIR/.build.info" /wow/.build.info
            --ro-bind "$WOW_DIR/.product.db" /wow/.product.db)
    fi
    timeout "$LIMIT" bwrap "${box[@]}" --chdir /sim /usr/bin/env "${env[@]}" HOME=/home/sim WOW_SIM_ADDONS_PATH=/addons \
        ./wow-sim --allow-ui-version-mismatch "$@"
}

fetch_program() {
    local client="$1" name tmp
    name="$(asset "$client")"
    [[ -x "$ROOT/$name/wow-sim" ]] && return
    tmp="$(mktemp -d)"
    curl -fsSL -o "$tmp/sim.tar.gz" "https://github.com/Osso/wow-ui-sim/releases/download/v$VERSION/$name.tar.gz"
    echo "$(checksum "$client")  $tmp/sim.tar.gz" | sha256sum -c --quiet -
    tar -xzf "$tmp/sim.tar.gz" -C "$ROOT" --no-same-owner
    rm -r "$tmp"
}

# The Forever build only reads the interface code from an installed client, so without one it comes from the mirror.
fetch_forever_interface() {
    local addons tmp
    addons="$(interface forever)"
    tmp="$(mktemp -d)"
    git -C "$tmp" init -q
    git -C "$tmp" fetch -q --depth 1 "$MIRROR" "$MIRROR_COMMIT"
    git -C "$tmp" checkout -q FETCH_HEAD
    rm -rf "${addons:?}"
    mkdir -p "$(dirname "$addons")"
    cp -R "$tmp/Interface/AddOns" "$addons"
    printf 'schema=1\nprofile=wowforever\nproduct=wowf\nversion=1.60.1.70707\nbuild_key=\ninstall_key=\nmanifest_sha256=\nlocale=enUS\ncontent_filter=none\nsource=gethe\nfallback=none\ngethe_revision=%s\n' \
        "$MIRROR_COMMIT" > "$addons/.wow-ui-sim-blizzard-ui-provenance"
    echo ok > "$addons/.wow-ui-sim-blizzard-ui-complete"
    rm -rf "$tmp"
}

# stage <client> [test file ...]
stage() {
    local client="$1" addons="$STAGE/_$1_/Interface/AddOns" tests=("${@:2}")
    [[ "${#tests[@]}" -gt 0 ]] || tests=(.tools/ui-sim/tests/*.lua)
    rm -rf "${STAGE:?}/_${client}_"
    mkdir -p "$addons" "$OUT" "$ROOT/home"
    WOW_ROOT="$STAGE" scripts/sync.sh "$client" >/dev/null
    # The simulated retail client does not know Forever's game type and would load its files; the real one skips them.
    [[ "$client" == forever ]] || sed -i '/\[AllowLoadGameType camelot\]/d' "$addons"/KlausisLittleHelpers*/*.toc
    mkdir -p "$addons/KlausisLittleHelpers/tests"
    local part n=0
    for part in "${KIT[@]}"; do cp "$part" "$addons/KlausisLittleHelpers/tests/00-$((n++))-${part##*/}"; done
    cp "${tests[@]}" "$addons/KlausisLittleHelpers/tests/"
    local pattern
    for pattern in "${others[@]}"; do
        find "$WOW_DIR/_${client}_/Interface/AddOns" -mindepth 1 -maxdepth 1 -name "$pattern" -exec cp -R {} "$addons/" \;
    done
    # The simulator does not know the _Forever suffix.
    if [[ "$client" == forever ]]; then
        find "$addons" -mindepth 2 -maxdepth 2 -name '*_Forever.toc' -exec bash -c 'mv "$1" "${1%_Forever.toc}.toc"' _ {} \;
    fi
}

# finish <pid> <log>: sets failed, and unfinished when the time limit stopped the run.
finish() {
    wait "$1" && return
    [[ "$?" != 124 ]] || { echo "$(basename "$2" .log): stopped after $LIMIT s, before the tests were done"; unfinished=1; }
    failed=1
}

ready() { [[ -x "$ROOT/$(asset "$1")/wow-sim" && -f "$(interface "$1")/.wow-ui-sim-blizzard-ui-complete" ]]; }

# Copies the store pictures that changed to docs/screenshots, numbered in upload order.
save_pictures() {
    local page name i target bad=0
    for page in "$@"; do
        [[ -f "$OUT/store/$page.png" ]] || continue
        # Simulator 0.1.42 draws notes with icons in one colour (Osso/wow-ui-sim pull request 92).
        if [[ "$page" == bossnotes-window && -z "${KLH_UI_SIM_PROGRAM:-}" ]]; then
            echo "kept: bossnotes-window (set KLH_UI_SIM_PROGRAM to a simulator that draws its colours)"
            continue
        fi
        name="$page"
        [[ "$page" != helpers ]] || name=tracking
        target=""
        for i in "${!scenes[@]}"; do
            [[ "${scenes[$i]}" != "$page" ]] || target="$(printf 'docs/screenshots/%02d-%s.png' "$((i + 1))" "$name")"
        done
        [[ -n "$target" ]] || { echo "$page is not a store picture" >&2; bad=1; continue; }
        if [[ -f "$target" ]] && magick compare -metric AE "$OUT/store/$page.png" "$target" null: 2>/dev/null; then
            echo "same: $target"
        else
            if magick "$OUT/store/$page.png" -strip -alpha off -define png:compression-level=9 -define png:compression-filter=5 "$target"; then
                echo "saved: $target"
            else
                echo "not saved: $target" >&2
                bad=1
            fi
        fi
    done
    return "$bad"
}

case "$command" in
    setup)
        mkdir -p "$ROOT/home" "$OUT"
        for client in "${clients[@]}"; do
            fetch_program "$client"
            if ! ready "$client"; then
                if [[ "$client" == forever ]]; then
                    fetch_forever_interface
                else
                    stage retail
                    LIMIT=300 sim retail yes no run-tests KlausisLittleHelpers > "$OUT/setup-retail.log" 2>&1 || tail -20 "$OUT/setup-retail.log"
                fi
            fi
            ready "$client" || { echo "$client: setup failed" >&2; exit 1; }
            echo "$client: ready"
        done
        ;;
    test)
        failed=0
        for client in "${clients[@]}"; do
            ready "$client" || { echo "run scripts/ui-sim.sh setup $client first" >&2; exit 1; }
            logs=("$OUT/test-$client.log")
            stage "$client"
            if [[ "$client" == forever ]]; then
                logs+=("$OUT/test-$client-addons.log")
                STAGE="$ADDED" stage "$client" .tools/ui-sim/tests/{pages,sweeps,zz-coverage}.lua .tools/ui-sim/tests-addons/*.lua
                cp -R .tools/ui-sim/addons/. "$ADDED/_${client}_/Interface/AddOns/"
            fi
            export THROWAWAY=1
            sim "$client" no no run-tests KlausisLittleHelpers > "${logs[0]}" 2>&1 & pids=($!)
            # A plain run (CI) has no throwaway layer, so its two runs take turns.
            [[ -z "${CI:-}" ]] || wait "${pids[0]}" || true
            if [[ -n "${logs[1]:-}" ]]; then
                STAGE="$ADDED" sim "$client" no no run-tests KlausisLittleHelpers > "${logs[1]}" 2>&1 & pids+=($!)
            fi
            unfinished=0
            for i in "${!pids[@]}"; do finish "${pids[$i]}" "${logs[$i]}"; done
            for log in "${logs[@]}"; do
                echo "== $(basename "$log" .log)"
                sed -n '/^Running .* test file/,$p' "$log" | sed '/^KLHRAN/d'
                grep -Eq '[1-9][0-9]* passed' "$log" || { tail -20 "$log"; failed=1; }
                # Errors in timers and while a file loads never reach the error handler, only the log.
                if grep -E '^(Lua error: )?[^[:space:]]*(Helpers[A-Za-z_]*|Libs|[A-Za-z]+-3\.0)/[^[:space:]]+\.lua:([0-9]+:)? ' "$log" | grep -v 'Helpers/tests/'; then failed=1; fi
            done
            if [[ "$unfinished" == 1 ]]; then
                echo "ui coverage: not checked, a run did not finish"
            else
                python3 -I scripts/ui-sim-coverage.py "$client" "${logs[@]}" || failed=1
            fi
        done
        exit "$failed"
        ;;
    shots)
        logs=()
        for client in "${clients[@]}"; do
            ready "$client" || { echo "run scripts/ui-sim.sh setup $client first" >&2; exit 1; }
            stage "$client"
            pages=("$@")
            if (( ! ${#pages[@]} )); then
                pages=(features helpers bossnotes bossnotes-window icons settings-general settings-tracking settings-bossnotes)
                [[ "$client" == retail ]] || pages+=(reputation books crafting)
            fi
            THROWAWAY=""
            for page in "${pages[@]}"; do
                name="$client$look-$page"
                { cat .tools/ui-sim/kit.lua .tools/ui-sim/dump.lua; echo "KLHSim.Shot('$page')"; } > "$OUT/$name.lua"
                rm -f "$OUT/$name.png"
                sim "$client" no yes --exec-lua "@/out/$name.lua" --delay 300 screenshot --png --dump-tree KLHOUT \
                    --width 1600 --height 900 -o "/out/$name.png" > "$OUT/$name.log" 2>&1 || echo "exit $?" >> "$OUT/$name.log" &
                logs+=("$OUT/$name.log")
                if [[ -z "${THROWAWAY:-}" ]]; then wait -n || true; THROWAWAY=1; fi
                while (( $(jobs -rp | wc -l) >= 2 )); do wait -n || true; done
            done
            wait
        done
        python3 -I scripts/ui-sim-lint.py "${logs[@]}"
        echo "pictures: $OUT"
        ;;
    store)
        client=forever
        [[ "${#clients[@]} ${clients[0]}" != "1 retail" ]] || { echo "store pictures are drawn on Forever only" >&2; exit 1; }
        ready "$client" || { echo "run scripts/ui-sim.sh setup $client first" >&2; exit 1; }
        stage "$client"
        [[ "$look" == *-plain* || -d "$STAGE/_${client}_/Interface/AddOns/EllesmereUI" ]] || { echo "store pictures show the EllesmereUI look: install EllesmereUI in $WOW_DIR" >&2; exit 1; }
        [[ "$look" == *-addons* ]] || cp -R .tools/ui-sim/addons/. "$STAGE/_${client}_/Interface/AddOns/"
        pages=("$@")
        scenes=(features route reputation faction books crafting helpers writs icons bossnotes bossnotes-window)
        (( ${#pages[@]} )) || pages=("${scenes[@]}")
        mkdir -p "$OUT/store"
        for page in "${pages[@]}"; do
            { cat "${KIT[@]}" .tools/ui-sim/dump.lua; echo "KLHSim.Scene('$page')"; } > "$OUT/store/$page.lua"
            rm -f "$OUT/store/$page.png"
            THROWAWAY=1 sim "$client" no yes --exec-lua "@/out/store/$page.lua" --delay 300 screenshot --png --dump-tree KLHOUT --width 3200 --height 1800 \
                -o "/out/store/$page.png" > "$OUT/store/$page.log" 2>&1 &
            while (( $(jobs -rp | wc -l) >= 2 )); do wait -n || true; done
        done
        wait
        failed=0
        for page in "${pages[@]}"; do
            if ! read -r _ width height < <(grep -a '^KLHSIZE' "$OUT/store/$page.log") || [[ ! -f "$OUT/store/$page.png" ]]; then
                echo "$page: not drawn, read $OUT/store/$page.log" >&2
                failed=1
                continue
            fi
            magick "$OUT/store/$page.png" -crop "${width}x${height}+0+0" +repage "$OUT/store/$page.png"
        done
        clean=()
        for page in "${pages[@]}"; do
            if python3 -I scripts/ui-sim-lint.py --strict "$OUT/store/$page.log"; then clean+=("$page"); else failed=1; fi
        done
        echo "pictures: $OUT/store"
        [[ -z "$save" ]] || save_pictures "${clean[@]}" || failed=1
        exit "$failed"
        ;;
    *) usage ;;
esac
