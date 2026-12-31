display_width=${display_width:-1360}
display_height=${display_height:-960}
if [[ ${1:-} == --virtual ]]; then
    Xwayland -geometry "${display_width}x${display_height}" -nolisten tcp -displayfd 3 3>"$INV_ROOT/display" >"$INV_ROOT/x.log" 2>&1 &
else
    export INV_ROOT=$(mktemp -d)
    echo "Output $INV_ROOT"
    export LIBGL_ALWAYS_SOFTWARE=1
    unset DISPLAY WAYLAND_DISPLAY XAUTHORITY
    if command -v Xvfb >/dev/null; then
        Xvfb -screen 0 "${display_width}x${display_height}x24" -nolisten tcp -displayfd 3 3>"$INV_ROOT/display" >"$INV_ROOT/x.log" 2>&1 &
    else
        export XDG_RUNTIME_DIR="$INV_ROOT/runtime" XDG_CONFIG_HOME="$INV_ROOT/config" XDG_CACHE_HOME="$INV_ROOT/cache" XDG_DATA_HOME="$INV_ROOT/data"
        mkdir -m700 "$XDG_RUNTIME_DIR" "$XDG_CONFIG_HOME" "$XDG_CACHE_HOME" "$XDG_DATA_HOME"
        dbus-run-session -- kwin_wayland --virtual --width "$display_width" --height "$display_height" --no-lockscreen --no-global-shortcuts --no-kactivities \
            --exit-with-session "$PWD/run.sh --virtual" >"$INV_ROOT/compositor.log" 2>&1 || { tail -n 25 "$INV_ROOT/compositor.log"; exit 1; }
        cat "$INV_ROOT/results"
        tail -n 1 "$INV_ROOT/results" | grep -qx COMPLETE
        exit
    fi
fi
pid=$!
trap 'kill "$pid" 2>/dev/null || true' EXIT
for _ in {1..100}; do [[ -s "$INV_ROOT/display" ]] && break; sleep .1; done
[[ -s "$INV_ROOT/display" ]] && kill -0 "$pid" || exit 1
export DISPLAY=":$(cat "$INV_ROOT/display")" SDL_VIDEODRIVER=x11
unset WAYLAND_DISPLAY
python3 -B -u run.py 2>&1 | tee "$INV_ROOT/results"
