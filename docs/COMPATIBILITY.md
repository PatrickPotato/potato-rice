# Compatibilidad

Esta configuración se preparó a partir de una instalación de **ML4W OS /
dotfiles v2.16** y de los componentes que se describen abajo. No se garantiza
que funcione sin cambios en otras versiones o distribuciones.

| Componente | Referencia verificada | Comprobación del instalador |
|---|---|---|
| Hyprland | Configuración Lua y scripts del árbol | Comprueba `hyprctl` |
| QuickShell / barra / vista general | `qs` y Hyprland | Comprueba `qs` y `hyprctl`; `bootstrap.sh` instala `quickshell` y `hyprland` |
| LibreWolf | `librewolf` en `PATH` | Comprueba `librewolf`; si no está, omite el perfil |
| SDDM | `sddm` en `PATH`, Qt 6 y tema completo incluido | Comprueba `sddm` y Qt 6; requiere `--allow-system` |
| Rofi | `rofi` en `PATH` | Comprueba `rofi` |
| Cliphist | `cliphist`, `wl-copy` y `rofi` | Comprueba los tres comandos |
| Tema GTK | GTK 4 / libadwaita | Sin verificación automática de versión |

## Sistemas

El instalador rechaza sistemas que no sean Arch o derivados con `ID_LIKE=arch`,
salvo que se use `--allow-unsupported-os`.

`bootstrap.sh` está pensado para **Arch Linux limpio**. En sistemas con una
configuración existente conviene ejecutar primero:

```sh
curl -fsSL .../bootstrap.sh | bash -s -- --dry-run
```

## Rutas propias

- `~/.config/dotfiles/`
- `~/.config/dotfiles-statusbar/`
- `~/.config/quickshell/`
- `~/.config/hypr/`
- `~/.config/rofi/`
- `~/.local/share/dotfiles-settings/`
- `~/.local/share/quickshell-overview/`
- `~/.cache/dotfiles/`
- `/usr/share/sddm/themes/dotfiles/`
- `/etc/sddm.conf`

Las rutas de software externo como `~/.config/ml4w-dock/` pertenecen a esa
dependencia y se conservan.

## Versiones

La base documentada es la 2.16. Los archivos de Quickshell pueden requerir una
versión de Qt 6 y de Quickshell compatible. El tema SDDM declara
`Theme-API=2.0` y `QtVersion=6`.

Antes de aplicar, usa `./install.sh --dry-run` y revisa destinos y enlaces
simbólicos. Para SDDM, conserva otra sesión o acceso por TTY para revertir si el
tema no es compatible.
