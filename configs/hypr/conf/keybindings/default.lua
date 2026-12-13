-- Configuration
local mainMod = "SUPER" -- Sets "Windows" key as main modifier

-- Custom
hl.config({
  cursor = {
    inactive_timeout = 3,
  },
})

-- Applications
hl.bind(mainMod .. " + RETURN", hl.dsp.exec_cmd("~/.config/dotfiles/settings/terminal.sh"), { description = "Abrir la terminal" })
hl.bind(mainMod .. " + B", hl.dsp.exec_cmd("~/.config/dotfiles/settings/browser.sh"), { description = "Abrir el navegador" })
hl.bind(mainMod .. " + E", hl.dsp.exec_cmd("~/.config/dotfiles/settings/filemanager"), { description = "Abrir el gestor de archivos" })
hl.bind(mainMod .. " + C", hl.dsp.exec_cmd("~/.config/dotfiles/settings/calculator.sh"), { description = "Abrir la calculadora" })

-- AZERTY keyboard layout setup
-- On AZERTY the number row needs Shift, so Hyprland sees the unshifted
-- keysyms instead of the digits. Map workspace 1-10 to those keysyms.
local azerty_keys = {
    fr = { "ampersand", "eacute", "quotedbl", "apostrophe", "parenleft",
           "minus", "egrave", "underscore", "ccedilla", "agrave" },
    be = { "ampersand", "eacute", "quotedbl", "apostrophe", "parenleft",
           "section", "egrave", "exclam", "ccedilla", "agrave" },
}

-- Variants of the layouts above that are not AZERTY
local non_azerty_variants = {
    fr = { us = true, bepo = true, bepo_afnor = true, dvorak = true },
    be = { wang = true },
}

local function detect_azerty()
    local f = io.open(os.getenv("HOME") .. "/.config/hypr/input.lua", "r")
    if not f then return nil end
    local content = f:read("*all")
    f:close()

    -- kb_layout may be a list ("be,us"); the first entry is the primary one
    local layout = content:match('kb_layout%s*=%s*"([^",]*)')
    local variant = content:match('kb_variant%s*=%s*"([^",]*)') or ""
    if not layout then return nil end
    layout = layout:lower():gsub("%s", "")
    variant = variant:lower():gsub("%s", "")

    local excluded = non_azerty_variants[layout]
    if excluded and excluded[variant] then return nil end
    return azerty_keys[layout]
end

local ws_keys = detect_azerty()

-- Move active window to a workspace with mainMod + SHIFT + [0-9]
for i = 1, 10 do
    local key = ws_keys and ws_keys[i] or (i % 10) -- 10 maps to key 0
    hl.bind(mainMod .. " + " .. key,             hl.dsp.focus({ workspace = i}), { description = "Enfocar escritorio " .. i })
    hl.bind(mainMod .. " + SHIFT + " .. key,     hl.dsp.window.move({ workspace = i }), { description = "Mover la ventana al escritorio " .. i })
end

