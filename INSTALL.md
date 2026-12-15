# Instalación

Hay dos formas de instalar: el instalador de un solo comando para Arch Linux
(`bootstrap.sh`) o el instalador local y revisable (`install.sh`). Ambos copian
archivos de configuración; ninguno recopila ni envía telemetría, credenciales o
datos personales.

## Instalación con `bootstrap.sh`

En un Arch Linux limpio, con un usuario normal (no root):

> **Seguridad:** `curl ... | bash` ejecuta código remoto sin que puedas revisarlo.
> Descarga `bootstrap.sh`, revísalo y ejecútalo con `bash`, o usa la instalación
> manual con `git clone` y `./install.sh`.

```sh
curl -fsSL -o /tmp/potato-rice-bootstrap.sh \
  https://raw.githubusercontent.com/PatrickPotato/potato-rice/main/bootstrap.sh
less /tmp/potato-rice-bootstrap.sh   # revísalo antes de ejecutarlo
bash /tmp/potato-rice-bootstrap.sh
```

`bootstrap.sh`:

1. Comprueba que el sistema es Arch o derivado.
2. Descarga el repositorio como tarball de GitHub; **no necesita `git`**.
3. Instala con `pacman` los paquetes oficiales que falten.
4. Ejecuta `install.sh` con todos los componentes, `--apply`, `--yes` y
   `--force`, guardando copias en `~/.local/state/dotfiles-installer`.
5. No activa SDDM automáticamente: al terminar muestra el comando.

Opciones:

```sh
# No instalar ni configurar SDDM
bash /tmp/potato-rice-bootstrap.sh --no-sddm

# No instalar paquetes; solo copiar archivos
bash /tmp/potato-rice-bootstrap.sh --no-packages

# Ver el plan sin escribir nada
bash /tmp/potato-rice-bootstrap.sh --dry-run

# Elegir otra rama o directorio de descarga
bash /tmp/potato-rice-bootstrap.sh --ref main --dir ~/.cache/dotfiles-installer
```

`bootstrap.sh` no instala helpers de AUR. Si LibreWolf no está en los
repositorios configurados, omite su perfil y avisa. Si ya existe `paru` o `yay`,
intenta instalar LibreWolf con ese helper, sin instalar uno nuevo.

## Instalación manual

```sh
git clone https://github.com/PatrickPotato/potato-rice.git
cd potato-rice
./install.sh --dry-run   # plan y dependencias faltantes
./install.sh             # pide confirmación antes de aplicar
```

`./install.sh` sin opciones:

1. Comprueba que el sistema es Arch o derivado.
2. Construye el plan y muestra cada archivo de origen y destino.
3. Detecta dependencias y, si faltan, ofrece instalarlas con `pacman`.
4. Pide confirmación global antes de escribir.
5. Pide confirmación por cada archivo y hace copia de los que va a reemplazar.

Si algo falla, se detiene con un mensaje y no continúa con el siguiente archivo.

## Componentes

| Componente | Qué instala |
|---|---|
| `librewolf-profile` | `user.js`, `chrome/userChrome.css` y `chrome/userContent.css` en el perfil de LibreWolf elegido o detectado. |
| `librewolf-gtk-theme` | `gtk.css`, `gtk-dark.css` y `libadwaita-tweaks.css` en `~/.config/gtk-4.0` o en `--gtk-theme-dir`. |
| `dotfiles-base` | Scripts, ajustes, colores, iconos, utilidades, escuchas, temas y plantillas en `~/.config/dotfiles/`. |
| `clipboard` | `dotfiles-cliphist` y su menú Rofi. No crea servicios systemd ni borra el historial al iniciar sesión. |
| `rofi-config` | Menús Rofi de Hyprland, capturas, OCR, temas y portapapeles en `~/.config/rofi/`. |
| `quickshell-dotfiles` | Shell, barra, aplicaciones y tema en `~/.config/quickshell/`; ajustes en `~/.local/share/dotfiles-settings`. |
| `quickshell-overview` | Módulo standalone modificado en `~/.local/share/quickshell-overview`. |
| `hyprland-config` | Configuración base de Hyprland, reglas, animaciones y scripts en `~/.config/hypr/`. |
| `sddm-spanish` | `/etc/sddm.conf` y tema SDDM completo en `/usr/share/sddm/themes/dotfiles`. Requiere `--allow-system`. |
| `shell-history` | `~/.bashrc_custom` y `~/.zshrc_custom`. No edita `.bashrc` ni `.zshrc`. |
| `fastfetch-config` | `config.jsonc` y `Fast.png` en `~/.config/fastfetch/`. |

Puedes combinar varios componentes repitiendo `--component`. `all` instala
todos.

### Nombres y rutas

- Configuración propia: `~/.config/dotfiles/`.
- Barra y shell: `~/.config/quickshell/`, `~/.config/dotfiles-statusbar/`.
- Ajustes de la sesión: `~/.local/share/dotfiles-settings/`.
- Caché: `~/.cache/dotfiles/`.
- Tema SDDM: `/usr/share/sddm/themes/dotfiles/`.
- Configuración SDDM: `/etc/sddm.conf`.

Las rutas de dependencias externas opcionales se conservan según lo que espera
cada programa; este repositorio no las renombra.

## Requisitos en un Arch Linux limpio

