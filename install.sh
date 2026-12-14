#!/usr/bin/env bash
# Instalador local y selectivo para System Configs.
# Por defecto muestra el plan y pide confirmación antes de escribir.
# No usa red salvo que el usuario autorice instalar dependencias con pacman.

set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
STATE_DIR="${SYSTEM_CONFIGS_STATE_DIR:-$REPO_DIR/.install-state}"
MANIFEST_DIR="$STATE_DIR"
MANIFEST="$MANIFEST_DIR/manifest.tsv"

MODE="ask" # ask | dry | apply
APPLY=0
UNINSTALL=0
FORCE=0
ALLOW_SYSTEM=0
ALLOW_EXTERNAL_BACKUP=0
ALLOW_UNSUPPORTED_OS=0
ALLOW_PACKAGE_INSTALL=0
IGNORE_MISSING_DEPS=0
ASSUME_YES=0
BACKUP_DIR=""
LIBREWOLF_PROFILE=""
GTK_THEME_DIR=""
TARGET="$HOME"
COMPONENTS=()

PLAN_COMP=()
PLAN_SRC=()
PLAN_DST=()
PLAN_DESC=()
PLAN_SYSTEM=()

MISSING_CMDS=()
MISSING_PKGS=()

declare -A CMD_PACKAGE=(
  [librewolf]="librewolf"
  [qs]="quickshell"
  [hyprctl]="hyprland"
  [sddm]="sddm"
  [qml6]="qt6-declarative"
  [sudo]="sudo"
  [magick]="imagemagick"
  [checkupdates]="pacman-contrib"
  [cliphist]="cliphist"
  [rofi]="rofi"
  [wl-copy]="wl-clipboard"
  [fastfetch]="fastfetch"
)

usage() {
  cat <<'EOF'
Uso:
  ./install.sh --list
  ./install.sh [--dry-run | --apply] [--component NAME]... [opciones]
  ./install.sh --uninstall [--component NAME]... [opciones]

Componentes:
  librewolf-profile   user.js, userChrome.css y userContent.css
  librewolf-gtk-theme Hojas CSS del tema GTK/libadwaita
  dotfiles-base       Scripts propios, ajustes por defecto, colores, iconos y versión
  clipboard           Historial de portapapeles con cliphist y menú Rofi
  rofi-config         Menús Rofi usados por Hyprland, capturas y OCR
  quickshell-dotfiles Shell, barra, tema, iconos y ajustes de dotfiles
  quickshell-overview Módulo standalone modificado
  hyprland-config     Configuración base de Hyprland en ~/.config/hypr
  sddm-spanish        /etc/sddm.conf y tema SDDM completo en español (requiere --allow-system)
  shell-history       Instala ~/.bashrc_custom y ~/.zshrc_custom (no edita .bashrc ni .zshrc)
  fastfetch-config    Configuración y logo de Fastfetch en ~/.config/fastfetch
  all                 Todos los componentes

Opciones:
  --dry-run               Solo muestra el plan; no escribe nada
  --apply                 Aplica tras confirmar cada archivo
  --component NAME        Repetible
  --target DIR            Raíz de destino para componentes de usuario (por defecto $HOME)
  --librewolf-profile DIR Perfil de LibreWolf donde instalar
  --gtk-theme-dir DIR     Destino de los CSS GTK (por defecto $TARGET/.config/gtk-4.0)
  --backup-dir DIR        Copia de archivos reemplazados (por defecto dentro de .install-state)
  --allow-external-backup Permite --backup-dir fuera de este repositorio
  --force                 Permite reemplazar archivos existentes (con confirmación)
  --allow-system          Permite componentes que escriben fuera de $HOME
  --install-deps          Autoriza intentar instalar dependencias faltantes con pacman
  --ignore-missing-deps   Continúa aunque falten dependencias (bajo tu responsabilidad)
  --allow-unsupported-os  Continúa fuera de Arch Linux o derivados
  --yes                   No pedir confirmación (solo con --apply o --uninstall)
  --state-dir DIR         Directorio para manifiesto y backups (por defecto .install-state)
  -h, --help              Mostrar esta ayuda

Sin --dry-run, ./install.sh muestra el plan y pide confirmación antes de aplicar.
Los archivos existentes no se reemplazan sin --force y confirmación adicional.
Las copias de archivos reemplazados se guardan por defecto en .install-state/backups/.
EOF
}

