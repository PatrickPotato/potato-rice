# System Configs

Configuraciones personales de escritorio para **Arch Linux + Hyprland + Quickshell**,
organizadas para publicarse de forma selectiva y reinstalarse con un instalador
revisable. El repositorio contiene **solo archivos de configuración revisados**:
no incluye cuentas, sesiones, credenciales, historiales ni rutas personales.

## Origen e independencia

Este proyecto se inspiró originalmente en **ML4W OS / dotfiles v2.16**
(<https://github.com/mylinuxforwork/dotfiles>). De ahí proceden la estructura
base de Hyprland, la barra, parte de los temas y varios scripts. Sobre esa base
se han hecho cambios propios de estructura, nombres, traducción y lógica.

No es un proyecto oficial de ML4W ni de ML4W OS, no es un fork mantenido por
sus autores y no se presenta como una contribución a esos proyectos. Los
créditos y las licencias de origen se conservan íntegramente en
[`CREDITS.md`](CREDITS.md) y [`LICENSES/`](LICENSES/).

Las diferencias principales con ML4W están explicadas en
[`docs/DIFERENCIAS.md`](docs/DIFERENCIAS.md). Las más visibles son:

- Nombres y rutas propias (`dotfiles` en lugar de `ml4w`).
- Traducción al español de la interfaz y de los mensajes de usuario.
- Gestor de portapapeles propio que **no borra el historial al iniciar sesión**.
- Caché de variantes de fondo y comprobación de actualizaciones en paralelo.
- Instalador con manifiesto, copias de seguridad y opción de instalación por `curl`.

## Contenido

- `configs/dotfiles/`: scripts propios, ajustes por defecto, colores, iconos,
  utilidades, escuchas y plantillas de shell.
- `configs/hypr/`: configuración base de Hyprland, reglas, animaciones y scripts.
- `configs/quickshell/dotfiles/`: shell, barra de estado, temas, aplicaciones de
  bienvenida, ajustes y fondos.
- `configs/quickshell/overview/`: módulo standalone de vista general modificado.
- `configs/quickshell/settings/`: paleta y ajustes de la sesión.
- `configs/rofi/`: menús de Hyprland, capturas, OCR y portapapeles.
- `configs/fastfetch/`: configuración y logo de Fastfetch.
- `configs/sddm/`: configuración general y tema SDDM completo en español.
- `configs/librewolf/`: preferencias mínimas, tema `userChrome`/`userContent` y
  hojas GTK del tema usado.
- `configs/shell/`: fragmentos opcionales de historial de shell.
- `install.sh`: instalador interactivo, selectivo y con comprobaciones.
- `sync.sh`, `sync-manifest.tsv` y `sync-excludes.txt`: sincronización explícita
  de los dotfiles activos hacia el repositorio, con vista previa y confirmación.
- `bootstrap.sh`: instalación de un solo comando para Arch Linux.
- `tests/test-install.sh`, `tests/test-sync.sh`,
  `tests/test-wallpaper-qml.sh`, `tests/test-wallpaper-restore.sh`,
  `tests/test-wallpaper-backup.sh`, `tests/test-wallpaper-sddm.sh`,
  `tests/test-media-qml.sh` y `tests/test_flow_artwork.py`: pruebas locales sin
  tocar el sistema real. La prueba QML cubre el cambio y la restauración del
  fondo animado; `test-wallpaper-restore.sh` comprueba la detección por
  contenido, `test-wallpaper-backup.sh` la captura y el fotograma de arranque,
  `test-wallpaper-sddm.sh` la captura para SDDM, `test-media-qml.sh` los títulos
  Unicode y japoneses del panel de medios, y `test_flow_artwork.py` la búsqueda
  de portadas cuadradas para Flow.

## Instalación rápida en Arch Linux

En un Arch Linux limpio, con un usuario normal (no root) y conexión a Internet:

> **Seguridad:** `curl ... | bash` ejecuta código remoto sin que puedas revisarlo.
> Prefiere clonar el repositorio y ejecutar `./install.sh`, o descarga
> `bootstrap.sh`, revísalo y ejecútalo con `bash`.

```sh
curl -fsSL -o /tmp/potato-rice-bootstrap.sh \
  https://raw.githubusercontent.com/PatrickPotato/potato-rice/main/bootstrap.sh
less /tmp/potato-rice-bootstrap.sh   # revísalo antes de ejecutarlo
bash /tmp/potato-rice-bootstrap.sh
```

El comando descarga el repositorio como tarball (no necesita `git`), instala los
paquetes oficiales que falten, copia la configuración y prepara el tema SDDM.
Al terminar, cierra la sesión y vuelve a entrar.

Opciones útiles:

```sh
# No tocar SDDM ni /etc/sddm.conf
bash /tmp/potato-rice-bootstrap.sh --no-sddm

# Solo copiar archivos; no instalar paquetes
bash /tmp/potato-rice-bootstrap.sh --no-packages

# Ver el plan sin escribir nada
bash /tmp/potato-rice-bootstrap.sh --dry-run
```

`bootstrap.sh` usa `sudo` solo para `pacman` y para el tema SDDM. No instala helpers
de AUR: si LibreWolf no está disponible en los repositorios configurados, se
omite su perfil y se avisa. Tampoco activa SDDM automáticamente; al final
muestra el comando para hacerlo.

### Instalación manual

```sh
git clone https://github.com/PatrickPotato/potato-rice.git
cd potato-rice
./install.sh --dry-run   # muestra el plan y las dependencias que faltan
./install.sh             # pide confirmación antes de aplicar
```

`install.sh` sin opciones comprueba que el sistema es Arch o derivado, muestra
cada archivo de origen y destino, detecta dependencias, pide confirmación global
y luego confirmación por archivo. Antes de reemplazar algo crea una copia en
`.install-state/backups/`.

### Instalación selectiva

```sh
./install.sh --component dotfiles-base --component hyprland-config
./install.sh --component quickshell-dotfiles --component rofi-config
./install.sh --component clipboard
./install.sh --component fastfetch-config
./install.sh --component sddm-spanish --allow-system
```

## Sincronizar cambios locales

Después de modificar tus dotfiles en sus rutas habituales, puedes copiar solo
los archivos revisados hacia el repositorio:

```sh
./sync.sh --dry-run   # vista previa: no escribe nada
./sync.sh             # muestra el plan y pide confirmación
./sync.sh --apply     # aplica; confirma cada archivo que ya exista
```

Solo se copian las rutas de `sync-manifest.tsv`; las exclusiones de nombres y
carpetas están en `sync-excludes.txt`. El programa no analiza contenidos, no
detecta secretos automáticamente y no borra archivos del repositorio. Los
valores personales dentro de un archivo debes excluirlos tú: omite la ruta,
lista archivos concretos en lugar del directorio o guarda una plantilla
revisada. Los detalles y ejemplos están en
[`docs/SINCRONIZAR.md`](docs/SINCRONIZAR.md).

## Requisitos

- **Arch Linux o derivado** con `ID=arch` o `ID_LIKE=arch`.
- `bash`, `coreutils`, `findutils`, `grep`, `sed` y `gawk`.
- Para la instalación por `curl`: `curl` y `tar`.
- Dependencias por componente: `quickshell`, `hyprland`, `rofi`, `cliphist`,
  `wl-clipboard`, `imagemagick`, `pacman-contrib`, `fastfetch`, `sddm` y Qt 6
  cuando corresponda. `bootstrap.sh` instala una base amplia de paquetes oficiales.

Algunos módulos QML invocan herramientas opcionales como `wpctl`,
`brightnessctl`, `kitty`, `nwg-displays`, `matugen` o `qt6ct`. El instalador no
las instala todas; `bootstrap.sh` cubre las más habituales.

## Seguridad y reversibilidad

- Revisa siempre `./install.sh --dry-run` antes de aplicar.
- Para actualizar el repositorio desde tus dotfiles, usa `./sync.sh --dry-run`
  primero. La sincronización no analiza contenidos y pide confirmación antes de
  sobrescribir cualquier archivo del repositorio.
- Los archivos existentes se omiten sin `--force`; con `--force` se crea copia
  antes de reemplazarlos.
- El manifiesto de instalación permite desinstalar solo lo que instaló el
  script: `./install.sh --uninstall`.
- El tema SDDM escribe fuera de `$HOME` y requiere `--allow-system`.
- No hay telemetría ni envío de datos. `install.sh` no descarga nada por su
  cuenta; la descarga y la instalación de paquetes las hace `bootstrap.sh`.

## Documentación

- [`INSTALL.md`](INSTALL.md): instalación detallada, componentes, copias y desinstalación.
- [`docs/SINCRONIZAR.md`](docs/SINCRONIZAR.md): manifiesto, exclusiones y sincronización de dotfiles.
- [`docs/DIFERENCIAS.md`](docs/DIFERENCIAS.md): qué se conserva de ML4W y qué es propio.
- [`docs/COMPATIBILITY.md`](docs/COMPATIBILITY.md): versiones y comprobaciones.
- [`CREDITS.md`](CREDITS.md): autoría, procedencia y licencias.
- [`PRIVACY.md`](PRIVACY.md): criterios de selección y datos excluidos.
- [`RECOMMENDATIONS.md`](RECOMMENDATIONS.md): recomendaciones opcionales.

## Licencias

Los componentes de terceros conservan sus licencias y avisos. Los textos
íntegros están en [`LICENSES/`](LICENSES/). Los archivos propios se distribuyen
bajo la licencia indicada en cada caso; el tema de LibreWolf usa la Unlicense.
