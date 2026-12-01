# Compatibilidad

Esta configuración se preparó a partir de una instalación de **ML4W OS / dotfiles v2.16** y de los componentes que se describen abajo. No se garantiza que funcione sin cambios en otras versiones o distribuciones.

| Componente | Referencia verificada | Comprobación del instalador |
|---|---|---|
| QuickShell / barra / vista general | `qs` y Hyprland (`hyprctl`) | Comprueba `qs` y `hyprctl`; ofrece instalarlos con `pacman` tras confirmación |
| LibreWolf | `librewolf` en `PATH` | Comprueba `librewolf`; ofrece instalarlo con `pacman` tras confirmación |
| SDDM | `sddm` en `PATH`, Qt 6 y tema compatible | Comprueba `sddm` y Qt 6; requiere `--allow-system` |
| Tema GTK | GTK 4 / libadwaita | Sin verificación automática de versión |

El instalador rechaza sistemas que no sean Arch o derivados con `ID_LIKE=arch`,
salvo que se use `--allow-unsupported-os`. Antes de aplicar, usa
`./install.sh --dry-run` y revisa destinos y enlaces simbólicos. Para SDDM,
conserva otra sesión disponible para revertir si el tema no es compatible.
