# Instalación

El instalador es un script de Bash, local y revisable. Muestra primero el plan,
comprueba el sistema y las dependencias, y solo escribe después de pedir
confirmación. **No recopila ni envía telemetría, credenciales ni datos
personales.**

No usa la red por defecto. La única operación de red posible es instalar
dependencias con `pacman`, y solo ocurre si tú lo confirmas o pasas
`--install-deps`; no usa helpers de AUR ni descarga archivos del repositorio.

## Componentes

| Componente | Qué instala |
|---|---|
| `librewolf-profile` | `user.js`, `chrome/userChrome.css` y `chrome/userContent.css` en el perfil de LibreWolf elegido o detectado. |
| `librewolf-gtk-theme` | `gtk.css`, `gtk-dark.css` y `libadwaita-tweaks.css` en `~/.config/gtk-4.0` o en `--gtk-theme-dir`. |
| `ml4w-scripts` | `ml4w-wallpaper` y `ml4w-check-system-updates` en `~/.config/ml4w/scripts/`. |
| `clipboard` | `ml4w-cliphist` en `~/.config/ml4w/scripts/` y `config-cliphist.rasi` en `~/.config/rofi/`. No instala servicios systemd ni limpia el historial al iniciar sesión. |
| `quickshell-ml4w` | Shell, barra, tema e iconos en `~/.config/quickshell/` y ajustes en `~/.local/share/ml4w-dotfiles-settings`. |
| `quickshell-overview` | Módulo standalone modificado en `~/.local/share/quickshell-overview`. |
| `sddm-spanish` | `/etc/sddm.conf` y archivos del tema en `/usr/share/sddm/themes/ml4w`. Requiere `--allow-system`. |
| `shell-history` | `~/.bashrc_custom` y `~/.zshrc_custom`. No edita `.bashrc` ni `.zshrc`. |

Puedes combinar varios componentes repitiendo `--component`.

`ml4w-scripts` escribe en `~/.config/ml4w/scripts/`. Si `~/.config/ml4w` es un
enlace simbólico a tus dotfiles activos, el componente modifica esos dotfiles;
revisa el plan con `--dry-run` antes de aplicar y conserva una copia.

`clipboard` escribe el gestor en `~/.config/ml4w/scripts/ml4w-cliphist` y su
interfaz en `~/.config/rofi/config-cliphist.rasi`. No crea ni habilita unidades
systemd: el historial se conserva y solo se vacía cuando lo pides desde el menú.

## Requisitos en un Arch Linux limpio

- **Arch Linux o derivado** cuyo `/etc/os-release` tenga `ID=arch` o
  `ID_LIKE=arch` (por ejemplo, ML4W OS). Si no se detecta, el script se detiene
  salvo que uses `--allow-unsupported-os`.
- `git` para clonar.
- `bash` y utilidades base: `coreutils`, `findutils`, `grep`, `sed`, `gawk`.
- Dependencias por componente:

| Componente | Dependencia comprobada | Paquete sugerido |
|---|---|---|
| `librewolf-profile` | `librewolf` | `librewolf` |
| `ml4w-scripts` | `magick`, `checkupdates` | `imagemagick`, `pacman-contrib` |
| `clipboard` | `cliphist`, `rofi`, `wl-copy` | `cliphist`, `rofi`, `wl-clipboard` |
| `quickshell-ml4w` | `qs`, `hyprctl` | `quickshell`, `hyprland` |
| `quickshell-overview` | `qs`, `hyprctl` | `quickshell`, `hyprland` |
| `sddm-spanish` | `sddm`, Qt 6 (`qml6` o `pkg-config Qt6Quick`), `sudo` si no eres root | `sddm`, `qt6-declarative`, `sudo` |
| `librewolf-gtk-theme` | GTK 4 / libadwaita | Sin comprobación automática de versión |

`librewolf-gtk-theme` no verifica versiones de GTK. Algunos módulos QML invocan
herramientas opcionales como `wpctl`, `brightnessctl`, `kitty`, `nwg-displays` o
`qt6ct`; no son necesarias para copiar archivos y el instalador no las instala.

## Clonar y ejecutar

```sh
git clone https://github.com/PatrickPotato/potato-rice.git
cd potato-rice
./install.sh --dry-run   # muestra el plan y las dependencias que faltan
./install.sh             # pide confirmación antes de aplicar
```

`./install.sh` sin opciones:

1. Comprueba que el sistema es Arch o derivado.
2. Construye el plan y muestra cada archivo de origen y destino.
3. Detecta dependencias y, si faltan, ofrece instalarlas con `pacman`.
4. Pide confirmación global antes de escribir.
5. Pide confirmación por cada archivo y hace copia de los que va a reemplazar.

Si algo falla, se detiene con un mensaje y no continúa con el siguiente archivo.

### Instalación selectiva

