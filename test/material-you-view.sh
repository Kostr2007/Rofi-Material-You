#!/usr/bin/env bash
# Run inside an isolated X server, e.g. xvfb-run -a bash test/material-you-view.sh /path/to/rofi.
set -euo pipefail
rofi=$1
export G_DEBUG=fatal-criticals
scratch=$(mktemp -d)
export XDG_CACHE_HOME=$scratch
export XDG_RUNTIME_DIR=$scratch
trap 'for job in $(jobs -pr); do kill "$job" 2>/dev/null || true; done; rm -rf "$scratch"' EXIT
cd "$scratch"

printf 'Alpha\nBeta\nGamma\n' > entries
cat > theme.rasi <<'RASI'
* { font: "DejaVu Sans 11"; }
window { width: 460px; padding: 0px; }
mainbox { padding: 0px; spacing: 0px; children: [ inputbar, mode-switcher, textbox-empty, listview ]; }
inputbar { padding: 0px; spacing: 0px; children: [ prompt, entry, icon-clear ]; }
prompt { padding: 18px 4px; hide-with-mode-switcher: true; }
entry { padding: 8px; }
icon-clear { size: 32px; action: "kb-clear-line"; hide-empty-query: true; }
mode-switcher { padding: 0px; hide-single-mode: true; }
button { padding: 1px; }
textbox-empty { padding: 20px; }
listview { lines: 4; fixed-height: true; dynamic: false; }
element { padding: 8px; }
RASI

launch() {
    "$rofi" -no-config -no-animations -theme "$PWD/theme.rasi" "$@" \
        < entries > selected 2> rofi.stderr &
    pid=$!
    if ! window=$(timeout 5s xdotool search --sync --onlyvisible --pid "$pid"); then
        cat rofi.stderr >&2
        return 1
    fi
}

height() {
    xdotool getwindowgeometry --shell "$window" | awk -F= '/^HEIGHT=/{print $2}'
}

wait_height() {
    local comparison=$1 target=$2 actual
    for attempt in {1..50}; do
        actual=$(height)
        if test "$actual" "$comparison" "$target"; then return; fi
        sleep .03
    done
    echo "Expected window height $comparison $target, got $actual" >&2
    cat rofi.stderr >&2
    return 1
}

launch -dmenu -sync
list_height=$(height)
xdotool type 'missing-query'
wait_height -lt "$list_height"
# Click the clear icon in the top-right of the theme fixture.
xdotool mousemove --window "$window" 444 20 click 1
wait_height -eq "$list_height"
xdotool key Return
wait "$pid"
test "$(cat selected)" = 'Alpha'

launch -modes run -show run
single_height=$(height)
xdotool key Escape
wait "$pid"
launch -modes run -show run -theme-str 'mode-switcher { hide-single-mode: false; }'
test "$(height)" -gt "$single_height"
xdotool key Escape
wait "$pid"

launch -modes run,drun -show run
multi_height=$(height)
xdotool key Escape
wait "$pid"
launch -modes run,drun -show run -theme-str 'prompt { hide-with-mode-switcher: false; }'
test "$(height)" -gt "$multi_height"
xdotool key Escape
wait "$pid"
