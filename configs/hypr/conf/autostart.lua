hl.on("hyprland.start", function ()
    local HOME = os.getenv("HOME")

    -- Read wallpaper app setting
    local wallpaper_app = "quickshell"
    local f = io.open(HOME .. "/.config/dotfiles/settings/wallpaper-app", "r")
    if f then
        local line = f:read("*l")
        if line then
            wallpaper_app = line:match("^%s*(.-)%s*$")
        end
        f:close()
    end

    -- Export variables to systemd
    hl.exec_cmd("dbus-update-activation-environment --systemd WAYLAND_DISPLAY XDG_CURRENT_DESKTOP")

    -- Restart portals so they catch the environment
    hl.exec_cmd("systemctl --user stop xdg-desktop-portal xdg-desktop-portal-hyprland")
    hl.exec_cmd("systemctl --user start xdg-desktop-portal-hyprland xdg-desktop-portal")

    -- awww daemon
    hl.exec_cmd("awww-daemon")

    -- Load cursor
    hl.exec_cmd("hyprctl setcursor Bibata-Modern-Ice 24")

    -- Start listeners
    hl.exec_cmd("~/.config/dotfiles/listeners.sh --startall")

    -- Start waybar
    hl.exec_cmd(HOME .. "/.config/waybar/launch.sh")

    -- Start polkit daemon
    hl.exec_cmd("/usr/lib/polkit-gnome/polkit-gnome-authentication-agent-1")

    -- Restore wallpaper (skip for quickshell — handled inside dotfiles-autostart)
    if wallpaper_app ~= "quickshell" then
        hl.exec_cmd("~/.config/dotfiles/scripts/dotfiles-wallpaper-app --restore")
    end

    -- Autostart scripts
    hl.exec_cmd("mkdir -p \"$HOME/.cache/dotfiles\" && ~/.config/dotfiles/scripts/dotfiles-autostart > \"$HOME/.cache/dotfiles/autostart.log\" 2>&1")

    -- Automount removable drives
    hl.exec_cmd("udiskie --automount --no-notify")
    
    -- Load GTK settings
    hl.exec_cmd("~/.config/hypr/scripts/gtk.sh")

    -- Start hypridle
    hl.exec_cmd("hypridle")

    -- Load cliphist history
    hl.exec_cmd("wl-paste --watch cliphist store")

    -- Start autostart cleanup
    hl.exec_cmd("~/.config/hypr/scripts/cleanup.sh")

    -- Ascendara's "Open on startup" uses Electron's app.setLoginItemSettings,
    -- which is a no-op on Linux. Honor the app's own settings here instead.
    local ascendara_settings = io.open(HOME .. "/.config/ascendara/ascendarasettings.json", "r")
    if ascendara_settings then
        local ascendara_json = ascendara_settings:read("*a")
        ascendara_settings:close()
        if ascendara_json:match('"openOnStartup"%s*:%s*true') then
            local cmd = '"' .. HOME .. '/.local/bin/Ascendara.AppImage" --no-sandbox'
            if ascendara_json:match('"startMinimized"%s*:%s*true') then
                cmd = cmd .. " --hidden"
            end
            hl.exec_cmd("pgrep -x ascendara >/dev/null 2>&1 || " .. cmd)
        end
    end
end)
