#!/usr/bin/env bash
# Instalador de un solo comando para Arch Linux.
#
# Uso normal (revisa el script antes de ejecutarlo):
#   curl -fsSL -o /tmp/potato-rice-bootstrap.sh \
#     https://raw.githubusercontent.com/PatrickPotato/potato-rice/main/bootstrap.sh
#   less /tmp/potato-rice-bootstrap.sh
#   bash /tmp/potato-rice-bootstrap.sh
#
# Con opciones:
#   bash /tmp/potato-rice-bootstrap.sh --no-sddm
#
# El script descarga el repositorio como tarball (no necesita git), instala las
# dependencias de los repositorios oficiales y ejecuta install.sh sin preguntas.
# No se debe ejecutar como root: usa sudo cuando haga falta.

set -euo pipefail

OWNER="${DOTFILES_REPO_OWNER:-PatrickPotato}"
REPO_NAME="${DOTFILES_REPO_NAME:-potato-rice}"
REF="${DOTFILES_REF:-main}"
WORK_DIR="${DOTFILES_INSTALLER_DIR:-$HOME/.cache/dotfiles-installer}"
STATE_DIR="${DOTFILES_STATE_DIR:-$HOME/.local/state/dotfiles-installer}"
WITH_SDDM=1
WITH_PACKAGES=1
DRY_RUN=0

die() { printf 'Error: %s\n' "$*" >&2; exit 1; }
warn() { printf 'Aviso: %s\n' "$*" >&2; }
info() { printf '\n==> %s\n' "$*"; }

usage() {
  cat <<'EOF'
Uso:
  bootstrap.sh [opciones]

Opciones:
  --no-sddm           No instala el tema SDDM ni toca /etc/sddm.conf
  --no-packages       No instala paquetes con pacman (solo copia los archivos)
  --dry-run           Muestra el plan y no escribe nada
  --ref RAMA          Rama o etiqueta a descargar (por defecto: main)
  --dir RUTA          Directorio de descarga (por defecto: ~/.cache/dotfiles-installer)
  --state-dir RUTA    Manifiesto y copias de seguridad (por defecto: ~/.local/state/dotfiles-installer)
  -h, --help          Mostrar esta ayuda

Ejemplo con opciones:
  bash /tmp/potato-rice-bootstrap.sh --no-sddm
EOF
}

while (($#)); do
  case "$1" in
    --no-sddm) WITH_SDDM=0 ;;
    --no-packages) WITH_PACKAGES=0 ;;
    --dry-run) DRY_RUN=1 ;;
    --ref)
      (($# >= 2)) || die "--ref necesita un valor"
      REF="$2"; shift ;;
    --dir)
      (($# >= 2)) || die "--dir necesita una ruta"
      WORK_DIR="$2"; shift ;;
    --state-dir)
      (($# >= 2)) || die "--state-dir necesita una ruta"
      STATE_DIR="$2"; shift ;;
    -h|--help) usage; exit 0 ;;
    *) die "opción desconocida: $1" ;;
  esac
  shift
done

if ((EUID == 0)); then
  die "No ejecutes este instalador como root. Se instalará en $HOME y usará sudo cuando sea necesario."
fi

[[ -n "${HOME:-}" ]] || die "No se pudo determinar HOME."

if [[ ! -f /etc/arch-release ]]; then
  os_id=""
  os_like=""
  if [[ -r /etc/os-release ]]; then
    os_id="$(awk -F= '$1 == "ID" {gsub(/"/, "", $2); print $2; exit}' /etc/os-release)"
    os_like="$(awk -F= '$1 == "ID_LIKE" {gsub(/"/, "", $2); print $2; exit}' /etc/os-release)"
  fi
  if [[ "$os_id" != "arch" && " $os_like " != *" arch "* ]]; then
    die "Este instalador está pensado para Arch Linux o derivados. Detectado: ID='${os_id:-desconocido}', ID_LIKE='${os_like:-}'."
  fi
fi

for cmd in curl tar; do
  command -v "$cmd" >/dev/null 2>&1 || die "Falta el comando '$cmd'. Instálalo con: sudo pacman -S --needed $cmd"
done

if ((WITH_PACKAGES || WITH_SDDM)) && ! command -v sudo >/dev/null 2>&1; then
  die "Se necesita sudo para instalar paquetes o el tema SDDM. Instala sudo o usa --no-packages --no-sddm."
fi

TMP_DIR="$(mktemp -d "${TMPDIR:-/tmp}/dotfiles-install.XXXXXX")"
cleanup() { rm -rf "$TMP_DIR"; }
trap cleanup EXIT

info "Descargando $OWNER/$REPO_NAME ($REF)"
URL="https://github.com/$OWNER/$REPO_NAME/archive/refs/heads/$REF.tar.gz"
if ! curl -fL --retry 3 --connect-timeout 15 --proto '=https' \
  -o "$TMP_DIR/repo.tar.gz" "$URL"; then
  die "No se pudo descargar $URL. Comprueba que el repositorio y la rama existan."
