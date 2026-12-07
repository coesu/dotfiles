local home = os.getenv("HOME") or "/home/lars"
local local_bin = home .. "/.local/bin"
local scripts_dir = local_bin
local terminal = local_bin .. "/term"
local menu = "rofi -matching fuzzy -case-smart -show drun"
local browser = "helium-browser"
local otp_list = os.getenv("DOTFILES_OTP_LIST") or home .. "/otp-list"
local screenshot_dir = os.getenv("DOTFILES_SCREENSHOT_DIR") or home .. "/Pictures/screenshots"

hl.config({
    general = {
        gaps_in = 0,
        gaps_out = 0,
        border_size = 2,
        col = {
            active_border = "rgba(83A598ff)",
            inactive_border = "rgba(1D2021ff)",
        },
        layout = "dwindle",
    },
    decoration = {
        rounding = 0,
    },
    animations = { enabled = false },
    render = {
        -- Switching to HDR on fullscreen briefly blanks the LG UltraGear.
        cm_auto_hdr = 0,
    },

    input = {
        kb_layout = "us,de",
        kb_variant = "altgr-intl",
        kb_options = "grp:caps_toggle",
        numlock_by_default = true,
        touchpad = {
            natural_scroll = true,
            scroll_factor = 0.5,
        },
        accel_profile = "flat",
        sensitivity = 0.0,
    },
    misc = {
        disable_hyprland_logo = true,
        disable_splash_rendering = true,
        mouse_move_enables_dpms = true,
        key_press_enables_dpms = true,
        enable_swallow = true,
        swallow_regex = "^(ghostty|foot|footclient)$",
    },
    xwayland = {
        force_zero_scaling = false,
    },
    group = {
        col = {
            border_active = "rgba(83A598ff)",
            border_inactive = "rgba(1D2021ff)",
        },
        groupbar = {
            col = {
                active = "rgba(83A598ff)",
                inactive = "rgba(1D2021ff)",
            },
        },
    },
    ecosystem = {
        no_update_news = true,
        no_donation_nag = true,
    },
})

dofile(home .. "/.config/hypr/bindings.lua")

local Mod = "SUPER"

local function sc(list)
    return table.concat(list, " + ")
end

local function bind(keys, dispatcher, description, opts)
    local bind_opts = {}
    if opts then
        for k, v in pairs(opts) do
            bind_opts[k] = v
        end
    end
    if description then
        bind_opts.description = description
    end
    hl.bind(keys, dispatcher, bind_opts)
end

bind(sc({ Mod, "Return" }), hl.dsp.exec_cmd(terminal), "Open terminal (foot)")
bind(sc({ Mod, "W" }), hl.dsp.exec_cmd(browser), "Open browser")
bind(sc({ Mod, "R" }), hl.dsp.exec_cmd(menu), "Open launcher")
bind(sc({ Mod, "S" }), hl.dsp.exec_cmd(scripts_dir .. "/status"), "Toggle Waybar")
bind(sc({ Mod, "F1" }), hl.dsp.exec_cmd(scripts_dir .. "/keybinds-overview"), "Show keybind overview")
bind(sc({ Mod, "D" }), hl.dsp.exec_cmd(local_bin .. "/rofi-hub"), "Open workflow hub")

bind(sc({ "ALT", "CTRL", "Y" }), hl.dsp.exec_cmd(terminal .. " -e ttyper -w 9"), "Open typing practice")
bind(sc({ "ALT", "CTRL", "B" }), hl.dsp.exec_cmd("blueman-manager"), "Open Bluetooth manager")

bind(sc({ Mod, "Q" }), hl.dsp.window.close(), "Close active window")
bind(sc({ Mod, "comma" }), hl.dsp.workspace.move({ monitor = "+1" }), "Move workspace to next monitor")

for i = 1, 10 do
    local key = i % 10 -- 10 maps to key 0
    bind(sc({ Mod, key }), hl.dsp.focus({ workspace = i }), "Switch to workspace " .. i)
    bind(
        sc({ Mod, "SHIFT", key }),
        hl.dsp.window.move({ workspace = i, follow = false }),
        "Move window to workspace " .. i
    )
end

