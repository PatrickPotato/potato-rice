# Compatibilidad

Esta configuración se preparó a partir de una instalación de **ML4W OS / dotfiles v2.16** y de los componentes que se describen abajo. No se garantiza que funcione sin cambios en otras versiones o distribuciones.

| Componente | Referencia verificada | Comprobación del instalador |
|---|---|---|
| QuickShell / barra / vista general | `qs` y Hyprland (`hyprctl`) | Aviso si faltan; no instala paquetes |
| LibreWolf | `librewolf` en `PATH` | Aviso si falta; no instala paquetes |
| SDDM | `sddm` en `PATH`, Qt 6 y tema compatible | Aviso si falta; requiere `--allow-system` |
| Tema GTK | GTK 4 / libadwaita | Sin verificación automática de versión |

Antes de aplicar, usa `./install.sh --dry-run` y revisa destinos y enlaces simbólicos. Para SDDM, conserva otra sesión disponible para revertir si el tema no es compatible.
