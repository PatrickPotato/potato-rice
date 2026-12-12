# Créditos y procedencia

Este archivo distingue entre componentes procedentes de otros proyectos,
componentes propios y cambios realizados por quien prepara este repositorio. No
se atribuye autoría de proyectos ajenos ni se eliminan avisos obligatorios.

## Componentes propios

| Componente | Autoría | Licencia |
|---|---|---|
| `userChrome.css` y `userContent.css` | Original de quien prepara este repositorio | Unlicense (dominio público). Texto en `LICENSES/UNLICENSE.txt`. |
| `configs/dotfiles/scripts/dotfiles-cliphist` y `configs/rofi/config-cliphist.rasi` | Adaptación y corrección propias sobre el gestor de ML4W | GPL-3.0 por derivar de ML4W; los cambios propios se documentan abajo. |
| `configs/dotfiles/scripts/dotfiles-wallpaper` | Adaptación propia con caché de variantes y efectos | GPL-3.0 por derivar de ML4W. |
| `configs/dotfiles/scripts/dotfiles-check-system-updates` | Adaptación propia con comprobación en paralelo | GPL-3.0 por derivar de ML4W. |
| `bootstrap.sh`, `install.sh` y la documentación de este repositorio | Original de quien prepara este repositorio | Sin licencia adicional declarada; se conservan las licencias de los componentes que instala. |

## Componentes procedentes de otros proyectos

| Componente | Procedencia | Licencia / aviso conservado |
|---|---|---|
| Estructura base de Hyprland, barra, QuickShell, temas y varios scripts | ML4W OS / dotfiles, <https://github.com/mylinuxforwork/dotfiles> (base v2.16) | GPL-3.0. Texto en `LICENSES/GPL-3.0.txt`. |
| Tema de SDDM y archivos QML con textos en español | ML4W SDDM Theme, basado en SilentSDDM, <https://github.com/uiriansan/SilentSDDM> | GPL-3.0-or-later según `metadata.desktop`. Aviso en `LICENSES/NOTICES.md`. |
| Tema GTK Adwaita-AMOLED y `libadwaita-tweaks.css` | <https://github.com/librerob/Adwaita-AMOLED> | GPL-3.0. Texto en `LICENSES/GPL-3.0.txt`. |
| Módulo de vista general de QuickShell | <https://github.com/Shanu-Kumawat/quickshell-overview> | MIT, Copyright (c) 2025-2026 Shanu Kumawat. Texto en `LICENSES/MIT-quickshell-overview.txt`. Acredita además a `end-4` / `dots-hyprland`. |

## Dependencias externas que no se copian

Estas piezas se invocan o se instalan aparte; no forman parte del árbol de este
repositorio y conservan sus propios autores y licencias:

| Dependencia | Uso | Procedencia |
|---|---|---|
| `ml4w-dock` | Dock externo opcional; se inicia desde `dotfiles-autostart` y se controla desde la barra lateral. | <https://github.com/mylinuxforwork/ml4w-dock> |
| `com.ml4w.hyprlandsettings` | Aplicación externa de ajustes de Hyprland. | Publicada por ML4W. |
| `ml4w-nvim` | Configuración externa de Neovim instalada por `dotfiles-install-nvim`. | <https://github.com/mylinuxforwork/ml4w-nvim> |

Los nombres `ml4w-dock`, `com.ml4w.hyprlandsettings` y las rutas
`~/.config/ml4w-dock/` se conservan porque son identificadores del software
externo, no marcas de este repositorio.

## Modificaciones propias destacadas

Las siguientes piezas son ajustes locales sobre los componentes anteriores; no
se presenta a sus autores originales como responsables de estos cambios:

- **Portapapeles:** `dotfiles-cliphist` conserva el historial entre sesiones y
  solo lo vacía cuando el usuario lo pide. La versión de ML4W borraba el
  historial al iniciar sesión por un servicio mal configurado.
- **Fondos:** `dotfiles-wallpaper` genera y reutiliza variantes con caché para
  evitar repetir blur y recortes en cada cambio.
- **Actualizaciones:** `dotfiles-check-system-updates` consulta repositorios y
  AUR en paralelo para no bloquear la barra.
- **Idioma:** la interfaz de Quickshell, los menús Rofi, los mensajes de los
  scripts y el tema SDDM están traducidos al español.
- **Nombres y rutas:** el árbol propio usa `dotfiles`, no `ml4w`; el tema SDDM
  se instala como `dotfiles` y las rutas de estado son propias.
- **Instalador:** `install.sh` añade plan previo, manifiesto, copias de
  seguridad, desinstalación selectiva y comprobaciones de dependencias.
  `bootstrap.sh` permite instalar desde un Arch limpio con un solo `curl`.
- **LibreWolf:** preferencias para habilitar hojas de estilo de usuario y
  transparencia de páginas internas; tema GTK derivado de Adwaita-AMOLED.
- **Shell:** fragmentos opcionales de historial en `configs/shell/`.

## Relación con ML4W

La estructura actual se inspiró en ML4W y ML4W OS y contiene código derivado de
esos proyectos. Este repositorio es una configuración personal independiente:
no es un proyecto oficial, una contribución ni una publicación de ML4W. Quien
lo prepara no es autor ni mantenedor de ML4W ni de ML4W OS.

Las diferencias funcionales y de organización se detallan en
[`docs/DIFERENCIAS.md`](docs/DIFERENCIAS.md).