```sh
./install.sh --component librewolf-profile --component shell-history
./install.sh --component ml4w-scripts --component quickshell-ml4w
./install.sh --component clipboard --component quickshell-ml4w
./install.sh --component quickshell-ml4w --component quickshell-overview
```

### SDDM

Los archivos de SDDM están fuera de `$HOME`:

```sh
./install.sh --component sddm-spanish --allow-system
```

Sin `--allow-system`, esos archivos se omiten y se imprimen los comandos
manuales equivalentes. Con `--allow-system`, el script pide confirmación por
archivo y usa `sudo` si no se ejecuta como root. Antes de aplicarlo, comprueba
que el tema SDDM instalado es compatible y conserva otra sesión disponible para
revertir.

## Vista previa y reemplazos

- `--dry-run` no crea ni escribe archivos; tampoco instala dependencias.
- `--apply` aplica sin la pregunta global, pero mantiene la confirmación por
  archivo.
- Un archivo existente se omite por defecto. Para permitir reemplazos usa
  `--force`; aun así se pedirá confirmación específica.
- Si el destino o su directorio es un enlace simbólico, se avisa y se pide
  confirmación adicional.
- `--yes` evita las preguntas, pero solo se acepta junto a `--apply` o
  `--uninstall`. Con `--yes`, las dependencias faltantes no se instalan salvo
  que añadas `--install-deps`.

## Dependencias y paquetes

Si faltan dependencias, el script muestra el comando sugerido, por ejemplo:

```sh
sudo pacman -S --needed -- librewolf
```

Opciones relacionadas:

- `--install-deps`: autoriza instalar las dependencias faltantes con `pacman`
  sin la pregunta previa. Sigue mostrando el comando antes de ejecutarlo.
- `--ignore-missing-deps`: continúa aunque falten dependencias; los archivos se
  copian igualmente, pero puede que no funcionen.
- `--allow-unsupported-os`: permite continuar fuera de Arch o derivados.

No se asume ningún helper de AUR. Si un paquete no está en los repositorios
oficiales, instálalo manualmente y vuelve a ejecutar.

## Copias de seguridad

Antes de reemplazar un archivo existente se crea una copia automática en:

```
.install-state/backups/<fecha-hora>/<ruta-absoluta-sin-barra-inicial>
```

`.install-state/` está ignorado por Git. Para usar otra ubicación:

```sh
./install.sh --apply --component librewolf-profile \
  --backup-dir "$HOME/Public/System-Configs/.tmp/backup"
```

Por defecto la copia debe estar dentro del repositorio. Una ruta externa exige
`--allow-external-backup`, que es una autorización explícita. Si un archivo del
sistema no se puede leer como usuario normal (por ejemplo, parte de `/etc`), el
script pide permiso para copiarlo con `sudo`. Si no se puede respaldar, no se
reemplaza.

Para restaurar una copia, cópiala manualmente de vuelta a su ruta original.

## Destino de prueba

Por defecto se usa `$HOME`. Puedes probar en otro directorio:

```sh
./install.sh --dry-run --target "$HOME/Public/System-Configs/.tmp/ejemplo"
```

El script no crea logs ni registra esa ruta. Puedes usar cualquier destino para
el que tengas permiso de escritura. Si aplicas con un `--target` distinto de
`$HOME`, pasa el mismo `--target` al desinstalar.

## Desinstalación

Cada instalación escribe un manifiesto ignorado por Git en
`.install-state/manifest.tsv`. Para revertir solo lo que el instalador registró:

```sh
./install.sh --uninstall
./install.sh --uninstall --component librewolf-profile
```

La desinstalación pide confirmación, elimina únicamente archivos del manifiesto,
no borra directorios y se niega a eliminar rutas fuera de las raíces previstas
(`$TARGET` y las rutas de SDDM). Si un archivo del sistema requiere permisos,
pide confirmación para usar `sudo`. Si el manifiesto no existe, explica que hay
que quitar los archivos manualmente; no adivina rutas.

## Comprobaciones sin aplicar

```sh
bash -n install.sh
./tests/test-install.sh
```

Las pruebas usan un directorio temporal dentro del repositorio, un `os-release`
simulado y un destino temporal. No escriben en `$HOME`, `/etc` ni
`/usr/share`, y no instalan paquetes.

## Límites y riesgos

- El script está probado con Bash 5 y utilidades GNU de Arch; no se garantiza en
  otras distribuciones ni en shells distintos.
- La configuración se preparó a partir de ML4W OS / dotfiles 2.16. Otras
  versiones de QuickShell, Hyprland, SDDM o el tema GTK pueden requerir ajustes.
- El instalador copia archivos; no reinicia servicios ni recarga Hyprland o
  SDDM. Esas acciones quedan bajo tu control.
- Revisa siempre `--dry-run` antes de aplicar, en especial los componentes que
  escriben fuera de `$HOME`.