bind(sc({ Mod, "F" }), hl.dsp.window.fullscreen(), "Toggle fullscreen")
bind(sc({ Mod, "Space" }), hl.dsp.window.float({ action = "toggle" }), "Toggle floating")

local dirs = {
    M = "left",
    I = "right",
    E = "up",
    N = "down",
    H = "left",
    L = "right",
    K = "up",
    J = "down",
}

local resize = {
    left  = { x = -50, y = 0 },
    right = { x = 50, y = 0 },
    up    = { x = 0, y = -50 },
    down  = { x = 0, y = 50 },
}

for key, dir in pairs(dirs) do
    bind(sc({ Mod, key }), hl.dsp.focus({ direction = dir }), "Focus " .. dir)
    bind(sc({ Mod, "CTRL", key }), hl.dsp.window.move({ direction = dir }), "Move window " .. dir)

    local delta = resize[dir]
    bind(
        sc({ Mod, "SHIFT", key }),
        hl.dsp.window.resize({ x = delta.x, y = delta.y, relative = true }),
        "Resize window " .. dir
    )
end

bind("ALT + TAB", hl.dsp.focus({ workspace = "previous" }), "Switch to previous workspace")

bind(Mod .. " + mouse:272", hl.dsp.window.drag(), "Drag window", { mouse = true })
bind(Mod .. " + mouse:273", hl.dsp.window.resize(), "Resize window", { mouse = true })

bind(
    "XF86AudioRaiseVolume",
    hl.dsp.exec_cmd("wpctl set-volume -l 1 @DEFAULT_AUDIO_SINK@ 5%+"),
    "Increase volume",
    { locked = true, repeating = true }
)
bind(
    "XF86AudioLowerVolume",
    hl.dsp.exec_cmd("wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-"),
    "Decrease volume",
    { locked = true, repeating = true }
)
bind(
    "XF86AudioMute",
    hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle"),
    "Toggle audio mute",
    { locked = true, repeating = true }
)
bind(
    "XF86AudioMicMute",
    hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle"),
    "Toggle microphone mute",
    { locked = true, repeating = true }
)
bind(
    "XF86MonBrightnessUp",
    hl.dsp.exec_cmd("brightnessctl -e4 -n2 set 5%+"),
    "Increase brightness",
    { locked = true, repeating = true }
)
bind(
    "XF86MonBrightnessDown",
    hl.dsp.exec_cmd("brightnessctl -e4 -n2 set 5%-"),
    "Decrease brightness",
    { locked = true, repeating = true }
)

-- Requires playerctl
bind("XF86AudioNext", hl.dsp.exec_cmd("playerctl next"), "Next media track", { locked = true })
bind("XF86AudioPause", hl.dsp.exec_cmd("playerctl play-pause"), "Play or pause media", { locked = true })
bind("XF86AudioPlay", hl.dsp.exec_cmd("playerctl play-pause"), "Play or pause media", { locked = true })
bind("XF86AudioPrev", hl.dsp.exec_cmd("playerctl previous"), "Previous media track", { locked = true })

