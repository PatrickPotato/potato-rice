# System Configs

Configuraciones personales de escritorio organizadas para publicarse de forma
selectiva y reinstallarse con un instalador revisable. El repositorio está
pensado para contener **solo archivos de configuración revisados**, sin datos de
cuentas, sesiones, credenciales ni rutas personales.

## Estado y procedencia

La estructura actual se basa parcialmente en **ML4W** y **ML4W OS**: el árbol
instalado corresponde a los dotfiles v2.16 y varias piezas —QuickShell, barra,
temas y el tema de SDDM— proceden de esos proyectos o de proyectos que ML4W
integra. Sobre esa base hay modificaciones propias, documentadas en
[`CREDITS.md`](CREDITS.md).

Este repositorio es una **configuración personal derivada**. No es un proyecto
oficial de ML4W ni de ML4W OS, y quien lo prepara no es autor, mantenedor ni
integrante de esos proyectos.

### Visión a largo plazo

El objetivo es evolucionar hacia un proyecto **técnica y organizativamente
independiente**, con estructura, decisiones y filosofía propias. Esa dirección
no es un rechazo ni una crítica al trabajo de ML4W o ML4W OS: responde al deseo
de crear un proyecto independiente y con prioridades propias, especialmente en
privacidad y elección de herramientas. Las atribuciones y licencias de los
componentes de los que se parte se conservan íntegramente en
[`LICENSES/`](LICENSES/).

## Navegador recomendado

Para este proyecto, el navegador recomendado es **LibreWolf**, por su enfoque
en la privacidad. No se presenta Firefox como opción predeterminada. Ningún
navegador garantiza privacidad absoluta: la configuración ayuda, pero no
sustituye buenas prácticas, actualizaciones ni criterio al usar la red.

## Contenido

- `configs/librewolf/`: preferencia mínima de hojas de estilo, tema `userChrome`/`userContent` adaptado y archivos GTK del tema usado.
- `configs/ml4w/scripts/`: scripts de wallpaper, comprobador de actualizaciones y gestor de portapapeles con cliphist.
- `configs/quickshell/ml4w/`: shell, barra de estado, temas e iconos procedentes del árbol de ML4W.
- `configs/quickshell/overview/`: copia local modificada del módulo standalone de vista general.
- `configs/quickshell/settings/`: paleta y ajustes de la sesión local.
- `configs/rofi/`: paleta base e interfaz Rofi del historial de portapapeles.
- `configs/sddm/`: configuración general y archivos del tema con textos en español.
- `configs/shell/`: fragmentos opcionales de historial de shell.
- `install.sh`: instalador interactivo, selectivo y con comprobaciones.
- `tests/test-install.sh`: pruebas locales sin tocar el sistema real.

## Instalación en Arch Linux

Requisitos previos:

- **Arch Linux o derivado** con `ID_LIKE=arch` (por ejemplo, ML4W OS). El instalador comprueba esto antes de continuar.
- `git` para clonar el repositorio.
- `bash` y utilidades básicas de Arch (`coreutils`, `findutils`, `grep`, `sed`, `gawk`).
- Dependencias según el componente:
  - `librewolf-profile`: `librewolf`.
  - `ml4w-scripts`: `imagemagick` (comando `magick`) y `pacman-contrib` (comando `checkupdates`); `paru` o `yay` para contar actualizaciones de AUR.
  - `clipboard`: `cliphist`, `rofi` y `wl-clipboard` (comando `wl-copy`); el pegado automático usa `hyprctl` y `jq` si están disponibles.
  - `quickshell-ml4w` y `quickshell-overview`: `quickshell` (comando `qs`) y `hyprland` (comando `hyprctl`).
  - `sddm-spanish`: `sddm`, Qt 6 (`qt6-declarative`) y `sudo` si no ejecutas como root.
  - `librewolf-gtk-theme`: GTK 4 / libadwaita; no hay una comprobación automática de versión.

Algunos módulos QML incluidos invocan herramientas opcionales como `wpctl`,
`brightnessctl`, `kitty`, `nwg-displays` o `qt6ct`. No son necesarias para
copiar los archivos y el instalador no las instala automáticamente.

Clonar y ejecutar:

```sh
git clone https://github.com/PatrickPotato/potato-rice.git
cd potato-rice
./install.sh --dry-run
./install.sh
```

`./install.sh` muestra el plan, comprueba el sistema y las dependencias y pide
confirmación antes de aplicar. Después pide confirmación por cada archivo. Si
faltan dependencias, ofrece instalarlas con `pacman` **solo tras confirmación**;
no asume que exista un helper de AUR.

### Instalación selectiva

```sh
./install.sh --component librewolf-profile --component shell-history
./install.sh --component ml4w-scripts --component quickshell-ml4w
./install.sh --component clipboard --component quickshell-ml4w
./install.sh --component quickshell-ml4w --component quickshell-overview
```

Para el tema de SDDM, que escribe fuera de `$HOME`:

```sh
./install.sh --component sddm-spanish --allow-system
```

Sin `--allow-system`, esos archivos se omiten y el instalador muestra el
comando manual correspondiente.

### Copias de seguridad y desinstalación

Antes de reemplazar un archivo existente, el instalador crea una copia en
`.install-state/backups/<fecha>/` (ignorado por Git). Para usar otra ruta:

```sh
./install.sh --apply --component librewolf-profile \
  --backup-dir "$HOME/Public/System-Configs/.tmp/backup"
```

Para revertir solo lo registrado por el instalador:

```sh
./install.sh --uninstall
./install.sh --uninstall --component librewolf-profile
```

La desinstalación pide confirmación, no borra directorios y se niega a eliminar
rutas que no estén dentro del destino o de las rutas de SDDM previstas.

### Comprobaciones sin aplicar

```sh
bash -n install.sh
./tests/test-install.sh
```

Las pruebas usan un directorio temporal dentro del repositorio y un
`os-release` simulado; no modifican el sistema real.

## Documentación

- [`INSTALL.md`](INSTALL.md): requisitos, instalación limpia, backups, desinstalación y riesgos.
- [`docs/COMPATIBILITY.md`](docs/COMPATIBILITY.md): dependencias y límites de compatibilidad.
- [`PRIVACY.md`](PRIVACY.md): criterios de exclusión, comprobaciones y riesgos restantes.
- [`RECOMMENDATIONS.md`](RECOMMENDATIONS.md): recomendaciones opcionales generales y específicas de ML4W OS.
- [`CREDITS.md`](CREDITS.md): procedencia, licencias y modificaciones propias.
- [`LICENSES/`](LICENSES/): textos legales íntegros.

## Licencias

Cada componente conserva su licencia. No se ha unificado todo el repositorio
bajo una única licencia: consulta `CREDITS.md` y `LICENSES/` antes de redistribuir.