-- Windows
hl.bind(mainMod .. " + Q", hl.dsp.exec_cmd("~/.config/hypr/scripts/killactive.sh"), { description = "Cerrar la ventana activa" })
-- hl.bind(mainMod .. " + Q", hl.dsp.window.close(), { description = "Cerrar la ventana activa" })
hl.bind(mainMod .. " + SHIFT + Q", hl.dsp.exec_cmd("hyprctl activewindow | grep pid | tr -d 'pid:' | xargs kill"), { description = "Cerrar la ventana activa y todas sus instancias" })
hl.bind(mainMod .. " + F", hl.dsp.window.fullscreen({ mode = "fullscreen", action = "toggle" }), { description = "Alternar pantalla completa" })
hl.bind(mainMod .. " + M", hl.dsp.window.fullscreen({ mode = "maximized", action = "toggle" }), { description = "Alternar maximizar la ventana" })
hl.bind(mainMod .. " + T", function()
    hl.dispatch(hl.dsp.window.float({ action = "toggle" }))
    hl.dispatch(hl.dsp.window.resize({ x = 1200, y = 800 }))
    hl.dispatch(hl.dsp.window.center())
end, { description = "Alternar flotante a 1200x800" })
hl.bind(mainMod .. " + SHIFT + T", hl.dsp.exec_cmd("~/.config/dotfiles/scripts/dotfiles-toggle-allfloat"), { description = "Alternar flotante para todas las ventanas del escritorio" })
hl.bind(mainMod .. " + ALT + T", function() hl.dispatch(hl.dsp.window.float({ action = "toggle" })); hl.dispatch(hl.dsp.window.pin()) end, { description = "Alternar flotante + fijado" })
hl.bind(mainMod .. " + J", hl.dsp.layout("togglesplit"), { description = "Alternar la división" })
hl.bind(mainMod .. " + left",  hl.dsp.focus({ direction = "left" }), { description = "Mover el foco a la izquierda" })
hl.bind(mainMod .. " + right", hl.dsp.focus({ direction = "right" }), { description = "Mover el foco a la derecha" })
hl.bind(mainMod .. " + up",    hl.dsp.focus({ direction = "up" }), { description = "Mover el foco hacia arriba" })
hl.bind(mainMod .. " + down",  hl.dsp.focus({ direction = "down" }), { description = "Mover el foco hacia abajo" })
hl.bind(mainMod .. " + mouse:272", hl.dsp.window.drag(), { mouse = true, description = "Mover la ventana con el ratón" })
hl.bind(mainMod .. " + mouse:273", hl.dsp.window.resize(), { mouse = true, description = "Redimensionar la ventana con el ratón" })
hl.bind(mainMod .. " + SHIFT + right", hl.dsp.window.resize({ x = 100, y = 0, relative = true }), { repeating = true }, { description = "Aumentar la anchura de la ventana con el teclado" })
hl.bind(mainMod .. " + SHIFT + left", hl.dsp.window.resize({ x = -100, y = 0, relative = true }), { repeating = true }, { description = "Reducir la anchura de la ventana con el teclado" })
hl.bind(mainMod .. " + SHIFT + down", hl.dsp.window.resize({ x = 0, y = 100, relative = true }), { repeating = true }, { description = "Aumentar la altura de la ventana con el teclado" })
hl.bind(mainMod .. " + SHIFT + up", hl.dsp.window.resize({ x = 0, y = -100, relative = true }), { repeating = true }, { description = "Reducir la altura de la ventana con el teclado" })
hl.bind(mainMod .. " + G", hl.dsp.group.toggle(), { description = "Alternar el grupo de ventanas" })
-- hl.bind(mainMod .. " + SHIFT + G", hl.dsp.group.active("f"), { description = "Cambiar a la siguiente ventana del grupo" })
hl.bind(mainMod .. " + K", hl.dsp.layout("swapsplit"), { description = "Intercambiar la división" })
hl.bind(mainMod .. " + ALT + left", hl.dsp.window.swap({ direction = "l" }), { description = "Intercambiar la ventana en mosaico a la izquierda" })
hl.bind(mainMod .. " + ALT + right", hl.dsp.window.swap({ direction = "r" }), { description = "Intercambiar la ventana en mosaico a la derecha" })
hl.bind(mainMod .. " + ALT + up", hl.dsp.window.swap({ direction = "u" }), { description = "Intercambiar la ventana en mosaico hacia arriba" })
hl.bind(mainMod .. " + ALT + down", hl.dsp.window.swap({ direction = "d" }), { description = "Intercambiar la ventana en mosaico hacia abajo" })

