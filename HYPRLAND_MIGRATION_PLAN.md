# Hyprland migration plan (i3 parity)

## Context

Ask: make the dotfiles work on Hyprland with the same experience as today's i3 setup. Keep the current tools wherever they still work, replace only what is X11-only, stage the work for the future. Reference: https://tsoporan.com/blog/i3-to-hyprland-migration.

Decisions taken with the user: i3 and Hyprland **coexist** (SDDM keeps both sessions; scripts detect the WM); **hy3** plugin for i3-like layout; **keep ulauncher** as launcher (fallback rofi drun); **keep flameshot** (fallback grim/slurp/swappy).

Facts verified this session (Ubuntu 26.04.1, SDDM, current session `Type=x11`, `DISPLAY=:0`):
- apt candidates: `hyprland 0.53.3+ds-4`, `hyprland-dev 0.53.3+ds-4` (headers), `hyprlock 0.9.2`, `hypridle 0.1.7`, `hyprpaper 0.8.3`, `xdg-desktop-portal-hyprland 1.3.11`, `waybar 0.15.0`, `slurp 1.6.0`, `wshowkeys 1.0`, `wayvnc 0.9.1`, `swappy 1.5.1`.
- Already installed: `rofi 2.0.0` (Wayland backend merged upstream in 2.0), `grim`, `wl-clipboard`, `xwayland`, `xdg-desktop-portal-gnome`, `dunst 1.12.2` (`dunst --version` prints `Wayland support: enabled`), `jq`, `terminology`, `kitty 0.51.1`.
- hy3 publishes one tag per Hyprland release (`hl0.53.0.1` … `hl0.57.0`); apt Hyprland is 0.53.3.
- Hyprland 0.53 wiki: window rules use `windowrule = <effects>, match:<prop> <value>` with RE2 regex (no lookahead, `negative:` prefix to negate); plugins load via `hyprpm` and need `permission = …, plugin, allow` in the config; `exit`, `renameworkspace`, `movecurrentworkspacetomonitor`, `movewindow mon:<name>`, `forcekillactive`, `movetoworkspace special` + `togglespecialworkspace` dispatchers exist; `binds { allow_workspace_cycles }` only makes `workspace previous` keep history (it does not reproduce i3's back-and-forth).
- Live layout: i3 config in the submodule `stow-files/i3` (`~/.config/i3`); bar = polybar from `stow-files/polybar` (`~/.config/polybar/config.ini`, scripts in `stow-files/polybar/scripts/`), instances `main`, `right`, `external` started by `bin/i3-bar`, overlay `top` also started by `process-compose.yaml` (`i3_bar`). i3 windows use `normal` borders (title bars).

## Gap analysis

| Need (i3 today) | Tool now | Hyprland decision | Reason |
| --- | --- | --- | --- |
| WM: manual tiling, tabbed containers, focus parent/child | i3 | Hyprland 0.53 + **hy3** plugin | Only hy3 provides i3 containers and `focus parent/child`; costs a plugin build after each Hyprland upgrade |
| Stacked layout `mod+s` | i3 | Bound to tabbed (same as `mod+w`) | hy3 has no stacked layout |
| Window title bars | i3 `normal` border | Not available; hy3 tab bars show titles | Hyprland 0.53 has no title-bar decoration |
| Compositor | picom | Dropped | Hyprland composites itself |
| Wallpaper | `feh --bg-scale` | `hyprpaper`, same image | feh is X11 |
| Bar | polybar (4 bars) | **Waybar**, same bars/modules/colours, same scripts | polybar cannot run on Wayland |
| Bar indicator for resize/system modes | polybar `i3` module | Dropped | Hyprland exposes no submap state over IPC |
| Lock | i3lock / i3lock-fancy | `hyprlock`, same wallpaper | i3lock is X11 |
| Autolock (3 min, warning 30 s before) and lock before suspend | xautolock, xss-lock | `hypridle` | Both are X11 |
| Notifications | dunst, dunstctl, dunstify | **Keep dunst** | 1.12.2 has Wayland support; `follow = none` already set |
| Menus (pass, pactl, services, bluetooth, network, actions) | rofi | **Keep rofi** | rofi 2.0 runs on Wayland |
| App launcher `mod+d` | ulauncher 5.15 (user service) | **Keep ulauncher** | Wayland support unverified → fallback rofi drun |
| Window switcher `mod+Shift+d` | rofi `window` modi | `hypr-window-switcher` (rofi menu fed by `hyprctl clients`) | rofi `window` only lists X11 windows |
| Screenshots + annotation | flameshot | **Keep flameshot** through the XDG portal | Fallback grim + slurp + swappy |
| Clipboard | xclip | **Keep xclip** | XWayland bridges the X11 clipboard to Wayland |
| Tray (nm-applet, blueman-applet, pasystray) | StatusNotifier applets | Keep; Waybar `tray` | Toolkit-agnostic |
| Monitor switcher | xrandr + `rofi-monitor-selector` (python-xlib) | `hypr-monitor-switcher` (same rofi menu, `hyprctl` backend) | xrandr/xlib are X11 |
| Window criteria discovery | `i3-get-window-criteria` (xprop) | `hyprctl clients` | X11 |
| Keystroke overlay | screenkey (+ slop) | `wshowkeys` | screenkey is X11 |
| Kill -9 focused window | `xdotool` pid lookup | `forcekillactive` dispatcher | xdotool is X11 |
| Rename workspace prompt | `i3-input` | `hypr-rename-workspace` (rofi prompt + `renameworkspace`) | i3-input is i3 |
| Logout confirmation | `i3-nagbar` | Existing rofi menu, then `hyprctl dispatch exit` | i3-nagbar is i3 |
| Keymap stats wrapper | `i3-rebindsym` → `i3-msg` | `hypr-rebind` → `hyprctl dispatch`, same log file | i3-msg is i3 |
| Keyboard layout, caps-as-esc, key repeat, touchpad tap | xinput, xmodmap, xset, setxkbmap (`i3-settings`) | `input {}` block in hyprland.conf; runtime toggles via `hyprctl keyword input:…` | X11 |
| Kanata home-row mods | kanata (evdev + uinput, sudo) | Unchanged | Does not depend on the display server |
| Virtual display (Xvfb + fluxbox + x11vnc + Playwright) | Xvfb stack | Unchanged except a hard-coded `DISPLAY=:0` | Own X server, WM-independent |
| Virtual monitor (evdi + x11vnc) | xrandr evdi | Hyprland headless output + `wayvnc` | xrandr is X11 |

## Approach

Steps 1–2 are independent of 3–7. Steps 3→4→5 are sequential. Steps 6–9 depend on step 3 only.

### 1. Packages and portal — `Makefile`, new `stow-files/xdg-desktop-portal/portals.conf`

- In `Makefile`, after the `i3:` target add:
  ```make
  hypr:
  	sudo nala install -y hyprland hyprland-dev hyprlock hypridle hyprpaper xdg-desktop-portal-hyprland waybar slurp wshowkeys wayvnc cpio cmake meson gcc
  hypr-setup: hypr stow
  	hyprpm add https://github.com/outfoxxed/hy3 && hyprpm reload
  ```
  Leave `i3:`, `bootstrap` untouched.
- Create `stow-files/xdg-desktop-portal/portals.conf` (→ `~/.config/xdg-desktop-portal/portals.conf`) so screenshots and screen sharing pick the Hyprland portal instead of the installed GNOME one (which needs gnome-shell):
  ```ini
  [preferred]
  default=gtk
  org.freedesktop.impl.portal.ScreenCast=hyprland
  org.freedesktop.impl.portal.Screenshot=hyprland
  ```
  This file is inert under i3 (the GNOME session does not run).

### 2. WM-agnostic helper — new `stow-files/i3/bin/wmctl` (i3 submodule)

Single helper for every script that today calls an i3- or X11-only command.

```bash
#!/usr/bin/env bash
# wmctl — run WM commands on i3 or Hyprland. Detected via HYPRLAND_INSTANCE_SIGNATURE.
hypr() { [ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ]; }

case "${1:-}" in
name)   hypr && echo hyprland || echo i3 ;;
workspace)  # $2 = workspace name
  hypr && hyprctl dispatch workspace "name:$2" >/dev/null || i3-msg workspace "$2" >/dev/null ;;
move-workspace-to-output)  # $2 = monitor name
  hypr && hyprctl dispatch movecurrentworkspacetomonitor "$2" >/dev/null || i3-msg move workspace to output "$2" >/dev/null ;;
move-window-to-output)  # $2 = monitor name
  hypr && hyprctl dispatch movewindow "mon:$2" >/dev/null || i3-msg move window to output "$2" >/dev/null ;;
active-window-pid)
  hypr && hyprctl -j activewindow | jq -r .pid || xdotool getwindowfocus getwindowpid ;;
lock)  # $2.. = i3lock arguments (ignored on Hyprland)
  hypr && hyprlock || i3lock "${@:2}" ;;
exit)  hypr && hyprctl dispatch exit || i3-msg exit ;;
monitors)  # prints "<name> <primary|external>" per active monitor
  if hypr; then
    hyprctl -j monitors | jq -r '.[] | "\(.name) \(if (.name|startswith("eDP")) then "primary" else "external" end)"'
  else
    xrandr | awk '/ connected/ && /primary/ {print $1" primary"; next} / connected/ {print $1" external"}'
  fi ;;
*) echo "wmctl: unknown verb '$1'" >&2; exit 1 ;;
esac
```

`chmod +x wmctl`. Callers resolve it as `"$(dirname "$(readlink -f "$0")")/wmctl"`.

### 3. Make existing i3 scripts WM-aware (i3 submodule `bin/`)

| Script | Edit |
| --- | --- |
| `i3-actions` | Replace the `XRANDR_TMP` block (lines 3–7) with `wmctl="$(dirname "$(readlink -f "$0")")/wmctl"`, `PRIMARY_DEVICE=$("$wmctl" monitors \| awk '$2=="primary"{print $1}')`, `EXTERNAL_DEVICE=$("$wmctl" monitors \| awk '$2=="external"{print $1; exit}')`. `i3-msg move workspace to output "$X"` → `"$wmctl" move-workspace-to-output "$X"` (2 cases); `i3-msg move window to output "$X"` → `"$wmctl" move-window-to-output "$X"` (2 cases); `i3-msg workspace "N:x"` → `"$wmctl" workspace "N:x"` (in `default-layout` and `settings-workspace`). `i3-window-toparent`: keep `i3-msg move window to parent` for i3; when `"$wmctl" name` = `hyprland` run `notify-send -u low -t 2000 Actions "move window to parent: not supported by hy3"`. `swapcaps`/`restorecaps`/`kbdlayoutintl`: wrap the `setxkbmap` line in `if [ "$("$wmctl" name)" = i3 ]`; add Hyprland branches: `swapcaps` → `hyprctl keyword input:kb_options caps:escape`; `restorecaps` → `hyprctl keyword input:kb_options caps:caps`; `kbdlayoutintl` → `hyprctl keyword input:kb_model pc105; hyprctl keyword input:kb_layout us; hyprctl keyword input:kb_variant altgr-intl`. `xclip` stays (works through XWayland) |
| `i3-logout` | In `lock()`: `i3lock ${LOCKWALL}` → `"$(dirname "$(readlink -f "$0")")/wmctl" lock ${LOCKWALL}`. In `logout)`: before the `i3-nagbar` line add `[ "$(…/wmctl name)" = hyprland ] && hyprctl dispatch exit` (same `wmctl` path resolution as above) |
| `i3-mappings` | At top: `if [ "$(…/wmctl name)" = hyprland ]; then` build `mapping=$(grep -h '^bind = ' ~/.config/hypr/conf.d/*.conf \| sed -E 's/^bind = ([A-Z_]+), ([^,]+), exec, [^ ]*hypr-rebind [^ ]+ (.*)$/\1+\2  \3/' \| grep '  ' \| rofi -threads 0 -width 100 -dmenu -i -p Mappings)`; on non-empty selection run `hyprctl dispatch "${mapping#*  }"`; `exit`. Keep the existing i3 path after `fi` |
| `i3-monitor-switcher` | First lines: `[ "$(…/wmctl name)" = hyprland ] && exec "$HOME/.config/hypr/bin/hypr-monitor-switcher"`. i3 path unchanged |
| `i3-settings` | Wrap lines 5–19 (`TRACKPAD_ID` … `setxkbmap`) in `if [ "$("$(dirname "$(readlink -f "$0")")/wmctl" name)" = i3 ]; then … fi`. Kanata restart, espanso stop, `DETAIL` notification, backlight `chmod` stay unconditional |
| `i3-virtual-display` | Delete both `export DISPLAY=:0` lines (the session's inherited `DISPLAY` is correct on both WMs) |
| `i3-actions` screenkey entries | `screenkey-selection` case: `notify-send -u low -t 1000 Screenkey "Region selection is not available with wshowkeys"` when on Hyprland (handled inside `hypr-screenkey`, step 8) |

Unchanged (already WM-neutral): `i3-pass`, `i3-rpa`, `i3-pactl`, `i3-volume`, `i3-input-volume`, `i3-brightness`, `i3-plane-mode`, `i3-finder`, `i3-launcher`, `i3-network-manager`, `i3-bluetooth-manager`, `i3-services`, `i3-voice-notes`, `i3-screenshot`, `i3-battery-monitor(-watcher)`, `i3-rebindsym`, `i3-bar`, `i3-toggle-polybar.sh`.

### 4. New stow package `stow-files/hypr/` → `~/.config/hypr/`

Files: `hyprland.conf`, `conf.d/05_windows.conf`, `conf.d/20_keybinds.conf`, `conf.d/21_modes.conf`, `hyprlock.conf`, `hypridle.conf`, `hyprpaper.conf`, `bin/` scripts from step 5. Shell scripts: `#!/usr/bin/env bash`, `set -euo pipefail`, shellcheck-clean.

`hyprland.conf`:

```ini
$mainMod = SUPER
$bin     = ~/.config/i3/bin
$hyprbin = ~/.config/hypr/bin

monitor = , preferred, auto, 1

permission = /usr/(bin|local/bin)/hyprpm, plugin, allow

general {
    layout = hy3
    gaps_in = 0
    gaps_out = 0
    border_size = 2
    col.active_border = rgb(F0C674)
    col.inactive_border = rgb(78824B)
    focus_on_activate = true
    resize_on_border = true
    font_family = Fira Code
}

plugin {
    hy3 {
        tabs {
            height = 22
            text_font = Fira Code
            text_height = 14
        }
    }
}

decoration {
    rounding = 0
    blur { enabled = false }
    drop_shadow = false
}

animations { enabled = false }

input {
    kb_layout = us
    kb_variant = altgr-intl
    kb_options = caps:escape
    repeat_delay = 200
    repeat_rate = 60
    follow_mouse = 0
    touchpad { tap-to-click = true }
}

binds {
    allow_workspace_cycles = true
    workspace_center_on = 1
}

misc {
    disable_hyprland_logo = true
    disable_splash_rendering = true
}

source = ~/.config/hypr/conf.d/05_windows.conf
source = ~/.config/hypr/conf.d/20_keybinds.conf
source = ~/.config/hypr/conf.d/21_modes.conf

exec-once = hyprpm reload -n
exec-once = dbus-update-activation-environment --all
exec-once = systemctl --user import-environment WAYLAND_DISPLAY DISPLAY XDG_CURRENT_DESKTOP HYPRLAND_INSTANCE_SIGNATURE
exec-once = hyprpaper
exec-once = hypridle
exec-once = $hyprbin/hypr-settings
exec-once = $bin/i3-battery-monitor-watcher $bin
exec-once = $hyprbin/hypr-bar
exec-once = nm-applet
exec-once = blueman-applet
exec-once = pasystray
exec-once = systemctl --user start ulauncher.service
exec-once = flameshot
```

- Colours come from i3 `10_theme.config`: focused border `$primary #F0C674`, unfocused child border `#78824B`.
- `input` block replaces `i3-settings`' xinput/xmodmap/xset/setxkbmap lines (`xset r rate 200 60`, caps→Escape, `us altgr-intl`, touchpad tap).
- Not started on Hyprland: picom, feh, xss-lock, xautolock, `i3-settings`, `i3-bar`.
- `i3lock` wallpaper `/usr/share/backgrounds/warty-final-ubuntu.png` is used by hyprlock (below).

`hyprpaper.conf` (i3: `feh --bg-scale /usr/share/backgrounds/ubuntu-default-greyscale-wallpaper.png`):

```ini
preload = /usr/share/backgrounds/ubuntu-default-greyscale-wallpaper.png
wallpaper = , /usr/share/backgrounds/ubuntu-default-greyscale-wallpaper.png
```

`hyprlock.conf`:

```ini
background {
    monitor =
    path = /usr/share/backgrounds/warty-final-ubuntu.png
}
input-field {
    monitor =
    size = 300, 50
    outline_thickness = 2
    font_size = 14
    font_family = Fira Code
    placeholder_text =
    position = 0, -20
    halign = center
    valign = center
    font_color = rgb(C5C8C6)
    inner_color = rgb(282A2E)
    outer_color = rgb(F0C674)
}
```

`hypridle.conf` (i3: `xautolock -time 3 -notify 30`, `xss-lock --transfer-sleep-lock`):

```ini
general {
    lock_cmd = pidof hyprlock || hyprlock
    before_sleep_cmd = loginctl lock-session
    after_sleep_cmd = hyprctl dispatch dpms on
}
listener {
    timeout = 150
    on-timeout = notify-send -u critical -t 10000 -- "LOCKING screen in 30 seconds"
}
listener {
    timeout = 180
    on-timeout = loginctl lock-session
}
```

`conf.d/05_windows.conf` — i3 `assign`/`for_window` translated (0.53 syntax, RE2):

```ini
# i3: assign [class=…] $wsN
windowrule = workspace name:2:browser, match:class ^Firefox$
windowrule = workspace name:3:three,   match:class ^Slack$
windowrule = workspace name:4:teams,   match:class ^Teams$, match:title negative:Notification
windowrule = workspace name:10:etc,    match:class ^blueman$
windowrule = workspace name:8:remote,  match:class (?i)^libreoffice
windowrule = workspace name:8:remote,  match:class ^VirtualBox.*$
windowrule = workspace name:8:remote,  match:class ^org\.remmina\.Remmina$
windowrule = workspace name:9,         match:class ^zoom$
windowrule = workspace name:9,         match:title ^Zoom Meeting$
windowrule = workspace name:7:seven,   match:title ^Playwright Test$

# i3: floating enable sticky enable → float + pin
windowrule = float pin, match:title ^Microsoft Teams Notification$
windowrule = float pin, match:title ^(stt-notes|catnip|btop|polybar-popup)$
windowrule = float pin, match:title ^(Open Files?|Save As?.*|File Operation Progress)$
windowrule = float pin, match:class ^(info|Mate-color-select|gcolor2|timesup|QtPass|GtkFileChooserDialog|file_progress)$
# i3: floating enable
windowrule = float, match:title ^(Preferences|Page Info)$
windowrule = float, match:class ^simplescreenrecorder$
windowrule = float, match:class ^protonvpn-app$
windowrule = float, match:class ^re\.sonny\.Junction$
windowrule = float, match:class ^qBittorrent$, match:modal true
windowrule = float border_size 0 move 1800 50, match:title ^AI Subscriptions$
windowrule = float border_size 0 move 200 50,  match:title ^org\.omarchy\.tui
windowrule = tile, match:title ^Playwright Test$
# Hyprland-only: rofi menus and the scratchpad
windowrule = float center border_size 0, match:class ^rofi$
windowrule = float center, match:workspace special
# i3: for_window [floating] move position center — last, so every floating window is centred
windowrule = center, match:float true
```

- i3 `window_role` has no Wayland equivalent; roles were mapped to window titles (`Preferences`, `Page Info`, `Open Files`, `File Operation Progress`) and `modal` (qBittorrent pop-up). `window_type=dialog|menu` windows float by default in Hyprland.
- i3 `no_focus [window_role="pop-up"]` and `for_window [class="Polybar"]`: dropped (no roles; no polybar).

`conf.d/20_keybinds.conf` — every WM bind runs through `hypr-rebind` so keymap stats keep working (same as `i3-rebindsym` today). Lines below are literal.

```ini
# launcher dialogs
bind = $mainMod, Return, exec, kitty
bind = $mainMod, d, exec, $bin/i3-launcher
bind = $mainMod SHIFT, d, exec, $hyprbin/hypr-window-switcher
bind = $mainMod SHIFT, f, exec, $bin/i3-finder
bind = $mainMod SHIFT, semicolon, exec, $bin/i3-mappings
bind = $mainMod SHIFT, z, exec, $bin/i3-pass
bind = $mainMod SHIFT, a, exec, $bin/i3-actions
bind = $mainMod, grave, exec, $hyprbin/hypr-toggle-bar top
bind = $mainMod SHIFT, grave, exec, $hyprbin/hypr-toggle-bar all
bind = $mainMod CTRL SHIFT, l, exec, hyprlock
bind = $mainMod SHIFT, p, exec, $bin/i3-logout -i /usr/share/backgrounds/warty-final-ubuntu.png

# scratchpad
bind = $mainMod SHIFT, minus, movetoworkspace, special
bind = $mainMod, minus, togglespecialworkspace

# screenshots
bind = CTRL SHIFT, 4, exec, $bin/i3-screenshot launcher
bind = CTRL SHIFT, 5, exec, $bin/i3-screenshot gui
bind = CTRL SHIFT, 6, exec, $bin/i3-screenshot screen
bind = CTRL SHIFT, 7, exec, $bin/i3-screenshot full

# focus (i3: h left, j down, k up, l right)
bind = $mainMod, h, exec, $hyprbin/hypr-rebind $mainMod+h hy3:movefocus l
bind = $mainMod, j, exec, $hyprbin/hypr-rebind $mainMod+j hy3:movefocus d
bind = $mainMod, k, exec, $hyprbin/hypr-rebind $mainMod+k hy3:movefocus u
bind = $mainMod, l, exec, $hyprbin/hypr-rebind $mainMod+l hy3:movefocus r
bind = $mainMod, Left,  exec, $hyprbin/hypr-rebind $mainMod+Left  hy3:movefocus l
bind = $mainMod, Down,  exec, $hyprbin/hypr-rebind $mainMod+Down  hy3:movefocus d
bind = $mainMod, Up,    exec, $hyprbin/hypr-rebind $mainMod+Up    hy3:movefocus u
bind = $mainMod, Right, exec, $hyprbin/hypr-rebind $mainMod+Right hy3:movefocus r

# move window
bind = $mainMod SHIFT, h, exec, $hyprbin/hypr-rebind $mainMod+Shift+h hy3:movewindow l
bind = $mainMod SHIFT, j, exec, $hyprbin/hypr-rebind $mainMod+Shift+j hy3:movewindow d
bind = $mainMod SHIFT, k, exec, $hyprbin/hypr-rebind $mainMod+Shift+k hy3:movewindow u
bind = $mainMod SHIFT, l, exec, $hyprbin/hypr-rebind $mainMod+Shift+l hy3:movewindow r
bind = $mainMod SHIFT, Left,  exec, $hyprbin/hypr-rebind $mainMod+Shift+Left  hy3:movewindow l
bind = $mainMod SHIFT, Down,  exec, $hyprbin/hypr-rebind $mainMod+Shift+Down  hy3:movewindow d
bind = $mainMod SHIFT, Up,    exec, $hyprbin/hypr-rebind $mainMod+Shift+Up    hy3:movewindow u
bind = $mainMod SHIFT, Right, exec, $hyprbin/hypr-rebind $mainMod+Shift+Right hy3:movewindow r

# splits, layouts, fullscreen
bind = $mainMod CTRL, h, hy3:makegroup, h
bind = $mainMod CTRL, v, hy3:makegroup, v
bind = $mainMod, f, fullscreen, 0
bind = $mainMod, s, hy3:makegroup, tab
bind = $mainMod, w, hy3:makegroup, tab
bind = $mainMod, e, hy3:changegroup, opposite
bind = $mainMod SHIFT, apostrophe, exec, notify-send -u low -t 2000 Hyprland "move window to parent: not supported by hy3"
bind = $mainMod SHIFT, space, togglefloating
bind = $mainMod, a, hy3:changefocus, raise
bind = $mainMod, z, hy3:changefocus, lower
bind = $mainMod, c, centerwindow
bind = $mainMod, n, exec, $hyprbin/hypr-rename-workspace
bindm = $mainMod, mouse:272, movewindow
bindm = $mainMod, mouse:273, resizewindow

# workspaces
bind = $mainMod, 1, exec, $hyprbin/hypr-rebind $mainMod+1 workspace name:1:term
bind = $mainMod, 2, exec, $hyprbin/hypr-rebind $mainMod+2 workspace name:2:browser
bind = $mainMod, 3, exec, $hyprbin/hypr-rebind $mainMod+3 workspace name:3:three
bind = $mainMod, 4, exec, $hyprbin/hypr-rebind $mainMod+4 workspace name:4:teams
bind = $mainMod, 5, exec, $hyprbin/hypr-rebind $mainMod+5 workspace name:5:five
bind = $mainMod, 6, exec, $hyprbin/hypr-rebind $mainMod+6 workspace name:6:six
bind = $mainMod, 7, exec, $hyprbin/hypr-rebind $mainMod+7 workspace name:7:seven
bind = $mainMod, 8, exec, $hyprbin/hypr-rebind $mainMod+8 workspace name:8:remote
bind = $mainMod, 9, exec, $hyprbin/hypr-rebind $mainMod+9 workspace name:9
bind = $mainMod, 0, exec, $hyprbin/hypr-rebind $mainMod+0 workspace name:10:etc
bind = $mainMod SHIFT, 1, exec, $hyprbin/hypr-rebind $mainMod+Shift+1 hy3:movetoworkspace, name:1:term
bind = $mainMod SHIFT, 2, exec, $hyprbin/hypr-rebind $mainMod+Shift+2 hy3:movetoworkspace, name:2:browser
bind = $mainMod SHIFT, 3, exec, $hyprbin/hypr-rebind $mainMod+Shift+3 hy3:movetoworkspace, name:3:three
bind = $mainMod SHIFT, 4, exec, $hyprbin/hypr-rebind $mainMod+Shift+4 hy3:movetoworkspace, name:4:teams
bind = $mainMod SHIFT, 5, exec, $hyprbin/hypr-rebind $mainMod+Shift+5 hy3:movetoworkspace, name:5:five
bind = $mainMod SHIFT, 6, exec, $hyprbin/hypr-rebind $mainMod+Shift+6 hy3:movetoworkspace, name:6:six
bind = $mainMod SHIFT, 7, exec, $hyprbin/hypr-rebind $mainMod+Shift+7 hy3:movetoworkspace, name:7:seven
bind = $mainMod SHIFT, 8, exec, $hyprbin/hypr-rebind $mainMod+Shift+8 hy3:movetoworkspace, name:8:remote
bind = $mainMod SHIFT, 9, exec, $hyprbin/hypr-rebind $mainMod+Shift+9 hy3:movetoworkspace, name:9
bind = $mainMod SHIFT, 0, exec, $hyprbin/hypr-rebind $mainMod+Shift+0 hy3:movetoworkspace, name:10:etc
bind = $mainMod, Tab, workspace, e+1
bind = $mainMod SHIFT, Tab, workspace, e-1

# session
bind = $mainMod SHIFT, q, killactive
bind = $mainMod ALT, q, forcekillactive
bind = $mainMod SHIFT, c, exec, hyprctl reload
bind = $mainMod SHIFT, r, exec, hyprctl reload

# system dialogs
bind = $mainMod SHIFT, m, exec, $bin/i3-monitor-switcher ~/.config/i3
bind = $mainMod SHIFT, n, exec, $bin/i3-network-manager ~/.config/i3
bind = $mainMod SHIFT, b, exec, $bin/i3-bluetooth-manager ~/.config/i3
bind = $mainMod SHIFT, v, exec, $bin/i3-pactl

# media keys
bind = , XF86AudioRaiseVolume, exec, pactl set-sink-volume @DEFAULT_SINK@ +10% && $bin/i3-volume
bind = , XF86AudioLowerVolume, exec, pactl set-sink-volume @DEFAULT_SINK@ -10% && $bin/i3-volume
bind = , XF86AudioMute, exec, pactl set-sink-mute @DEFAULT_SINK@ toggle && $bin/i3-volume
bind = , XF86AudioMicMute, exec, pactl set-source-mute @DEFAULT_SOURCE@ toggle
bind = , XF86AudioPrev, exec, pactl set-source-mute @DEFAULT_SOURCE@ toggle && sleep 0.2s && $bin/i3-input-volume
bind = , XF86AudioPlay, exec, pactl set-source-volume @DEFAULT_SOURCE@ -10% && $bin/i3-input-volume
bind = , XF86AudioPause, exec, pactl set-source-volume @DEFAULT_SOURCE@ -10% && $bin/i3-input-volume
bind = , XF86AudioNext, exec, pactl set-source-volume @DEFAULT_SOURCE@ +10% && $bin/i3-input-volume
bind = , XF86MonBrightnessUp, exec, $bin/i3-brightness -A 2
bind = , XF86MonBrightnessDown, exec, $bin/i3-brightness -U 2
bind = , XF86RFKill, exec, $bin/i3-plane-mode

# notifications
bind = $mainMod SHIFT, period, exec, dunstctl action
bind = $mainMod, space, exec, dunstctl close
bind = CTRL SHIFT, space, exec, dunstctl close-all
bind = CTRL, grave, exec, dunstctl history-pop
```

- i3 `move container to workspace` does not follow the window → `hy3:movetoworkspace` without `follow`.
- i3 `workspace next`/`prev` iterate existing workspaces → `e+1`/`e-1`.
- i3 `kill -9 $(xdotool …pid)` → `forcekillactive` (SIGKILL on the active window).
- The i3 `killall -SIGUSR1 i3status` refresh is dropped (no i3status).

`conf.d/21_modes.conf` — i3 modes as submaps (repeat a bind line to chain dispatchers):

```ini
# i3 mode_system: $mod+BackSpace
bind = $mainMod, BackSpace, submap, system
submap = system
bind = , l, exec, hyprlock
bind = , l, submap, reset
bind = , e, exit
bind = , s, exec, systemctl suspend
bind = , s, submap, reset
bind = , h, exec, systemctl hibernate
bind = , h, submap, reset
bind = , r, exec, systemctl reboot
bind = , Ctrl+s, exec, systemctl poweroff -i
bind = , Return, submap, reset
bind = , Escape, submap, reset
submap = reset

# i3 mode_resize: $mod+r
bind = $mainMod, r, submap, resize
submap = resize
binde = , h, resizeactive, -40 0
binde = , j, resizeactive, 0 40
binde = , k, resizeactive, 0 -40
binde = , l, resizeactive, 40 0
binde = , Left,  resizeactive, -40 0
binde = , Down,  resizeactive, 0 40
binde = , Up,    resizeactive, 0 -40
binde = , Right, resizeactive, 40 0
bind = , Return, submap, reset
bind = , Escape, submap, reset
bind = $mainMod, r, submap, reset
submap = reset
```

- i3 `10 px or 10 ppt` → 40 px per key press (one step per press; `binde` repeats while held).
- i3 `resize` mode key mapping is kept as is (j grows height, k shrinks).

### 5. `stow-files/hypr/bin/` scripts

| File | Behaviour |
| --- | --- |
| `hypr-rebind` | `usage: hypr-rebind <key-label> <dispatcher> [args…]`. Append to `$HOME/.keymap-stats.i3.log` (same file the i3 `Makefile` `show-stats` target reads): `[$(date -Iseconds)][debug][$key $*]` and `[$(date -Iseconds)][key:$key][$*]`. If `$1` (dispatcher) is `workspace`, argument count is 2, and `$(hyprctl -j activeworkspace \| jq -r .name)` equals the target name after `name:` → set dispatcher args to `workspace previous` (reproduces i3 `workspace_auto_back_and_forth`). Then `hyprctl dispatch "$@" >/dev/null` |
| `hypr-bar` | `pkill -x waybar || true`; wait while `pgrep -x waybar`; then `waybar -c ~/.config/waybar/config.jsonc >/tmp/waybar.log 2>&1 &` and `waybar -c ~/.config/waybar/overlay.jsonc >/tmp/waybar-overlay.log 2>&1 &` |
| `hypr-toggle-bar` | `top` → `pkill -USR1 -f 'waybar -c .*overlay\.jsonc'`; `all` → `pkill -USR1 -x waybar`. Waybar's default SIGUSR1 action is toggle visibility |
| `hypr-settings` | Same tail as `i3-settings`: `systemctl --user restart kanata.service`, `kanata_detail=$(systemctl --user status kanata.service \| grep Active)`, `systemctl --user stop espanso.service`, `espans_detail=…`, `notify-send "[Hyprland] Settings applied "<same DETAIL string>`; then `sudo chmod a+w /sys/class/backlight/intel_backlight/brightness` |
| `hypr-rename-workspace` | `name=$(rofi -dmenu -p 'New name for this workspace: ')`; empty → `exit 0`; else `hyprctl dispatch renameworkspace "$(hyprctl -j activeworkspace \| jq -r .id)" "$name"` |
| `hypr-window-switcher` | `list=$(hyprctl -j clients \| jq -r '.[] \| select(.mapped == true) \| "\(.address)\t\(.class): \(.title)"')`; `pick=$(printf '%s\n' "$list" \| rofi -dmenu -i -matching fuzzy -p Windows)`; empty → exit 0; `addr=$(printf '%s\n' "$list" \| grep -F "$pick" \| head -1 \| cut -f1)`; `hyprctl dispatch focuswindow "address:$addr"` |
| `hypr-monitor-switcher` | See below |
| `hypr-screenkey` | `menu="bottom: Show keys at the bottom\ntop: Show keys at the top\nstop: Kill current wshowkeys (pid:$(pgrep -x wshowkeys))"`; `rofi -width 500 -dmenu -p Screenkey:`; `bottom` → `pkill -x wshowkeys \|\| true; wshowkeys -b &`; `top` → `pkill -x wshowkeys \|\| true; wshowkeys -t &`; `stop` → `pkill -x wshowkeys`; other → `notify-send -u critical -t 3000 Screenkey "Unknown action: $action"`. i3's `bottom-secondary` (second monitor) and region selection have no wshowkeys equivalent |

`hypr-monitor-switcher` (bash + jq; same two-step rofi menu as `rofi-monitor-selector`):

1. `all=$(hyprctl -j monitors all)`; active monitors = entries where `.disabled` is false. Menu 1: each monitor as `NAME` (`*` suffix when `.focused`) → `rofi -dmenu -i -p 'Select output' -theme ~/.config/rofi/monitor-switcher.rasi`. Cancel/empty → exit 0.
2. Menu 2, with `others` = active monitors other than the chosen one:
   - chosen monitor currently disabled: entries `Alone`, plus `Right of T`, `Left of T`, `Above T`, `Below T` for each `T` in `others`.
   - chosen monitor currently enabled: entries `Disable`, `Alone`, `Primary`, plus the four relative entries for each `T` in `others`.
3. Build one `monitor=` line per monitor and apply with `hyprctl --batch` (`keyword monitor "<line>"` each), then `hyprctl reload`:
   - `Disable` → chosen `NAME,disable`; others unchanged.
   - `Alone` → chosen `NAME,preferred,0x0,1`; every other active monitor `NAME,disable`.
   - `Primary` → no monitor changes; `hyprctl dispatch focusmonitor NAME`.
   - relative → chosen `NAME,preferred,XxY,1` where, with `cw = C.width/C.scale`, `ch = C.height/C.scale`, `tw = T.width/T.scale`, `th = T.height/T.scale`: left = `(T.x - cw)x(T.y)`, right = `(T.x + tw)x(T.y)`, above = `(T.x)x(T.y - ch)`, below = `(T.x)x(T.y + th)`; each other active monitor re-emitted unchanged as `NAME,preferred,T.x x T.y,T.scale`.
   - Unchanged values are integers printed with `jq` `floor`.

### 6. hy3 plugin

- Install (also wired into `make hypr-setup`, step 1): `hyprpm add https://github.com/outfoxxed/hy3` then `hyprpm reload`.
- Check: `hyprpm list` shows `hy3` enabled; `hyprctl plugins` lists `hy3`. If `hyprpm add` builds a tag that does not match `hyprctl version` (0.53.3), run `hyprpm remove hy3` and `hyprpm add https://github.com/outfoxxed/hy3 --branch hl0.53.0.1` (confirm the flag name with `hyprpm add -h`).
- After every Hyprland package upgrade: `hyprpm update` (add `-f` if headers changed) and re-check `hyprctl plugins`.

### 7. Waybar replaces polybar — new `stow-files/waybar/` → `~/.config/waybar/`

Files: `config.jsonc` (three bars), `overlay.jsonc` (one bar), `style.css`. Polybar stays for the i3 session; its scripts are reused.

`config.jsonc`:

```jsonc
[
{   // polybar bar/main
    "name": "bottom-left", "output": ["eDP-1"], "position": "bottom", "height": 24,
    "width": "48%", "margin-right": "52%", "margin-bottom": 4,
    "modules-left": ["hyprland/workspaces"]
},
{   // polybar bar/right
    "name": "bottom-right", "output": ["eDP-1"], "position": "bottom", "height": 24,
    "width": "50%", "margin-left": "50%", "margin-bottom": 4,
    "modules-right": ["disk", "pulseaudio", "hyprland/language", "memory", "cpu", "network", "battery", "clock", "tray"]
},
{   // polybar bar/external
    "name": "external", "output": ["!eDP-1"], "position": "bottom", "height": 24,
    "modules-left": ["hyprland/workspaces"],
    "modules-right": ["disk", "pulseaudio", "hyprland/language", "memory", "cpu", "network", "battery", "clock"]
},
{   "hyprland/workspaces": {
        "format": "{name}", "format-window-separator": " ",
        "persistent-workspaces": {"*": ["1:term", "2:browser", "3:three", "4:teams", "5:five", "6:six", "7:seven", "8:remote", "9", "10:etc"]},
        "on-scroll-up": "hyprctl dispatch workspace e+1",
        "on-scroll-down": "hyprctl dispatch workspace e-1"
    },
    "disk": {"/": {"interval": 25, "format": "<span foreground='#F0C674'>/</span> {percentage_used}%"}},
    "pulseaudio": {"format-volume-prefix": "VOL ", "format-volume": "{volume}%", "format-muted": "muted", "scroll-step": 10, "on-click-right": "pavucontrol"},
    "hyprland/language": {"format-en": "us"},
    "memory": {"interval": 2, "format": "RAM {percentage}%"},
    "cpu": {"interval": 2, "format": "CPU {load}%"},
    "network": {"interval": 5, "format-connected": "<span foreground='#F0C674'>SSID</span> {essid}", "format-disconnected": "<span foreground='#707880'>disconnected</span>"},
    "battery": {"interval": 5, "bat": "BAT1", "adapter": "ACAD", "states": {"full": 90, "warning": 15},
        "format-charging": "⚡ {capacity}%", "format-discharging": "{icon} {capacity}%", "format-full": "100%",
        "format-icons": ["", "", "", "", ""]},
    "clock": {"interval": 1, "format": "{:%H:%M}", "tooltip-format": "{:%Y-%m-%d %H:%M:%S}"},
    "tray": {"icon-size": 16, "spacing": 4}
}
]
```

Battery `format-icons` values: copy the five battery glyphs from polybar `ramp-capacity-0..4` in `stow-files/i3/polybar/config.ini` lines 480–484 (Nerd Font glyphs, not reproduced here). `xkeyboard` → `hyprland/language`; `date-alt` becomes the clock tooltip.

`overlay.jsonc` (polybar `bar/top`, drawn over windows like `override-redirect = true`):

```jsonc
{   "name": "top-overlay", "output": ["eDP-1"], "position": "top", "layer": "top", "exclusive": false,
    "height": 15, "width": "30%", "margin-left": "70%", "margin-top": 5,
    "modules-right": ["custom/agents-monitor", "memory", "cpu", "custom/cpu-load", "custom/network-traffic", "custom/battery"],
    "memory": {"interval": 2, "format": "<span foreground='#F0C674'>RAM</span> {percentage}%"},
    "cpu": {"interval": 2, "format": "<span foreground='#F0C674'>CPU</span> {load}%"},
    "custom/agents-monitor": {"exec": "BAR_BACKEND=waybar ~/.config/polybar/scripts/agents-monitor.sh", "return-type": "json",
        "on-click-left": "bash ~/.config/polybar/scripts/agents-monitor-notify-send.sh",
        "on-click-right": "bash ~/.config/polybar/scripts/agents-monitor-popup.sh"},
    "custom/cpu-load": {"exec": "BAR_BACKEND=waybar ~/.config/polybar/scripts/cpu-load.sh", "return-type": "json",
        "on-click-left": "pkill -USR1 -f 'polybar/scripts/cpu-load.sh'"},
    "custom/network-traffic": {"exec": "BAR_BACKEND=waybar ~/.config/polybar/scripts/network-traffic.sh", "return-type": "json",
        "on-click-right": "bash ~/.config/polybar/scripts/network-monitor-popup.sh"},
    "custom/battery": {"exec": "BAR_BACKEND=waybar ~/.config/polybar/scripts/battery.sh", "return-type": "json",
        "on-click-left": "pkill -USR1 -f 'polybar/scripts/battery.sh'",
        "on-click-right": "bash ~/.config/polybar/scripts/network-monitor-popup.sh"}
}
```

- No `interval` on custom modules: the scripts loop themselves (waybar keeps a looping `exec` running).
- Click actions mirror polybar `click-left`/`click-right`; `kill -USR1 %pid%` becomes `pkill -USR1 -f <script>`.

`style.css` (colours from polybar `[colors]`; bar names from `"name"`):

```css
* {
    font-family: "Fira Code", "FiraMono Nerd Font";
    font-weight: bold;
    font-size: 13px;
    min-height: 0;
}
window#waybar {
    background: rgba(40, 42, 46, 0.67);
    color: #C5C8C6;
    border: 2px solid #d3869b;
    border-radius: 12px;
}
window#waybar.bottom-right { border-width: 1px; }
window#waybar.external { border: none; border-radius: 6px; font-size: 11px; }
window#waybar.top-overlay { background: rgba(17, 40, 42, 0.07); border-width: 1px; font-size: 12px; }
#workspaces button { padding: 0 3px; color: #C5C8C6; background: transparent; border: none; }
#workspaces button.current { color: #ffffff; background: #3f3f3f; border-bottom: 2px solid #fba922; }
#workspaces button.persistent { color: #707880; }
#workspaces button.urgent { color: #000000; background: #bd2c40; }
#disk, #pulseaudio, #language, #memory, #cpu, #network, #battery, #clock, #tray,
#custom-agents-monitor, #custom-cpu-load, #custom-network-traffic, #custom-battery { padding: 0 4px; }
```

Scripts in `stow-files/polybar/scripts/` (kept in place; shared by both bars):

- New `stow-files/polybar/scripts/_bar.sh`:
  ```bash
  # Colour helper shared by polybar and waybar. Set BAR_BACKEND=waybar for waybar.
  colour() {
      if [[ "${BAR_BACKEND:-}" == waybar ]]; then printf '<span foreground="%s">%s</span>' "$1" "$2"
      else printf '%%{F%s}%s%%{F-}' "$1" "$2"; fi
  }
  bar_emit() {
      if [[ "${BAR_BACKEND:-}" == waybar ]]; then jq -Rn --arg t "$1" '{text: $t}'
      else echo "$1"; fi
  }
  ```
- `agents-monitor.sh`: source `_bar.sh` (same directory as the script). In the `jq` template replace `"\(.ts)|%{F\($color)}\($icon)%{F-}"` with `"\(.ts)|\($color)|\($icon)"`; in the bash loop read `ts color glyph` and append `"$(colour "$color" "$glyph")"`; final `echo "$result"` → `bar_emit "$result"`.
- `cpu-load.sh`, `battery.sh`: source `_bar.sh`; in `colorize_value` replace `echo -n "%{F${bar_used_foreground_N}}${text}%{F-}"` with `colour "$bar_used_foreground_N" "$text"`; replace the final `echo` of each loop iteration with `bar_emit`.
- `network-traffic.sh`: final `echo "↓… ↑… ${signal}%"` → `bar_emit "↓… ↑… ${signal}%"`; source `_bar.sh`.
- With `return-type: json`, waybar renders `text` as Pango markup; under polybar the `%{F…}` tags are unchanged.

### 8. Keystroke overlay and remaining actions (i3 submodule `bin/i3-actions`)

- `screenkey-selection` → on Hyprland: `notify-send -u low -t 1000 Screenkey "Region selection is not available with wshowkeys"`.
- `screenkey-bottom` → `exec "$HOME/.config/hypr/bin/hypr-screenkey" bottom`; `screenkey-bottom-primary` → same; `screenkey` → `hypr-screenkey`; `screenkey-off` → `hypr-screenkey stop`. On i3 the existing `i3-screenkey` calls stay (branch on `wmctl name`).
- `virtual-monitors` / `virtual-display`: `i3-virtual-display` unchanged (step 3). The evdi/x11vnc `i3-virtual-monitor` menu entry shows on Hyprland: `notify-send -u low -t 2000 Actions "Virtual monitor: use hyprctl output HEADLESS-1 + wayvnc (not automated)"`.

### 9. process-compose

- `process-compose.yaml`, process `i3_bar`: `command: bash -c 'pidof -x i3 >/dev/null && exec polybar top || sleep infinity'` so it idles instead of restart-looping under Hyprland. No new process: the overlay bar is started by `hypr-bar`.

## Critical files & anchors

- `stow-files/i3/bin/i3-actions` — xrandr block lines 3–7; `i3-msg` cases; `setxkbmap` cases; screenkey cases.
- `stow-files/i3/bin/i3-logout` — `lock()` (`i3lock ${LOCKWALL}`), `logout)` case.
- `stow-files/i3/config.d/20_keybinds.config`, `21_modes_keybinds.config`, `05_windows.config` — source of truth for every bind/rule translated in step 4.
- `stow-files/polybar/config.ini` (live bar config) and `stow-files/polybar/scripts/{agents-monitor,cpu-load,battery,network-traffic}.sh` — module/colour source for step 7.
- `Makefile` — `i3:` target (line ~64) as pattern for `hypr:`; `process-compose.yaml` — `i3_bar`.

## Verification

Prerequisites: steps 1–4 done, `make stow`, then log out and pick **Hyprland** in SDDM (Hyprland cannot start inside the i3 session). Run from a kitty in that session.

Static checks (any session): `shellcheck stow-files/hypr/bin/* stow-files/i3/bin/wmctl stow-files/polybar/scripts/_bar.sh`; `jq -e . stow-files/waybar/overlay.jsonc` (after stripping comments) and `waybar -c stow-files/waybar/overlay.jsonc -s stow-files/waybar/style.css -l debug` for 2 s on the Hyprland session prints no config errors.

Per step, expected observable result:

1. `hyprctl version` → `Tag: v0.53.3`; `hyprctl plugins` → lists `hy3`; `hyprctl getoption general:layout` → `str: hy3`.
2. Back-and-forth: `Super+2`, `Super+3`, `Super+3` → view returns to `2:browser` (`hyprctl -j activeworkspace | jq -r .name`). `tail -2 ~/.keymap-stats.i3.log` shows `[key:$mainMod+3][workspace previous]`.
3. `Super+w` on two tiled kitty windows → tab bar with Fira Code titles; `Super+a` selects the whole container (hy3 highlight over both windows), `Super+z` returns to the single window.
4. Scratchpad: `Super+Shift+minus` hides the focused kitty; `Super+minus` shows it floating and centred.
5. `Super+Alt+q` on a kitty → window closes and `hyprctl clients` no longer lists it. `Super+n`, type `foo`, Enter → `hyprctl -j activeworkspace | jq -r .name` prints `foo`.
6. Idle lock: `hyprctl dispatch forceidle 200` → critical dunst notification then hyprlock with the Ubuntu wallpaper; unlock returns to the session. `loginctl lock-session` also locks.
7. Bars: bottom-left shows the ten names with `1:term` highlighted; bottom-right shows `/`, `VOL`, `us`, `RAM`, `CPU`, `SSID`, battery, clock, tray icons (nm-applet, blueman, pasystray). `Super+grave` hides/shows the top-right overlay; `Super+Shift+grave` hides/shows all bars. Scrolling on the workspaces module switches workspace. Clicking the overlay cpu-load module toggles its numbers.
8. Monitors (needs the external display connected): `Super+Shift+m` → rofi output list → `Alone` on the external monitor leaves only it enabled; re-run, choose `eDP-1`, `Right of DP-1` → both enabled, external left of the built-in; `hyprctl monitors` shows the new positions.
9. Screenshot: `Ctrl+Shift+5` → flameshot region UI over the whole screen; selecting a region saves a file and dunst shows "Open image". If the flameshot UI does not appear or captures black, apply the fallback under Assumptions.
10. Launcher: `Super+d` → ulauncher window appears and launches an app; `Super+Shift+d` → rofi lists the open windows and focuses the chosen one. `Super+Shift+z` pass menu and `Super+Shift+v` pactl menu open as today.
11. i3 regression: log back into the i3 session; `Super+Shift+a` → `i3-toprimary`, `Super+Shift+m` (monitor menu), `Super+n` (i3-input) and `Super+Shift+p` → `lock` behave as before; polybar bars render with colours unchanged.
12. Kanata: hold a key in kitty → characters repeat at a normal rate (no doubled repeats).

## Assumptions & contingencies

- hy3 has no stacked layout: `Super+s` is bound to tabbed, same as `Super+w`. Override: bind `Super+s` to `hy3:changegroup, tab` instead.
- No window title bars on tiled windows (Hyprland 0.53 has none); hy3 tab bars show titles.
- The bar mode indicator for resize/system modes is dropped (no IPC for submaps).
- `focus_on_window_activation focus` → `focus_on_activate = true`. If focus stealing becomes a problem, set it to `false` (urgent highlight instead).
- Keymap stats stay on every WM bind through an `exec` wrapper (as today).
- If hyprpm cannot build hy3 against `hyprland-dev` (missing header/version mismatch), install from the Hyprland source of the same tag: `git clone --branch v0.53.3 --recursive https://github.com/hyprwm/Hyprland ~/src/Hyprland && cmake -S ~/src/Hyprland -B ~/src/Hyprland/build -DCMAKE_BUILD_TYPE=Release && cmake --install ~/src/Hyprland/build` (headers only), then `hyprpm update -f`.
- If flameshot fails on Hyprland (verification 9), add `stow-files/hypr/bin/hypr-screenshot` and route `i3-screenshot` to it on Hyprland: `gui` → `f=$(mktemp -d)/shot.png; grim -g "$(slurp)" "$f" && swappy -f "$f"`; `screen` → `grim -o "$(hyprctl -j monitors | jq -r '.[]|select(.focused)|.name')"`; `full` → `grim`; `launcher` → rofi menu `Region / Screen / Full` calling those three; each saved path copied with `wl-copy` and announced with the existing dunstify "Open image" notification; add `slurp swappy` to `make hypr`.
- If ulauncher misbehaves on Wayland (verification 10), change the `Super+d` bind to `exec, rofi -show drun -show-icons -theme ~/.config/rofi/theme.rasi`.
- If dunst misrenders under Wayland, replace it with `swaync` (`swaync` daemon, `swaync-client -sw`, `-rs`, `-t` for the four dunstctl binds) and drop `dunstify` hints (`-h int:value`, `synchronous`) from `i3-brightness`, `i3-volume`, `i3-input-volume`, `i3-screenshot`.
- Kanata: key repeat is driven by Hyprland (`repeat_delay 200`, `repeat_rate 60`). If verification 12 shows doubled repeats, delete `linux-x11-repeat-delay-rate 300,45` from `~/.config/kanata/home-row-mod-simple.kbd` so only the compositor repeats.
- Waybar renders custom-module `text` as Pango markup only with `return-type: json`; if the overlay shows raw `<span>` tags, switch the four scripts to emit `{"text": …, "class": …}` and move the four colours into `style.css` classes.
- The virtual monitor (evdi/x11vnc) workflow is not ported in this plan; Hyprland's headless output + `wayvnc` is the documented replacement and is only notified about from the actions menu (step 8).