fi

info "Extrayendo en $WORK_DIR/src"
mkdir -p "$WORK_DIR"
rm -rf "$WORK_DIR/src"
mkdir -p "$WORK_DIR/src"
tar -xzf "$TMP_DIR/repo.tar.gz" --strip-components=1 -C "$WORK_DIR/src"
[[ -x "$WORK_DIR/src/install.sh" ]] || die "El paquete descargado no contiene install.sh."

if ((WITH_PACKAGES)); then
  # Paquetes de los repositorios oficiales. Si alguno no existe en la rama de
  # Arch usada, se omite con un aviso en lugar de romper toda la transacción.
  packages=(
    hyprland hypridle hyprlock hyprpaper hyprsunset hyprpicker
    xdg-desktop-portal xdg-desktop-portal-hyprland
    quickshell qt6-declarative qt6-5compat qt6-svg qt6-multimedia \
    qt6-multimedia-ffmpeg qt6-virtualkeyboard qt6-wayland
    rofi cliphist wl-clipboard imagemagick pacman-contrib gum figlet
    polkit-gnome udisks2 udiskie network-manager-applet
    bluez bluez-utils blueman playerctl brightnessctl
    pipewire pipewire-pulse wireplumber pavucontrol
    grim slurp swappy jq bc
    noto-fonts noto-fonts-cjk noto-fonts-emoji ttf-firacode-nerd ttf-jetbrains-mono-nerd otf-font-awesome
    kitty nautilus btop gnome-text-editor gvfs fastfetch
    matugen nwg-displays awww swaync librewolf
  )
  available=()
  unavailable=()
  for pkg in "${packages[@]}"; do
    if pacman -Si "$pkg" >/dev/null 2>&1; then
      available+=("$pkg")
    else
      unavailable+=("$pkg")
    fi
  done

  if ((${#unavailable[@]})); then
    warn "Paquetes no disponibles en los repositorios configurados: ${unavailable[*]}"
    warn "Se omiten; instálalos manualmente si los necesitas (LibreWolf suele estar en AUR)."
  fi

  if ((${#available[@]})); then
    info "Instalando paquetes oficiales (${#available[@]})"
    sudo -v
    sudo pacman -S --needed --noconfirm -- "${available[@]}"
  fi

  # LibreWolf es opcional y puede venir de AUR. Si no quedó instalado, se
  # intenta solo cuando ya existe un helper de AUR; nunca se instala uno.
  if ! command -v librewolf >/dev/null 2>&1; then
    if command -v paru >/dev/null 2>&1; then
      info "Instalando LibreWolf desde AUR con paru"
      paru -S --needed --noconfirm librewolf || warn "No se pudo instalar LibreWolf con paru; se omite su perfil."
    elif command -v yay >/dev/null 2>&1; then
      info "Instalando LibreWolf desde AUR con yay"
      yay -S --needed --noconfirm librewolf || warn "No se pudo instalar LibreWolf con yay; se omite su perfil."
    else
      warn "LibreWolf no está instalado y no hay paru/yay. Se omite su perfil."
    fi
  fi
fi

components=(
  dotfiles-base
  clipboard
  rofi-config
  quickshell-dotfiles
  quickshell-overview
  hyprland-config
  shell-history
  fastfetch-config
  librewolf-gtk-theme
)

if command -v librewolf >/dev/null 2>&1; then
  components+=(librewolf-profile)
else
  warn "LibreWolf no está instalado; no se instalará su perfil de usuario."
fi

install_args=()
if ((DRY_RUN)); then
  install_args+=(--dry-run --force)
else
  install_args+=(--apply --yes --force --install-deps)
fi

if ((WITH_SDDM)); then
  components+=(sddm-spanish)
  install_args+=(--allow-system)
fi

for component in "${components[@]}"; do
  install_args+=(--component "$component")
done
install_args+=(--state-dir "$STATE_DIR")

info "Ejecutando install.sh"
"$WORK_DIR/src/install.sh" "${install_args[@]}"

if ((DRY_RUN)); then
  printf '\nVista previa terminada. No se escribió nada.\n'
  exit 0
fi

printf '\nInstalación terminada.\n'
printf '  Configuración: %s\n' "$HOME/.config/dotfiles"
printf '  Shell:         %s\n' "$HOME/.config/quickshell"
printf '  Hyprland:      %s\n' "$HOME/.config/hypr"
printf '  Manifiesto:    %s\n' "$STATE_DIR/manifest.tsv"
printf '\nCierra la sesión y vuelve a entrar para cargar la configuración.\n'
if ((WITH_SDDM)); then
  printf 'Si quieres usar SDDM como gestor de pantalla:\n'
  printf '  sudo systemctl enable --now sddm\n'
fi