-- Actions
hl.bind(mainMod .. " + CTRL + R", hl.dsp.exec_cmd("hyprctl reload"), { description = "Recargar la configuración de Hyprland" })
hl.bind(mainMod .. " + SHIFT + A", hl.dsp.exec_cmd("~/.config/hypr/scripts/toggle-animations.sh"), { description = "Activar o desactivar las animaciones" })
hl.bind(mainMod .. " + PRINT", hl.dsp.exec_cmd("~/.config/hypr/scripts/screenshot.sh"), { description = "Hacer una captura de pantalla" })
hl.bind(mainMod .. " + ALT + F", hl.dsp.exec_cmd("~/.config/hypr/scripts/screenshot.sh --instant"), { description = "Hacer una captura instantánea de pantalla completa" })
hl.bind(mainMod .. " + ALT + S", hl.dsp.exec_cmd("~/.config/hypr/scripts/screenshot.sh --instant-area"), { description = "Hacer una captura instantánea de un área" })
hl.bind(mainMod .. " + ALT + A", hl.dsp.exec_cmd("~/.config/hypr/scripts/text-extractor.sh"), { description = "Extraer texto de un área" })
hl.bind(mainMod .. " + CTRL + P", hl.dsp.exec_cmd("qs ipc call power toggle"), { description = "Abrir el menú de energía" })
hl.bind(mainMod .. " + SHIFT + W", hl.dsp.exec_cmd("~/.config/dotfiles/scripts/dotfiles-wallpaper-app --random"), { description = "Cambiar el fondo de pantalla" })
hl.bind(mainMod .. " + CTRL + W", hl.dsp.exec_cmd("~/.config/dotfiles/scripts/dotfiles-wallpaper-app"), { description = "Abrir el selector de fondos" })
hl.bind(mainMod .. " + ALT + W", hl.dsp.exec_cmd("~/.config/dotfiles/scripts/dotfiles-wallpaper-automation"), { description = "Iniciar el cambio aleatorio de fondo" })
hl.bind(mainMod .. " + CTRL + RETURN", hl.dsp.exec_cmd("~/.config/hypr/scripts/launcher.sh"), { description = "Abrir el lanzador de aplicaciones" })
hl.bind(mainMod .. " + CTRL + K", hl.dsp.exec_cmd("~/.config/hypr/scripts/keybindings.sh"), { description = "Mostrar los atajos de teclado" })
hl.bind(mainMod .. " + SHIFT + B", hl.dsp.exec_cmd("~/.config/dotfiles/scripts/dotfiles-reload-statusbar"), { description = "Recargar la barra de estado" })
hl.bind(mainMod .. " + CTRL + B", hl.dsp.exec_cmd("~/.config/dotfiles/scripts/dotfiles-toggle-statusbar"), { description = "Mostrar u ocultar la barra de estado" })
hl.bind(mainMod .. " + ALT + B", hl.dsp.exec_cmd("~/.config/dotfiles/scripts/dotfiles-toggle-statusbar-autohide"), { description = "Ocultar la barra de estado automáticamente" })
hl.bind(mainMod .. " + SHIFT + D", hl.dsp.exec_cmd("~/.config/dotfiles/scripts/dotfiles-reload-dock"), { description = "Recargar el dock" })
hl.bind(mainMod .. " + CTRL + D", hl.dsp.exec_cmd("~/.config/dotfiles/scripts/dotfiles-toggle-dock"), { description = "Mostrar u ocultar el dock" })
hl.bind(mainMod .. " + ALT + D", hl.dsp.exec_cmd("~/.config/dotfiles/scripts/dotfiles-toggle-dock-autohide"), { description = "Ocultar el dock automáticamente" })
hl.bind(mainMod .. " + SHIFT + R", hl.dsp.exec_cmd("~/.config/hypr/scripts/loadconfig.sh"), { description = "Recargar la configuración de Hyprland" })
hl.bind(mainMod .. " + V", hl.dsp.exec_cmd("~/.config/dotfiles/scripts/dotfiles-cliphist"), { description = "Abrir el gestor del portapapeles" })
hl.bind(mainMod .. " + P", hl.dsp.exec_cmd("qs ipc call palette toggle"), { description = "Abrir el selector de paletas de color" })
hl.bind(mainMod .. " + CTRL + T", hl.dsp.exec_cmd("~/.config/waybar/themeswitcher.sh"), { description = "Abrir el selector de temas de Waybar" })
hl.bind(mainMod .. " + SHIFT + M", hl.dsp.exec_cmd("~/.config/dotfiles/scripts/dotfiles-toggle-theme"), { description = "Alternar entre modo claro y oscuro" })
hl.bind(mainMod .. " + CTRL + S", hl.dsp.exec_cmd("qs ipc call sidebar toggle"), { description = "Abrir la barra lateral" })
hl.bind(mainMod .. " + CTRL + C", hl.dsp.exec_cmd("qs ipc call calendar toggle"), { description = "Abrir el calendario" })
hl.bind(mainMod .. " + SPACE", hl.dsp.exec_cmd("qs ipc call statusbar focus"), { description = "Expandir la barra de estado y enfocarla para navegar con el teclado" })
hl.bind(mainMod .. " + ALT + G", hl.dsp.exec_cmd("~/.config/hypr/scripts/gamemode.sh"), { description = "Alternar el modo juego" })
hl.bind(mainMod .. " + CTRL + L", hl.dsp.exec_cmd("~/.config/dotfiles/scripts/dotfiles-power -l"), { description = "Bloquear la pantalla" })
hl.bind(mainMod .. " + SHIFT + H", hl.dsp.exec_cmd("~/.config/dotfiles/scripts/dotfiles-toggle-hyprsunset"), { description = "Alternar Hyprsunset" })
hl.bind(mainMod .. " + Tab", hl.dsp.exec_cmd("qs -p ~/.local/share/quickshell-overview ipc call overview toggle"), { description = "Abrir la vista general" })
hl.bind("CTRL + ALT + T", hl.dsp.exec_cmd("~/.config/dotfiles/themes/themes.sh"), { description = "Abrir el menú de temas" })
hl.bind(mainMod .. " + DELETE", hl.dsp.exec_cmd("swaync-client --close-all"), { description = "Borrar notificaciones" })