die() { printf 'Error: %s\n' "$*" >&2; exit 1; }
warn() { printf 'Aviso: %s\n' "$*" >&2; }

while (($#)); do
  case "$1" in
    --list) usage; exit 0 ;;
    --dry-run) MODE="dry" ;;
    --apply) MODE="apply"; APPLY=1 ;;
    --uninstall) UNINSTALL=1 ;;
    --component)
      (($# >= 2)) || die "--component necesita un nombre"
      COMPONENTS+=("$2"); shift ;;
    --target)
      (($# >= 2)) || die "--target necesita una ruta"
      case "$2" in /*) TARGET="$2" ;; *) TARGET="$PWD/$2" ;; esac
      shift ;;
    --librewolf-profile)
      (($# >= 2)) || die "--librewolf-profile necesita una ruta"
      LIBREWOLF_PROFILE="$2"; shift ;;
    --gtk-theme-dir)
      (($# >= 2)) || die "--gtk-theme-dir necesita una ruta"
      GTK_THEME_DIR="$2"; shift ;;
    --backup-dir)
      (($# >= 2)) || die "--backup-dir necesita una ruta"
      BACKUP_DIR="$2"; shift ;;
    --state-dir)
      (($# >= 2)) || die "--state-dir necesita una ruta"
      STATE_DIR="$2"; MANIFEST_DIR="$STATE_DIR"; MANIFEST="$MANIFEST_DIR/manifest.tsv"; shift ;;
    --allow-external-backup) ALLOW_EXTERNAL_BACKUP=1 ;;
    --allow-unsupported-os) ALLOW_UNSUPPORTED_OS=1 ;;
    --install-deps) ALLOW_PACKAGE_INSTALL=1 ;;
    --ignore-missing-deps) IGNORE_MISSING_DEPS=1 ;;
    --force) FORCE=1 ;;
    --allow-system) ALLOW_SYSTEM=1 ;;
    --yes) ASSUME_YES=1 ;;
    -h|--help) usage; exit 0 ;;
    *) die "opción desconocida: $1" ;;
  esac
  shift
done

if ((ASSUME_YES)) && ((APPLY == 0 && UNINSTALL == 0)); then
  die "--yes requiere --apply o --uninstall"
fi

[[ "$TARGET" == "/" ]] || TARGET="${TARGET%/}"

if ((${#COMPONENTS[@]} == 0)); then
  COMPONENTS+=(all)
fi

valid_components=(librewolf-profile librewolf-gtk-theme dotfiles-base clipboard rofi-config quickshell-dotfiles quickshell-overview hyprland-config sddm-spanish shell-history fastfetch-config)
selected=()
for c in "${COMPONENTS[@]}"; do
  if [[ "$c" == "all" ]]; then
    selected=("${valid_components[@]}")
    break
  fi
  found=0
  for v in "${valid_components[@]}"; do [[ "$c" == "$v" ]] && found=1 && break; done
  ((found)) || die "componente desconocido: $c"
  selected+=("$c")
done

has_cmd() { command -v "$1" >/dev/null 2>&1; }

add_missing_cmd() {
  local cmd="$1" pkg="${CMD_PACKAGE[$1]:-}" item found
  found=0
  for item in "${MISSING_CMDS[@]}"; do
    [[ "$item" == "$cmd" ]] && found=1 && break
  done
  ((found)) || MISSING_CMDS+=("$cmd")
  if [[ -n "$pkg" ]]; then
    found=0
    for item in "${MISSING_PKGS[@]}"; do
      [[ "$item" == "$pkg" ]] && found=1 && break
    done
    ((found)) || MISSING_PKGS+=("$pkg")
  fi
}

need_cmd() { has_cmd "$1" || add_missing_cmd "$1"; }

check_qt6() {
  if ! has_cmd qml6 && ! { has_cmd pkg-config && pkg-config --exists Qt6Quick; }; then
    add_missing_cmd qml6
  fi
}

check_os() {
  local os_release="${SYSTEM_CONFIGS_OS_RELEASE:-/etc/os-release}"
  local id="" like=""

  if [[ -r "$os_release" ]]; then
    id="$(awk -F= '$1 == "ID" {gsub(/"/, "", $2); print $2; exit}' "$os_release" | tr -d '\r')"
    like="$(awk -F= '$1 == "ID_LIKE" {gsub(/"/, "", $2); print $2; exit}' "$os_release" | tr -d '\r')"
  fi

  if [[ -z "${SYSTEM_CONFIGS_OS_RELEASE:-}" && -f /etc/arch-release ]]; then
    return 0
  fi
  if [[ "$id" == "arch" || " $like " == *" arch "* ]]; then
    return 0
  fi
  if ((ALLOW_UNSUPPORTED_OS)); then
    warn "Sistema no reconocido como Arch/derivado (ID='${id:-desconocido}', ID_LIKE='${like:-}').
Se continúa por --allow-unsupported-os."
    return 0
  fi
  die "Este instalador está pensado para Arch Linux o derivados con ID_LIKE=arch.
Detectado: ID='${id:-desconocido}', ID_LIKE='${like:-}'.
Usa --allow-unsupported-os solo si sabes que las rutas y paquetes son compatibles."
}

check_dependencies() {
  MISSING_CMDS=()
  MISSING_PKGS=()
  local c
  for c in "${selected[@]}"; do
    case "$c" in
      librewolf-profile)
        need_cmd librewolf ;;
      clipboard)
        need_cmd cliphist
        need_cmd rofi
        need_cmd wl-copy ;;
      rofi-config)
        need_cmd rofi ;;
      quickshell-dotfiles|quickshell-overview)
        need_cmd qs
        need_cmd hyprctl ;;
      hyprland-config)
        need_cmd hyprctl ;;
      fastfetch-config)
        need_cmd fastfetch ;;
      sddm-spanish)
        if ((ALLOW_SYSTEM)); then
          need_cmd sddm
          check_qt6
          ((EUID == 0)) || need_cmd sudo
        fi ;;
    esac
  done

  if ((${#MISSING_CMDS[@]} == 0)); then
    return 0
  fi
  printf 'Dependencias faltantes:\n' >&2
  local cmd pkg
  for cmd in "${MISSING_CMDS[@]}"; do
    pkg="${CMD_PACKAGE[$cmd]:-}"
    if [[ -n "$pkg" ]]; then
      printf '  - %s (paquete sugerido: %s)\n' "$cmd" "$pkg" >&2
    else
      printf '  - %s\n' "$cmd" >&2
    fi
  done
  return 1
}

handle_missing_dependencies() {
  check_dependencies && return 0
  if ((IGNORE_MISSING_DEPS)); then
    warn "Faltan dependencias; se continúa por --ignore-missing-deps."
    return 0
  fi
  if ((${#MISSING_PKGS[@]} == 0)); then
    die "Faltan comandos sin paquete sugerido. Instálalos manualmente y vuelve a ejecutar."
  fi
  if ! has_cmd pacman; then
    die "Faltan dependencias y no se encontró pacman. Instálalas manualmente:
  ${MISSING_PKGS[*]}"
  fi
  if ((ASSUME_YES)) && ((ALLOW_PACKAGE_INSTALL == 0)); then
    die "Faltan dependencias. Usa --install-deps para autorizar su instalación con pacman."
  fi
  if ((ALLOW_PACKAGE_INSTALL == 0)) && ! confirm "¿Instalar las dependencias faltantes con pacman?"; then
    die "Instalación cancelada: faltan dependencias. Comando sugerido:
  sudo pacman -S --needed -- ${MISSING_PKGS[*]}"
  fi

  local sudo_cmd=()
  ((EUID == 0)) || sudo_cmd=(sudo)
  printf 'Ejecutando: %s pacman -S --needed -- %s\n' "${sudo_cmd[*]:-}" "${MISSING_PKGS[*]}"
  "${sudo_cmd[@]}" pacman -S --needed -- "${MISSING_PKGS[@]}" || die "pacman no pudo instalar las dependencias. Si algún paquete no está en los repositorios oficiales, instálalo manualmente (por ejemplo desde AUR) y vuelve a ejecutar."
  check_dependencies || die "Siguen faltando dependencias después de la instalación."
}

resolve_dest() {
  case "$1" in
    /*) printf '%s\n' "$1" ;;
    *) printf '%s/%s\n' "$TARGET" "$1" ;;
  esac
}

detect_librewolf_profile() {
  if [[ -n "$LIBREWOLF_PROFILE" ]]; then printf '%s\n' "$LIBREWOLF_PROFILE"; return 0; fi
  local base="$TARGET/.config/librewolf/librewolf"
  local ini="$base/profiles.ini"
  [[ -f "$ini" ]] || return 1
  local chosen rel=""
  chosen="$(awk -F= '
    /^\[Install/ {in_install=1; next}
    /^\[/ {in_install=0}
    in_install && /^Default=/ {print $2; exit}
  ' "$ini" | tr -d '\r')"
  if [[ -n "$chosen" ]]; then
    rel="$(awk -F= -v want="$chosen" '
      /^\[Profile/ {in_profile=1; path=""; next}
      /^\[/ {in_profile=0}
      in_profile && /^Path=/ {path=$2}
      in_profile && /^Path=/ && path==want {print path; exit}
    ' "$ini" | tr -d '\r')"
  fi
  if [[ -z "$rel" ]]; then
    rel="$(awk -F= '
      /^\[Profile/ {in_profile=1; path=""; next}
      /^\[/ {in_profile=0}
      in_profile && /^Path=/ {path=$2}
      in_profile && /^Default=/ && $2 == 1 {print path; exit}
    ' "$ini" | tr -d '\r')"
  fi
  [[ -n "$rel" ]] || rel="$(awk -F= '/^Path=/{print $2; exit}' "$ini" | tr -d '\r')"
  [[ -n "$rel" ]] || return 1
  case "$rel" in
    /*) printf '%s\n' "$rel" ;;
    *) printf '%s/%s\n' "$base" "$rel" ;;
  esac
}

add_plan() {
  PLAN_COMP+=("$1"); PLAN_SRC+=("$2"); PLAN_DST+=("$3"); PLAN_DESC+=("$4"); PLAN_SYSTEM+=("$5")
}

add_tree() {
  local comp="$1" srcdir="$2" destdir="$3" desc="$4" system="$5"
  local src rel
  [[ -d "$srcdir" ]] || die "No existe el directorio de origen: $srcdir"
  while IFS= read -r -d '' src; do
    rel="${src#"$srcdir/"}"
    add_plan "$comp" "$src" "$destdir/$rel" "$desc" "$system"
  done < <(find "$srcdir" -type f -print0 | sort -z)
}

build_plan() {
  PLAN_COMP=(); PLAN_SRC=(); PLAN_DST=(); PLAN_DESC=(); PLAN_SYSTEM=()
  local c
  for c in "${selected[@]}"; do
    case "$c" in
      librewolf-profile)
        local prof
        if ! prof="$(detect_librewolf_profile)"; then
          warn "No se pudo detectar el perfil de LibreWolf; usa --librewolf-profile. Componente omitido."
          continue
        fi
        add_plan "$c" "$REPO_DIR/configs/librewolf/user.js" "$prof/user.js" "Activa hojas de estilo de usuario" 0
        add_plan "$c" "$REPO_DIR/configs/librewolf/chrome/userChrome.css" "$prof/chrome/userChrome.css" "Tema de la interfaz (original)" 0
        add_plan "$c" "$REPO_DIR/configs/librewolf/chrome/userContent.css" "$prof/chrome/userContent.css" "Ajustes de nueva pestaña; sin imagen local" 0
        ;;
      librewolf-gtk-theme)
        local gtkdest="${GTK_THEME_DIR:-$TARGET/.config/gtk-4.0}"
        add_tree "$c" "$REPO_DIR/configs/librewolf/gtk-theme/gtk-4.0" "$gtkdest" "Tema GTK/libadwaita modificado" 0
        ;;
      dotfiles-base)
        add_tree "$c" "$REPO_DIR/configs/dotfiles/scripts" "$TARGET/.config/dotfiles/scripts" "Scripts propios de dotfiles" 0
        add_tree "$c" "$REPO_DIR/configs/dotfiles/settings" "$TARGET/.config/dotfiles/settings" "Ajustes por defecto de dotfiles" 0
        add_tree "$c" "$REPO_DIR/configs/dotfiles/assets" "$TARGET/.config/dotfiles/assets" "Iconos propios de dotfiles" 0
        add_tree "$c" "$REPO_DIR/configs/dotfiles/colors" "$TARGET/.config/dotfiles/colors" "Paleta de colores inicial" 0
        add_tree "$c" "$REPO_DIR/configs/dotfiles/bin" "$TARGET/.config/dotfiles/bin" "Utilidades propias de dotfiles" 0
        add_tree "$c" "$REPO_DIR/configs/dotfiles/listeners" "$TARGET/.config/dotfiles/listeners" "Escuchas de GTK y batería" 0
        add_tree "$c" "$REPO_DIR/configs/dotfiles/themes" "$TARGET/.config/dotfiles/themes" "Temas propios de dotfiles" 0
        add_tree "$c" "$REPO_DIR/configs/dotfiles/tpl" "$TARGET/.config/dotfiles/tpl" "Plantillas de shell" 0
        add_plan "$c" "$REPO_DIR/configs/dotfiles/library.sh" "$TARGET/.config/dotfiles/library.sh" "Funciones compartidas de los scripts" 0
        add_plan "$c" "$REPO_DIR/configs/dotfiles/listeners.sh" "$TARGET/.config/dotfiles/listeners.sh" "Arranque de escuchas en segundo plano" 0
        add_plan "$c" "$REPO_DIR/configs/dotfiles/version.json" "$TARGET/.config/dotfiles/version.json" "Versión de la configuración" 0
        ;;
      clipboard)
        add_plan "$c" "$REPO_DIR/configs/dotfiles/scripts/dotfiles-cliphist" "$TARGET/.config/dotfiles/scripts/dotfiles-cliphist" "Historial de portapapeles con cliphist y menú Rofi" 0
        add_plan "$c" "$REPO_DIR/configs/rofi/config-cliphist.rasi" "$TARGET/.config/rofi/config-cliphist.rasi" "Interfaz Rofi del historial de portapapeles" 0
        ;;
      rofi-config)
        add_tree "$c" "$REPO_DIR/configs/rofi" "$TARGET/.config/rofi" "Menús Rofi de Hyprland y capturas" 0
        ;;
      hyprland-config)
        add_tree "$c" "$REPO_DIR/configs/hypr" "$TARGET/.config/hypr" "Configuración base de Hyprland" 0
        ;;
      quickshell-dotfiles)
        add_tree "$c" "$REPO_DIR/configs/quickshell/dotfiles" "$TARGET/.config/quickshell" "Shell, barra e iconos de dotfiles" 0
        add_tree "$c" "$REPO_DIR/configs/quickshell/settings" "$TARGET/.local/share/dotfiles-settings" "Paleta y ajustes de la sesión" 0
        ;;
      quickshell-overview)
        add_tree "$c" "$REPO_DIR/configs/quickshell/overview" "$TARGET/.local/share/quickshell-overview" "Módulo de vista general modificado" 0
        ;;
      sddm-spanish)
        add_plan "$c" "$REPO_DIR/configs/sddm/sddm.conf" "/etc/sddm.conf" "Selección de tema y entorno del greeter" 1
        add_tree "$c" "$REPO_DIR/configs/sddm/dotfiles" "/usr/share/sddm/themes/dotfiles" "Tema SDDM con fechas y textos en español" 1
        ;;
      shell-history)
        add_plan "$c" "$REPO_DIR/configs/shell/bashrc_custom" "$TARGET/.bashrc_custom" "Desactiva historial interactivo en bash" 0
        add_plan "$c" "$REPO_DIR/configs/shell/zshrc_custom" "$TARGET/.zshrc_custom" "Comentario de personalización local de zsh" 0
        ;;
      fastfetch-config)
        add_tree "$c" "$REPO_DIR/configs/fastfetch" "$TARGET/.config/fastfetch" "Configuración y logo de Fastfetch" 0
        ;;
    esac
  done
}

dedupe_plan() {
  local -a c=() src=() dst=() desc=() sys=()
  local -A seen=()
  local i
  for ((i=0; i<${#PLAN_DST[@]}; i++)); do
    local key="${PLAN_DST[$i]}"
    [[ -n "${seen[$key]:-}" ]] && continue
    seen[$key]=1
    c+=("${PLAN_COMP[$i]}"); src+=("${PLAN_SRC[$i]}"); dst+=("${PLAN_DST[$i]}")
    desc+=("${PLAN_DESC[$i]}"); sys+=("${PLAN_SYSTEM[$i]}")
  done
  PLAN_COMP=("${c[@]}"); PLAN_SRC=("${src[@]}"); PLAN_DST=("${dst[@]}")
  PLAN_DESC=("${desc[@]}"); PLAN_SYSTEM=("${sys[@]}")
}

show_plan() {
  local i dest label
  case "$MODE" in
    dry) label="VISTA PREVIA" ;;
    apply) label="APLICACIÓN" ;;
    *) label="VISTA PREVIA (se pedirá confirmación)" ;;
  esac
  printf '\nModo: %s\n' "$label"
  printf 'Destino base: %s\n\n' "$TARGET"
  for ((i=0; i<${#PLAN_SRC[@]}; i++)); do
    dest="$(resolve_dest "${PLAN_DST[$i]}")"
    printf '[%s] %s\n' "${PLAN_COMP[$i]}" "${PLAN_SRC[$i]#"$REPO_DIR/"}"
    printf '     -> %s\n' "$dest"
    printf '     %s\n' "${PLAN_DESC[$i]}"
    if [[ -L "$dest" || -L "$(dirname "$dest")" ]]; then
      warn "La ruta de destino o su directorio es un enlace simbólico; se pedirá confirmación extra."
    fi
  done
  if [[ " ${selected[*]} " == *" sddm-spanish "* ]] && ((ALLOW_SYSTEM == 0)); then
    warn "sddm-spanish está seleccionado pero se omitirá sin --allow-system."
  fi
  printf '\nTotal de archivos en el plan: %s\n' "${#PLAN_SRC[@]}"
}

confirm() {
  local answer
  if ((ASSUME_YES)); then
    return 0
  fi
  read -r -p "$1 [s/N] " answer || return 1
  [[ "$answer" == [sSyY] || "$answer" == "si" || "$answer" == "SI" || "$answer" == "sí" || "$answer" == "SÍ" ]]
}

prepare_backup_dir() {
  if [[ -z "$BACKUP_DIR" ]]; then
    BACKUP_DIR="$MANIFEST_DIR/backups/$(date +%Y%m%d-%H%M%S)"
  fi
  case "$BACKUP_DIR" in
    "$REPO_DIR"/*) ;;
    "$MANIFEST_DIR"/*) ;;
    *)
      ((ALLOW_EXTERNAL_BACKUP)) || die "La copia debe estar dentro de $REPO_DIR o del --state-dir salvo --allow-external-backup"
      ;;
  esac
  mkdir -p "$BACKUP_DIR" || die "No se pudo crear el directorio de copias: $BACKUP_DIR"
}

backup_file() {
  local dest="$1" rel
  [[ -e "$dest" || -L "$dest" ]] || return 0
  rel="${dest#/}"
  mkdir -p "$BACKUP_DIR/$(dirname "$rel")" \
    || die "No se pudo preparar el directorio de copia para $dest. El archivo no se reemplazó."
  if cp -p -- "$dest" "$BACKUP_DIR/$rel" 2>/dev/null; then
    printf 'Copia: %s -> %s\n' "$dest" "$BACKUP_DIR/$rel"
    return 0
  fi
  if ((EUID != 0)) && has_cmd sudo; then
    confirm "¿Usar sudo para copiar $dest antes de reemplazarlo?" \
      || die "No se pudo respaldar $dest. El archivo no se reemplazó."
    if sudo cp -p -- "$dest" "$BACKUP_DIR/$rel"; then
      printf 'Copia: %s -> %s\n' "$dest" "$BACKUP_DIR/$rel"
      return 0
    fi
  fi
  die "No se pudo crear la copia de $dest. No se reemplazó el archivo."
}

record_manifest() {
  local comp="$1" dest="$2" src="$3"
  mkdir -p "$MANIFEST_DIR" || die "No se pudo crear el directorio de estado: $MANIFEST_DIR"
  touch "$MANIFEST" || die "No se pudo escribir el manifiesto: $MANIFEST"
  grep -Fq $'\t'"$dest"$'\t' "$MANIFEST" || printf '%s\t%s\t%s\n' "$comp" "$dest" "$src" >> "$MANIFEST"
}

install_one() {
  local src="$1" dest="$2" comp="$3" system="$4" exists=0 dest_display mode=0644
  [[ -f "$src" ]] || die "No existe el archivo de origen: $src"
  dest="$(resolve_dest "$dest")"
  dest_display="$dest"
  if [[ -d "$dest" && ! -L "$dest" ]]; then
    die "El destino es un directorio y no se puede reemplazar con un archivo: $dest"
  fi
  [[ -e "$dest" ]] && exists=1

  if ((exists)); then
    if ((FORCE == 0)); then
      printf 'Omitido (existe; usa --force para reemplazar): %s\n' "$dest_display"
      return 0
    fi
    confirm "¿Reemplazar archivo existente $dest_display?" || { printf 'Omitido: %s\n' "$dest_display"; return 0; }
  fi
  if [[ -L "$dest" || -L "$(dirname "$dest")" ]]; then
    confirm "La ruta usa enlaces simbólicos. ¿Continuar con $dest_display?" || return 0
  fi
  if ((system)) && ((EUID != 0)); then
    if ((ALLOW_SYSTEM == 0)); then
      printf 'Omitido (requiere --allow-system): %s\n' "$dest_display"
      printf '  Comando manual: sudo install -D -m 0644 %q %q\n' "$src" "$dest_display"
      return 0
    fi
    confirm "¿Usar sudo para escribir $dest_display?" || return 0
  fi
  confirm "¿Instalar $dest_display?" || { printf 'Omitido: %s\n' "$dest_display"; return 0; }

  if [[ -x "$src" ]]; then mode=0755; fi
  backup_file "$dest"
  if ((system)) && ((EUID != 0)); then
    sudo install -D -m "$mode" -- "$src" "$dest" \
      || die "No se pudo instalar $dest con sudo. No se registró en el manifiesto."
  else
    install -D -m "$mode" -- "$src" "$dest" \
      || die "No se pudo instalar $dest. No se registró en el manifiesto."
  fi
  record_manifest "$comp" "$dest" "$src"
  printf 'Instalado: %s\n' "$dest_display"
}

is_allowed_dest() {
  local dest="$1"
  case "$dest" in
    "$TARGET"/*) return 0 ;;
    /etc/sddm.conf) return 0 ;;
    /usr/share/sddm/themes/dotfiles/*) return 0 ;;
    *) return 1 ;;
  esac
}

remove_one() {
  local dest="$1"
  if rm -f -- "$dest" 2>/dev/null; then
    return 0
  fi
  if ((EUID == 0)); then
    die "No se pudo eliminar $dest aunque se ejecuta como root."
  fi
  has_cmd sudo || die "No se puede eliminar $dest: faltan permisos y no hay sudo disponible."
  confirm "¿Usar sudo para eliminar $dest?" || return 1
  sudo rm -f -- "$dest" || die "No se pudo eliminar $dest con sudo."
}

uninstall() {
  if [[ ! -f "$MANIFEST" ]]; then
    printf 'No hay manifiesto de instalación. Revisa INSTALL.md para quitar los archivos manualmente.\n'
    return 0
  fi
  local comp dest src line keep=() tmp_manifest="$MANIFEST.tmp.$$"
  # El manifiesto se lee por el descriptor 3 para que las confirmaciones
  # sigan leyendo de la entrada estándar y no consuman líneas del manifiesto.
  while IFS=$'\t' read -r comp dest src <&3; do
    [[ -n "$dest" ]] || continue
    if ((${#selected[@]})) && [[ "${selected[0]}" != "all" ]]; then
      local match=0 s
      for s in "${selected[@]}"; do [[ "$s" == "$comp" ]] && match=1 && break; done
      ((match)) || { keep+=("$comp"$'\t'"$dest"$'\t'"$src"); continue; }
    fi
    if ! is_allowed_dest "$dest"; then
      warn "Ruta fuera de las raíces permitidas; no se elimina: $dest"
      keep+=("$comp"$'\t'"$dest"$'\t'"$src")
      continue
    fi
    if [[ -d "$dest" && ! -L "$dest" ]]; then
      warn "Es un directorio; no se elimina con este instalador: $dest"
      keep+=("$comp"$'\t'"$dest"$'\t'"$src")
      continue
    fi
    if [[ ! -e "$dest" && ! -L "$dest" ]]; then
      printf 'Ya no existe: %s\n' "$dest"
      continue
    fi
    printf 'Desinstalar: %s (%s)\n' "$dest" "$comp"
    if ! confirm "¿Eliminar ese archivo?"; then
      keep+=("$comp"$'\t'"$dest"$'\t'"$src")
      continue
    fi
    if ! remove_one "$dest"; then
      keep+=("$comp"$'\t'"$dest"$'\t'"$src")
    fi
  done 3< "$MANIFEST"
  {
    for line in "${keep[@]:-}"; do [[ -n "$line" ]] && printf '%s\n' "$line"; done
  } > "$tmp_manifest"
  mv -f -- "$tmp_manifest" "$MANIFEST" || die "No se pudo actualizar el manifiesto: $MANIFEST"
  printf 'Desinstalación terminada. El manifiesto conserva solo los archivos no eliminados.\n'
}

if ((UNINSTALL)); then
  uninstall
  exit 0
fi

check_os
build_plan
dedupe_plan
((${#PLAN_SRC[@]})) || die "El plan quedó vacío; revisa los componentes, dependencias y el perfil de LibreWolf."
show_plan

if [[ "$MODE" == "dry" ]]; then
  check_dependencies || warn "La vista previa no instala dependencias; revisa lo indicado antes de aplicar."
  printf '\nVista previa completada. No se escribió ningún archivo.\n'
  exit 0
fi

handle_missing_dependencies

if [[ "$MODE" == "ask" ]]; then
  confirm "¿Aplicar estos cambios?" || { printf 'Cancelado. No se escribió ningún archivo.\n'; exit 0; }
  APPLY=1
fi

prepare_backup_dir
printf '\nAplicando cambios. Cada archivo requiere confirmación.\n'
for ((i=0; i<${#PLAN_SRC[@]}; i++)); do
  install_one "${PLAN_SRC[$i]}" "${PLAN_DST[$i]}" "${PLAN_COMP[$i]}" "${PLAN_SYSTEM[$i]}"
done
printf '\nProceso terminado. Copias de archivos reemplazados: %s\n' "$BACKUP_DIR"
