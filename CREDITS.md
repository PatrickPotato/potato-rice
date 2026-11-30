# Créditos y procedencia

Este archivo distingue deliberadamente entre componentes procedentes de otros
proyectos y cambios realizados por quien preparó este repositorio. No se
atribuye autoría de proyectos ajenos ni se eliminan avisos obligatorios.

## Componentes procedentes de otros proyectos

| Componente | Procedencia | Licencia / aviso conservado |
|---|---|---|
| Estructura base de Hyprland, barra, QuickShell, temas y scripts | ML4W OS / dotfiles, <https://github.com/mylinuxforwork/dotfiles> (copia local v2.16) | GPL-3.0. Texto en `LICENSES/GPL-3.0.txt`. |
| Tema de SDDM y archivos QML con textos en español | ML4W SDDM Theme, basado en <https://github.com/uiriansan/SilentSDDM> | GPL-3.0-or-later según `metadata.desktop`. Aviso en `LICENSES/NOTICES.md`. |
| Tema GTK Adwaita-AMOLED y `libadwaita-tweaks.css` | <https://github.com/librerob/Adwaita-AMOLED> | GPL-3.0. Texto en `LICENSES/GPL-3.0.txt`; el clon local tenía `LICENSE` y `README.md` en el historial, no en el árbol de trabajo. |
| Módulo de vista general de QuickShell | <https://github.com/Shanu-Kumawat/quickshell-overview> | MIT, Copyright (c) 2025-2026 Shanu Kumawat. Texto en `LICENSES/MIT-quickshell-overview.txt`. Acredita además a `end-4` / `dots-hyprland` como origen de la función extraída. Se excluyeron `README.md`, `.github/FUNDING.yml` y `assets/`. |
| `userChrome.css` y `userContent.css` | Frieren Fox Theme, <https://github.com/iLenslow/Firefoxcss> | MIT según el README del proyecto. Ese README acredita como base «My round userChrome» de Marko (<https://gitlab.com/markonius/my-round-userchrome>), cuyo repositorio no declara licencia. Texto y nota en `LICENSES/MIT-Frieren-Fox.txt` y `LICENSES/NOTICES.md`. |

## Modificaciones del usuario

Las siguientes piezas son ajustes locales sobre los componentes anteriores; no
se presenta a sus autores originales como responsables de estos cambios:

- `configs/librewolf/chrome/userChrome.css`: adaptación a pestañas verticales de LibreWolf, fondo negro y correcciones de opacidad.
- `configs/librewolf/chrome/userContent.css`: reglas de nueva pestaña en negro, comentarios en español y eliminación de la referencia a la imagen local.
- `configs/librewolf/user.js`: única preferencia verificada para habilitar hojas de estilo de usuario.
- `configs/librewolf/gtk-theme/gtk-4.0/gtk.css` y `gtk-dark.css`: sobrescritura local de colores GTK/libadwaita sobre Adwaita-AMOLED.
- `configs/quickshell/`: valores seleccionados de tema, barra de estado y vista general; paleta y ajustes de la sesión local.
- `configs/sddm/`: selección del tema y configuración de fecha/idioma en español ya presentes en el tema instalado.
- `configs/shell/`: fragmentos locales de historial de shell.

## Relación con ML4W

La estructura actual se basa parcialmente en ML4W y ML4W OS. Este repositorio
es una configuración personal derivada, no un proyecto oficial, una
contribución ni una publicación de ML4W. Quien lo prepara no es autor ni
mantenedor de ML4W ni de ML4W OS.