-- Special workspace (scratchpad)
hl.bind(mainMod .. " + S",         hl.dsp.workspace.toggle_special("scratchpad"), { description = "Alternar el escritorio especial scratchpad" })
hl.bind(mainMod .. " + SHIFT + S", function()
    hl.dispatch(hl.dsp.window.float({ action = "toggle" }))
    hl.dispatch(hl.dsp.window.move({ workspace = "special:scratchpad" }))
end)

-- Scroll through existing workspaces with mainMod + scroll
hl.bind(mainMod .. " + mouse_down", hl.dsp.focus({ workspace = "e+1" }), { description = "Cambiar al siguiente escritorio" })
hl.bind(mainMod .. " + mouse_up",   hl.dsp.focus({ workspace = "e-1" }), { description = "Cambiar al escritorio anterior" })

-- Move/resize windows with mainMod + LMB/RMB and dragging
hl.bind(mainMod .. " + mouse:272", hl.dsp.window.drag(),   { mouse = true, description = "Mover la ventana con el ratón" })
hl.bind(mainMod .. " + mouse:273", hl.dsp.window.resize(), { mouse = true, description = "Redimensionar la ventana con el ratón" })

-- Laptop multimedia keys for volume and LCD brightness
hl.bind("XF86AudioRaiseVolume", hl.dsp.exec_cmd("wpctl set-volume -l 1 @DEFAULT_AUDIO_SINK@ 5%+"), { locked = true, repeating = true, description = "Subir el volumen" })
hl.bind("XF86AudioLowerVolume", hl.dsp.exec_cmd("wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-"),      { locked = true, repeating = true, description = "Bajar el volumen" })
hl.bind("XF86AudioMute",        hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle"),     { locked = true, repeating = true, description = "Silenciar el audio" })
hl.bind("XF86AudioMicMute",     hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle"),   { locked = true, repeating = true, description = "Silenciar el micrófono" })
hl.bind("XF86MonBrightnessUp",  hl.dsp.exec_cmd("brightnessctl -e4 -n2 set 5%+"),                  { locked = true, repeating = true, description = "Subir el brillo" })
hl.bind("XF86MonBrightnessDown",hl.dsp.exec_cmd("brightnessctl -e4 -n2 set 5%-"),                  { locked = true, repeating = true, description = "Bajar el brillo" })

-- Requires playerctl
hl.bind("XF86AudioNext",  hl.dsp.exec_cmd("playerctl next"),       { locked = true, description = "Pista siguiente" })
hl.bind("XF86AudioPause", hl.dsp.exec_cmd("playerctl play-pause"), { locked = true, description = "Pausar el audio" })
hl.bind("XF86AudioPlay",  hl.dsp.exec_cmd("playerctl play-pause"), { locked = true, description = "Reproducir audio" })
hl.bind("XF86AudioPrev",  hl.dsp.exec_cmd("playerctl previous"),   { locked = true, description = "Pista anterior" })