bind(
    sc({ Mod, "CTRL", "SHIFT", "S" }),
    hl.dsp.exec_cmd([[grim -g "$(slurp)" - | swappy -f -]]),
    "Screenshot region and edit"
)
bind(
    sc({ Mod, "CTRL", "SHIFT", "C" }),
    hl.dsp.exec_cmd([[grim -g "$(slurp)" - | wl-copy]]),
    "Screenshot region to clipboard"
)
bind(
    sc({ Mod, "CTRL", "SHIFT", "Y" }),
    hl.dsp.exec_cmd([[mkdir -p "]] ..
        screenshot_dir .. [[" && grim -g "$(slurp)" "]] .. screenshot_dir .. [[/$(date +'%s.png')"]]),
    "Save region screenshot"
)

bind(sc({ Mod, "SHIFT", "O" }), hl.dsp.exec_cmd(local_bin .. "/otp-gen"), "Add OTP from QR code")
bind(
    sc({ Mod, "SHIFT", "R" }),
    hl.dsp.exec_cmd([[sh -c 'entry=$(rofi-dmenu --placeholder "Copy OTP" < "$1"); [ -n "$entry" ] && pass otp -c "$entry"' _ "]] ..
        otp_list .. [["]]),
    "Copy OTP code"
)
bind(sc({ Mod, "SHIFT", "A" }), hl.dsp.exec_cmd(local_bin .. "/dmenu-pass"), "Select password")
bind(sc({ Mod, "SHIFT", "T" }), hl.dsp.exec_cmd(scripts_dir .. "/fuzzy-focus-pdf.nu"), "Focus or open PDF")
bind(sc({ Mod, "SHIFT", "P" }), hl.dsp.exec_cmd(scripts_dir .. "/my-hyprpicker"), "Pick color")
bind(sc({ Mod, "SHIFT", "G" }), hl.dsp.exec_cmd(scripts_dir .. "/pdf-open"), "Open PDF")
bind(
    sc({ Mod, "SHIFT", "C" }),
    hl.dsp.exec_cmd(terminal .. [[ -e nvim -c 'lua require("zk").new({ dir = "journal" })']]),
    "Open today journal note"
)
bind(sc({ Mod, "SHIFT", "B" }), hl.dsp.exec_cmd(local_bin .. "/bookmarks"), "Type bookmark")
bind(sc({ Mod, "SHIFT", "V" }), hl.dsp.exec_cmd(local_bin .. "/cliphist-rofi"), "Clipboard history")

bind(sc({ Mod, "X" }), hl.dsp.submap("logout-menu"), "Open logout menu")

hl.define_submap("logout-menu", function()
    bind("L", hl.dsp.exec_cmd("loginctl lock-session"), "Lock session")
    bind(sc({ Mod, "L" }), hl.dsp.exec_cmd("loginctl lock-session"), "Lock session")

    bind("U", hl.dsp.exec_cmd("loginctl suspend"), "Suspend")
    bind(sc({ Mod, "U" }), hl.dsp.exec_cmd("loginctl suspend"), "Suspend")

    bind("R", hl.dsp.exec_cmd("loginctl reboot"), "Reboot")
    bind(sc({ Mod, "R" }), hl.dsp.exec_cmd("loginctl reboot"), "Reboot")

    bind("S", hl.dsp.exec_cmd("loginctl poweroff"), "Power off")
    bind(sc({ Mod, "S" }), hl.dsp.exec_cmd("loginctl poweroff"), "Power off")

    bind("escape", hl.dsp.submap("reset"), "Close logout menu")
end)

bind(sc({ Mod, "ALT", "A" }), hl.dsp.exec_cmd(local_bin .. "/codex-rofi"), "Ask Codex")
bind(sc({ Mod, "ALT", "N" }), hl.dsp.exec_cmd("swaync-client -t -sw"), "Toggle notification center")
bind(sc({ Mod, "ALT", "M" }), hl.dsp.exec_cmd(terminal .. " -a aerc -e aerc"), "Open email (aerc)")

bind(sc({ Mod, "C" }), hl.dsp.send_shortcut({ mods = "CTRL", key = "Insert" }), "Copy (Ctrl+Insert)")
bind(sc({ Mod, "V" }), hl.dsp.send_shortcut({ mods = "SHIFT", key = "Insert" }), "Paste (Shift+Insert)")

hl.window_rule({
    name = "discord, spotify",
    match = { class = "discord|Spotify|spotify" },
    workspace = "5 silent",
})

hl.window_rule({
    name = "float utilities",
    match = {
        class = "yad|nm-connection-editor|pavucontrol|Rofi|polkit-kde-authentication-agent-1|xfce-polkit|feh|blueman-manager|gksqt|zoom|floating",
    },
    float = true,
})

hl.window_rule({
    name = "float figures",
    match = { title = "Figure [1-4]|App" },
    float = true,
})

hl.window_rule({
    name = "mattermost",
    match = { class = "Mattermost" },
    workspace = "6 silent",
})

hl.window_rule({
    name = "thunderbird",
    match = { class = "thunderbird" },
    workspace = "6 silent",
})

hl.window_rule({
    name = "nextcloud",
    match = { class = "com\\.nextcloud\\.desktopclient\\.nextcloud" },
    workspace = "9 silent",
})

hl.window_rule({
    name = "anyconnect",
    match = { class = "com\\.cisco\\.anyconnect\\.gui" },
    workspace = "9 silent",
})

hl.window_rule({
    name = "fullscreen scratch",
    match = { class = "fully" },
    fullscreen = true,
})

hl.workspace_rule({ workspace = "w[tv1]", gaps_out = 0, gaps_in = 0 })
hl.workspace_rule({ workspace = "f[1]", gaps_out = 0, gaps_in = 0 })
hl.workspace_rule({ workspace = 1, monitor = "DP-3" })
hl.workspace_rule({ workspace = 4, monitor = "DP-3" })

hl.window_rule({
    name = "no gaps wtv1",
    match = { float = false, workspace = "w[tv1]" },
    border_size = 0,
    rounding = 0,
})

hl.window_rule({
    name = "no gaps f1",
    match = { float = false, workspace = "f[1]" },
    border_size = 0,
    rounding = 0,
})

hl.window_rule({
    name = "suppress maximize",
    match = { class = ".*" },
    suppress_event = "maximize",
})

hl.window_rule({
    name = "fix xwayland drags",
    match = {
        class = "^$",
        title = "^$",
        xwayland = true,
        float = true,
        fullscreen = false,
        pin = false,
    },
    no_focus = true,
})

local startup_programs = {
    "dbus-update-activation-environment --systemd WAYLAND_DISPLAY XDG_CURRENT_DESKTOP XDG_SESSION_DESKTOP XDG_SESSION_TYPE",
    scripts_dir .. "/monitor_config_home",
    "sh -c 'command -v hyprpaper >/dev/null 2>&1 && exec hyprpaper'",
    "sh -c 'command -v hyprsunset >/dev/null 2>&1 && exec hyprsunset'",
    "hypridle",
    "sh -c 'for agent in /usr/lib/xfce-polkit/xfce-polkit /usr/lib/hyprpolkitagent/hyprpolkitagent; do [ -x \"$agent\" ] && exec \"$agent\"; done'",
    "nm-applet",
    "waybar",
    "sh -c 'command -v blueman-applet >/dev/null 2>&1 && exec blueman-applet'",
    "syncthing --no-browser",
    "swaync",
    "foot --server",
    "udiskie",
    "sh -c 'command -v wl-clip-persist >/dev/null 2>&1 && exec wl-clip-persist --clipboard regular --reconnect-tries 0'",
    "wl-paste --type text --watch cliphist store",
    "wl-paste --type image --watch cliphist store",
}

hl.on("config.reloaded", function()
    hl.exec_cmd(scripts_dir .. "/monitor_config_home")
end)

hl.on("monitor.added", function()
    hl.exec_cmd(scripts_dir .. "/monitor_config_home")
end)

hl.on("monitor.removed", function()
    local active = hl.get_monitors()
    if not active or #active == 0 then
        hl.monitor({
            output = "eDP-1",
            mode = "preferred",
            position = "0x0",
            scale = 1,
            disabled = false,
            transform = 0,
            mirror = "",
        })
    end
end)

hl.on("hyprland.start", function()
    for _, program in ipairs(startup_programs) do
        hl.exec_cmd(program)
    end
end)

hl.env("XDG_CURRENT_DESKTOP", "Hyprland")
hl.env("XDG_SESSION_TYPE", "wayland")
hl.env("XDG_SESSION_DESKTOP", "Hyprland")
hl.env("XDG_DATA_DIRS", "/usr/local/share:/usr/share")
hl.env("GTK_THEME", "adw-gtk3-dark")
hl.env("GDK_BACKEND", "wayland,x11,*")
hl.env("QT_QPA_PLATFORM", "wayland;xcb")
hl.env("QT_WAYLAND_DISABLE_WINDOWDECORATION", 1)
hl.env("QT_AUTO_SCREEN_SCALE_FACTOR", 1)
hl.env("MOZ_ENABLE_WAYLAND", 1)
hl.env("XCURSOR_THEME", "Adwaita")
hl.env("XCURSOR_SIZE", 24)
hl.env("HYPRCURSOR_THEME", "Adwaita")
hl.env("HYPRCURSOR_SIZE", 24)

bind("SUPER + Y", hl.dsp.exec_cmd("ohw toggle"), "Dictation: toggle")
bind("SUPER + SHIFT + Y", hl.dsp.exec_cmd("ohw cancel"), "Dictation: cancel")
