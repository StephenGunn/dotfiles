#!/usr/bin/env bash
# "Game mode" for Hyprland: when an XWayland game is focused, dynamically
# swaps workspace binds from SUPER+ALT to SUPER+CTRL to prevent stuck
# modifier keys leaking to games via XWayland.

export PATH="/usr/bin:/usr/local/bin:$PATH"

SOCKET="$XDG_RUNTIME_DIR/hypr/$HYPRLAND_INSTANCE_SIGNATURE/.socket2.sock"
GAME_PREFIX="steam_app_"
TOP_ROW=(Q W E R T Y U I O P)

log() {
    echo "[$(date '+%H:%M:%S')] $*"
}

game_mode=false

enter_game_mode() {
    if [[ "$game_mode" == true ]]; then return; fi
    game_mode=true
    log "GAME MODE ON — swapping workspace binds to SUPER+CTRL"
    for i in "${!TOP_ROW[@]}"; do
        local key="${TOP_ROW[$i]}"
        local ws=$((i + 1))
        hyprctl eval "hl.unbind('SUPER + ALT + $key')" &>/dev/null
        hyprctl eval "hl.unbind('SUPER + ALT + CTRL + $key')" &>/dev/null
        hyprctl eval "hl.bind('SUPER + CTRL + $key', hl.dsp.focus({ workspace = $ws }))" &>/dev/null
        hyprctl eval "hl.bind('SUPER + CTRL + SHIFT + $key', hl.dsp.window.move({ workspace = $ws }))" &>/dev/null
    done
    log "  Binds swapped"
}

exit_game_mode() {
    if [[ "$game_mode" == false ]]; then return; fi
    game_mode=false
    log "GAME MODE OFF — restoring workspace binds to SUPER+ALT"
    for i in "${!TOP_ROW[@]}"; do
        local key="${TOP_ROW[$i]}"
        local ws=$((i + 1))
        hyprctl eval "hl.unbind('SUPER + CTRL + $key')" &>/dev/null
        hyprctl eval "hl.unbind('SUPER + CTRL + SHIFT + $key')" &>/dev/null
        hyprctl eval "hl.bind('SUPER + ALT + $key', hl.dsp.focus({ workspace = $ws }))" &>/dev/null
        hyprctl eval "hl.bind('SUPER + ALT + CTRL + $key', hl.dsp.window.move({ workspace = $ws }))" &>/dev/null
    done
    log "  Binds restored"
}

check_window() {
    local class
    class=$(hyprctl activewindow -j 2>/dev/null | jq -r '.class // ""')
    if [[ "$class" == $GAME_PREFIX* ]]; then
        enter_game_mode
    else
        exit_game_mode
    fi
}

# Restore binds on exit
trap exit_game_mode EXIT

log "=== hypr-game-mode starting ==="

if [[ ! -S "$SOCKET" ]]; then
    sleep 2
    SOCKET="$XDG_RUNTIME_DIR/hypr/$HYPRLAND_INSTANCE_SIGNATURE/.socket2.sock"
fi

if [[ ! -S "$SOCKET" ]]; then
    log "ERROR: Socket not found"
    exit 1
fi

check_window

log "Listening for events..."

nc -U "$SOCKET" | while IFS= read -r line; do
    case "$line" in
        activewindow\>\>$GAME_PREFIX*)
            enter_game_mode
            ;;
        activewindow\>\>*)
            exit_game_mode
            ;;
    esac
done
