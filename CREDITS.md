# Créditos y procedencia

Este archivo distingue entre componentes de terceros incluidos, componentes
propios y dependencias externas opcionales. No se atribuye autoría de proyectos
ajenos ni se eliminan avisos obligatorios.

## Componentes propios

| Componente | Autoría | Licencia |
|---|---|---|
| `userChrome.css` y `userContent.css` | Original de quien prepara este repositorio | Unlicense (dominio público). Texto en `LICENSES/UNLICENSE.txt`. |
| `bootstrap.sh`, `install.sh` y la documentación de este repositorio | Original de quien prepara este repositorio | GNU GPL-3.0-or-later. |

## Componentes de terceros incluidos

| Componente | Procedencia | Licencia / aviso conservado |
|---|---|---|
| Tema de SDDM y archivos QML con textos en español | Basado en SilentSDDM, <https://github.com/uiriansan/SilentSDDM> | GPL-3.0-or-later según `metadata.desktop`. Aviso en `LICENSES/NOTICES.md`. |
| Tema GTK Adwaita-AMOLED y `libadwaita-tweaks.css` | <https://github.com/librerob/Adwaita-AMOLED> | GPL-3.0. Texto en `LICENSES/GPL-3.0.txt`. |
| Módulo de vista general de QuickShell | <https://github.com/Shanu-Kumawat/quickshell-overview> | MIT, Copyright (c) 2025-2026 Shanu Kumawat. Texto en `LICENSES/MIT-quickshell-overview.txt`. Acredita además a `end-4` / `dots-hyprland`. |

## Dependencias externas opcionales (no se copian)

Estas piezas pueden ser invocadas o instaladas aparte; no forman parte del
árbol de este repositorio y conservan sus propios autores y licencias.

## Modificaciones propias destacadas

Las siguientes piezas son ajustes locales documentados en este repositorio:

- **Portapapeles:** `dotfiles-cliphist` conserva el historial entre sesiones y
  solo lo vacía cuando el usuario lo pide.
- **Fondos:** `dotfiles-wallpaper` genera y reutiliza variantes con caché para
  evitar repetir blur y recortes en cada cambio.
- **Actualizaciones:** `dotfiles-check-system-updates` consulta repositorios y
  AUR en paralelo para no bloquear la barra.
- **Idioma:** la interfaz de Quickshell, los menús Rofi, los mensajes de los
  scripts y el tema SDDM están traducidos al español.
- **Nombres y rutas:** el árbol propio usa `dotfiles`; el tema SDDM se instala
  como `dotfiles` y las rutas de estado son propias.
- **Instalador:** `install.sh` añade plan previo, manifiesto, copias de
  seguridad, desinstalación selectiva y comprobaciones de dependencias.
  `bootstrap.sh` permite instalar desde un Arch limpio con un solo `curl`.
- **LibreWolf:** preferencias para habilitar hojas de estilo de usuario y
  transparencia de páginas internas; tema GTK derivado de Adwaita-AMOLED.
- **Shell:** fragmentos opcionales de historial en `configs/shell/`.