- **Arch Linux o derivado** cuyo `/etc/os-release` tenga `ID=arch` o
  `ID_LIKE=arch`. Si no se detecta, `install.sh` se detiene salvo que uses
  `--allow-unsupported-os`.
- `bash` y utilidades base: `coreutils`, `findutils`, `grep`, `sed`, `gawk`.
- `curl` y `tar` para `bootstrap.sh`.
- Dependencias por componente:

| Componente | Dependencia comprobada | Paquete sugerido |
|---|---|---|
| `librewolf-profile` | `librewolf` | `librewolf` (puede estar en AUR) |
| `clipboard` | `cliphist`, `rofi`, `wl-copy` | `cliphist`, `rofi`, `wl-clipboard` |
| `rofi-config` | `rofi` | `rofi` |
| `quickshell-dotfiles` | `qs`, `hyprctl` | `quickshell`, `hyprland` |
| `quickshell-overview` | `qs`, `hyprctl` | `quickshell`, `hyprland` |
| `hyprland-config` | `hyprctl` | `hyprland` |
| `fastfetch-config` | `fastfetch` | `fastfetch` |
| `sddm-spanish` | `sddm`, Qt 6 (`qml6` o `pkg-config Qt6Quick`), `sudo` si no eres root | `sddm`, `qt6-declarative`, `sudo` |
| `librewolf-gtk-theme` | GTK 4 / libadwaita | Sin comprobación automática de versión |

`bootstrap.sh` instala además una base de paquetes oficiales para el escritorio:
Hyprland y sus utilidades, Quickshell y Qt 6, Rofi, capturas, audio, red,
notificaciones, fuentes, terminal, gestor de archivos y herramientas de tema.
Si algún paquete no existe en los repositorios configurados, lo omite con un
aviso en lugar de romper la transacción.

Algunos módulos QML invocan herramientas opcionales como `wpctl`,
`brightnessctl`, `kitty`, `nwg-displays`, `matugen` o `qt6ct`. No son necesarias
para copiar archivos.

## Instalación selectiva

```sh
./install.sh --component librewolf-profile --component shell-history
./install.sh --component dotfiles-base --component hyprland-config
./install.sh --component clipboard --component rofi-config
./install.sh --component quickshell-dotfiles --component quickshell-overview
./install.sh --component fastfetch-config
```

## SDDM

Los archivos de SDDM están fuera de `$HOME`:

```sh
./install.sh --component sddm-spanish --allow-system
```

Sin `--allow-system`, esos archivos se omiten y se imprimen los comandos
manuales equivalentes. Con `--allow-system`, el script pide confirmación por
archivo y usa `sudo` si no se ejecuta como root. El tema incluido es completo y no depende de otros temas instalados previamente.

Para activar SDDM después de instalar:

```sh
sudo systemctl enable --now sddm
```

Antes de cambiar de gestor de pantalla, conserva otra sesión o una forma de
entrar por TTY para revertir.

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

## Copias de seguridad

Antes de reemplazar un archivo existente se crea una copia automática en:

```
.install-state/backups/<fecha-hora>/<ruta-absoluta-sin-barra-inicial>
```

`.install-state/` está ignorado por Git. `bootstrap.sh` usa por defecto
`~/.local/state/dotfiles-installer`, que se conserva entre actualizaciones. Para
usar otra ubicación:

```sh
./install.sh --apply --component librewolf-profile \
  --backup-dir "$HOME/Public/System-Configs/.tmp/backup"
```

Por defecto la copia debe estar dentro del repositorio o del directorio de
estado. Una ruta externa exige `--allow-external-backup`, que es una
autorización explícita. Si un archivo del sistema no se puede leer como usuario
normal (por ejemplo, parte de `/etc`), el script pide permiso para copiarlo con
`sudo`. Si no se puede respaldar, no se reemplaza.

Para restaurar una copia, cópiala manualmente de vuelta a su ruta original.

## Destino de prueba

Por defecto se usa `$HOME`. Puedes probar en otro directorio:

```sh
./install.sh --dry-run --target "$HOME/Public/System-Configs/.tmp/ejemplo"
```

Si aplicas con un `--target` distinto de `$HOME`, pasa el mismo `--target` al
desinstalar.

## Desinstalación

Cada instalación escribe un manifiesto ignorado por Git en
`.install-state/manifest.tsv` (o en `--state-dir`). Para revertir solo lo que el
instalador registró:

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
bash -n bootstrap.sh
./tests/test-install.sh
```

Las pruebas usan un directorio temporal dentro del repositorio, un `os-release`
simulado y un destino temporal. No escriben en `$HOME`, `/etc` ni
`/usr/share`, y no instalan paquetes.

## Límites y riesgos

- El script está probado con Bash 5 y utilidades GNU de Arch; no se garantiza en
  otras distribuciones ni en shells distintos.
- La configuración se probó con las versiones disponibles al momento de prepararla.
  Otras versiones de QuickShell, Hyprland, SDDM o el tema GTK pueden requerir ajustes.
- El instalador copia archivos; no reinicia servicios ni recarga Hyprland o
  SDDM. Esas acciones quedan bajo tu control.
- `bootstrap.sh` está pensado para una instalación limpia. En un sistema con
  configuración existente usa `--dry-run` y revisa el plan; `--force` reemplaza
  archivos, aunque antes crea una copia.
- Los paquetes de AUR, como LibreWolf en Arch oficial, no se instalan sin un
  helper existente.
