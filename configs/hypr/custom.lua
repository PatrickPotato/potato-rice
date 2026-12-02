hl.window_rule({
    name = "minecraft-fullscreen",
    match = {class = "^Minecraft 1.8.9$"},
    fullscreen = true
})

-- Rofi: fundido de apertura con blur de fondo
hl.layer_rule({
    name = "rofi-pop-blur",
    match = { namespace = "rofi" },
    animation = "fade",
    blur = true,
    ignore_alpha = 0.5,
})

-- Apertura = cierre invertido: misma duración que fadeLayersOut (450 ms)
-- y curva menu_accel reflejada (1 - C(1 - t)).
hl.curve("menu_accel_rev", { type = "bezier", points = { {0, 0.93}, {0.62, 0.96} } })
hl.animation({ leaf = "fadeLayersIn", enabled = true, speed = 4.5, bezier = "menu_accel_rev" })
hl.animation({ leaf = "fadeLayersOut", enabled = true, speed = 4.5, bezier = "menu_accel" })
