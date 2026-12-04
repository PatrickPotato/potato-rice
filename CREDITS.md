# Créditos y procedencia

Este archivo distingue deliberadamente entre componentes procedentes de otros
proyectos, componentes propios y cambios realizados por quien preparó este
repositorio. No se atribuye autoría de proyectos ajenos ni se eliminan avisos
obligatorios.

## Componentes propios

| Componente | Autoría | Licencia |
|---|---|---|
| `userChrome.css` y `userContent.css` | Original de quien prepara este repositorio | Unlicense (dominio público, sin restricciones ni atribución). Texto en `LICENSES/UNLICENSE.txt`. |

`userChrome.css` y `userContent.css` implementan el tema propio de LibreWolf:
pestañas verticales, transparencia, efecto glass y logo azul.

## Componentes procedentes de otros proyectos

| Componente | Procedencia | Licencia / aviso conservado |
|---|---|---|
| Estructura base de Hyprland, barra, QuickShell, temas y scripts (incluido el gestor de portapapeles `ml4w-cliphist`) | ML4W OS / dotfiles, <https://github.com/mylinuxforwork/dotfiles> (copia local v2.16) | GPL-3.0. Texto en `LICENSES/GPL-3.0.txt`. |
| Tema de SDDM y archivos QML con textos en español | ML4W SDDM Theme, basado en <https://github.com/uiriansan/SilentSDDM> | GPL-3.0-or-later según `metadata.desktop`. Aviso en `LICENSES/NOTICES.md`. |
| Tema GTK Adwaita-AMOLED y `libadwaita-tweaks.css` | <https://github.com/librerob/Adwaita-AMOLED> | GPL-3.0. Texto en `LICENSES/GPL-3.0.txt`; el clon local tenía `LICENSE` y `README.md` en el historial, no en el árbol de trabajo. |
| Módulo de vista general de QuickShell | <https://github.com/Shanu-Kumawat/quickshell-overview> | MIT, Copyright (c) 2025-2026 Shanu Kumawat. Texto en `LICENSES/MIT-quickshell-overview.txt`. Acredita además a `end-4` / `dots-hyprland` como origen de la función extraída. Se excluyeron `README.md`, `.github/FUNDING.yml` y `assets/`. |

## Modificaciones del usuario

Las siguientes piezas son ajustes locales sobre los componentes anteriores; no
se presenta a sus autores originales como responsables de estos cambios:

- `configs/librewolf/user.js`: preferencias para habilitar hojas de estilo de usuario y la transparencia de las páginas internas.
- `configs/librewolf/gtk-theme/gtk-4.0/gtk.css` y `gtk-dark.css`: sobrescritura local de colores GTK/libadwaita sobre Adwaita-AMOLED.
- `configs/quickshell/`: valores seleccionados de tema, barra de estado y vista general; paleta y ajustes de la sesión local.
- `configs/sddm/`: selección del tema y configuración de fecha/idioma en español ya presentes en el tema instalado.
- `configs/shell/`: fragmentos locales de historial de shell.
- `configs/ml4w/scripts/ml4w-cliphist` y `configs/rofi/config-cliphist.rasi`: gestor de portapapeles de ML4W integrado sin el servicio que vaciaba el historial al iniciar sesión.

## Relación con ML4W

La estructura actual se basa parcialmente en ML4W y ML4W OS. Este repositorio
es una configuración personal derivada, no un proyecto oficial, una
contribución ni una publicación de ML4W. Quien lo prepara no es autor ni
mantenedor de ML4W ni de ML4W OS.
