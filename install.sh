#!/usr/bin/env bash
# Instalador local, selectivo y sin red para System Configs.
# Por defecto solo muestra la vista previa; escribe únicamente con --apply.

set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
MANIFEST_DIR="$REPO_DIR/.install-state"
MANIFEST="$MANIFEST_DIR/manifest.tsv"

MODE="dry"
TARGET="$HOME"
APPLY=0
UNINSTALL=0
FORCE=0
ALLOW_SYSTEM=0
ALLOW_EXTERNAL_BACKUP=0
BACKUP_DIR=""
LIBREWOLF_PROFILE=""
GTK_THEME_DIR=""
COMPONENTS=()

PLAN_COMP=()
PLAN_SRC=()
PLAN_DST=()
PLAN_DESC=()
PLAN_SYSTEM=()

usage() {
  cat <<'EOF'
Uso:
  ./install.sh --list
  ./install.sh [--dry-run | --apply] [--component NAME]... [opciones]
  ./install.sh --uninstall [--component NAME]... [--target DIR]

Componentes:
  librewolf-profile   user.js, userChrome.css y userContent.css
  librewolf-gtk-theme Hojas CSS del tema GTK/libadwaita
  quickshell-ml4w     Shell, barra, tema, iconos y ajustes de ML4W
  quickshell-overview Módulo standalone modificado
  sddm-spanish        /etc/sddm.conf y tema SDDM en español (requiere --allow-system)
  shell-history       Fragmentos opcionales de ~/.bashrc y ~/.zshrc
  all                 Todos los componentes

Opciones:
  --dry-run               Vista previa (predeterminado)
  --apply                 Aplicar cambios tras confirmación por archivo
  --component NAME        Repetible
  --target DIR            Raíz de destino para componentes de usuario (por defecto $HOME)
  --librewolf-profile DIR Perfil de LibreWolf donde instalar
  --gtk-theme-dir DIR     Destino de los CSS GTK (por defecto $TARGET/.config/gtk-4.0)
  --backup-dir DIR        Copia de los archivos que se van a reemplazar
  --allow-external-backup Permite --backup-dir fuera de este repositorio
  --force                 Permite reemplazar archivos existentes (con confirmación)
  --allow-system          Permite componentes que escriben fuera de $HOME
  --uninstall             Quitar solo lo registrado en el manifiesto local
  -h, --help              Mostrar esta ayuda

Sin --apply no se escribe nada. No se crean copias automáticamente.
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
    --allow-external-backup) ALLOW_EXTERNAL_BACKUP=1 ;;
    --force) FORCE=1 ;;
    --allow-system) ALLOW_SYSTEM=1 ;;
    -h|--help) usage; exit 0 ;;
    *) die "opción desconocida: $1" ;;
  esac
  shift
done

if ((${#COMPONENTS[@]} == 0)); then
  COMPONENTS+=(all)
fi

valid_components=(librewolf-profile librewolf-gtk-theme quickshell-ml4w quickshell-overview sddm-spanish shell-history)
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
        add_plan "$c" "$REPO_DIR/configs/librewolf/chrome/userChrome.css" "$prof/chrome/userChrome.css" "Tema de la interfaz (Frieren Fox adaptado)" 0
        add_plan "$c" "$REPO_DIR/configs/librewolf/chrome/userContent.css" "$prof/chrome/userContent.css" "Ajustes de nueva pestaña; sin imagen local" 0
        ;;
      librewolf-gtk-theme)
        local gtkdest="${GTK_THEME_DIR:-$TARGET/.config/gtk-4.0}"
        add_tree "$c" "$REPO_DIR/configs/librewolf/gtk-theme/gtk-4.0" "$gtkdest" "Tema GTK/libadwaita modificado" 0
        ;;
      quickshell-ml4w)
        add_tree "$c" "$REPO_DIR/configs/quickshell/ml4w" "$TARGET/.config/quickshell" "Shell, barra e iconos de ML4W" 0
        add_tree "$c" "$REPO_DIR/configs/quickshell/settings" "$TARGET/.local/share/ml4w-dotfiles-settings" "Paleta y ajustes de la sesión" 0
        ;;
      quickshell-overview)
        add_tree "$c" "$REPO_DIR/configs/quickshell/overview" "$TARGET/.local/share/quickshell-overview" "Módulo de vista general modificado" 0
        ;;
      sddm-spanish)
        add_plan "$c" "$REPO_DIR/configs/sddm/sddm.conf" "/etc/sddm.conf" "Selección de tema y entorno del greeter" 1
        add_tree "$c" "$REPO_DIR/configs/sddm/ml4w" "/usr/share/sddm/themes/ml4w" "Tema SDDM con fechas y textos en español" 1
        ;;
      shell-history)
        add_plan "$c" "$REPO_DIR/configs/shell/bashrc_custom" "$TARGET/.bashrc_custom" "Desactiva historial interactivo en bash" 0
        add_plan "$c" "$REPO_DIR/configs/shell/zshrc_custom" "$TARGET/.zshrc_custom" "Comentario de personalización local de zsh" 0
        ;;
    esac
  done
}

check_dependencies() {
  local c
  for c in "${selected[@]}"; do
    case "$c" in
      librewolf-profile|librewolf-gtk-theme)
        command -v librewolf >/dev/null 2>&1 || warn "No se encontró 'librewolf' en PATH." ;;
      quickshell-ml4w|quickshell-overview)
        command -v qs >/dev/null 2>&1 || warn "No se encontró 'qs' (Quickshell) en PATH."
        command -v hyprctl >/dev/null 2>&1 || warn "No se encontró 'hyprctl' (Hyprland) en PATH." ;;
      sddm-spanish)
        command -v sddm >/dev/null 2>&1 || warn "No se encontró 'sddm' en PATH."
        if ! command -v qml6 >/dev/null 2>&1 && ! { command -v pkg-config >/dev/null 2>&1 && pkg-config --exists Qt6Quick; }; then
          warn "No se verificó Qt 6 (qml6 o pkg-config Qt6Quick)."
        fi ;;
    esac
  done
}

show_plan() {
  local i dest
  printf '\nModo: %s\n' "$([[ "$MODE" == "apply" ]] && printf 'APLICACIÓN' || printf 'VISTA PREVIA')"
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
  printf '\nTotal de archivos en el plan: %s\n' "${#PLAN_SRC[@]}"
}

confirm() {
  local answer
  read -r -p "$1 [s/N] " answer || return 1
  [[ "$answer" == [sSyY] || "$answer" == "si" || "$answer" == "SI" || "$answer" == "sí" || "$answer" == "SÍ" ]]
}

prepare_backup_dir() {
  [[ -n "$BACKUP_DIR" ]] || return 0
  case "$BACKUP_DIR" in
    "$REPO_DIR"/*) ;;
    *)
      ((ALLOW_EXTERNAL_BACKUP)) || die "La copia debe estar dentro de $REPO_DIR salvo --allow-external-backup"
      ;;
  esac
  mkdir -p "$BACKUP_DIR"
}

backup_file() {
  local dest="$1"
  [[ -n "$BACKUP_DIR" && -f "$dest" ]] || return 0
  local rel="${dest#/}"
  mkdir -p "$BACKUP_DIR/$rel"
  cp -p -- "$dest" "$BACKUP_DIR/$rel/$(basename "$dest")"
}

record_manifest() {
  local comp="$1" dest="$2" src="$3"
  mkdir -p "$MANIFEST_DIR"
  touch "$MANIFEST"
  grep -Fq $'\t'"$dest"$'\t' "$MANIFEST" || printf '%s\t%s\t%s\n' "$comp" "$dest" "$src" >> "$MANIFEST"
}

install_one() {
  local src="$1" dest="$2" comp="$3" system="$4" exists=0 dest_display
  dest="$(resolve_dest "$dest")"
  dest_display="$dest"
  [[ -f "$dest" ]] && exists=1

  if ((exists)); then
    ((FORCE)) || { printf 'Omitido (existe): %s\n' "$dest_display"; return 0; }
    confirm "¿Reemplazar archivo existente $dest_display?" || { printf 'Omitido: %s\n' "$dest_display"; return 0; }
  fi
  if [[ -L "$dest" || -L "$(dirname "$dest")" ]]; then
    confirm "La ruta usa enlaces simbólicos. ¿Continuar con $dest_display?" || return 0
  fi
  if ((system)) && ((EUID != 0)); then
    ((ALLOW_SYSTEM)) || { printf 'Omitido (requiere --allow-system): %s\n' "$dest_display"; return 0; }
    confirm "¿Usar sudo para escribir $dest_display?" || return 0
  fi
  confirm "¿Instalar $dest_display?" || { printf 'Omitido: %s\n' "$dest_display"; return 0; }

  backup_file "$dest"
  if ((system)) && ((EUID != 0)); then
    sudo install -D -m 0644 -- "$src" "$dest"
  else
    install -D -m 0644 -- "$src" "$dest"
  fi
  record_manifest "$comp" "$dest" "$src"
  printf 'Instalado: %s\n' "$dest_display"
}

uninstall() {
  if [[ ! -f "$MANIFEST" ]]; then
    printf 'No hay manifiesto de instalación. Revisa INSTALL.md para quitar los archivos manualmente.\n'
    return 0
  fi
  local comp dest src line keep=() answer
  while IFS=$'\t' read -r comp dest src; do
    [[ -n "$dest" ]] || continue
    if ((${#selected[@]})) && [[ "${selected[0]}" != "all" ]]; then
      local match=0 s
      for s in "${selected[@]}"; do [[ "$s" == "$comp" ]] && match=1 && break; done
      ((match)) || { keep+=("$comp"$'\t'"$dest"$'\t'"$src"); continue; }
    fi
    printf 'Desinstalar: %s (%s)\n' "$dest" "$comp"
    if ! confirm "¿Eliminar ese archivo?"; then
      keep+=("$comp"$'\t'"$dest"$'\t'"$src")
      continue
    fi
    rm -f -- "$dest"
  done < "$MANIFEST"
  : > "$MANIFEST"
  for line in "${keep[@]:-}"; do [[ -n "$line" ]] && printf '%s\n' "$line" >> "$MANIFEST"; done
  printf 'Desinstalación terminada. El manifiesto conserva solo los archivos no eliminados.\n'
}

if ((UNINSTALL)); then
  uninstall
  exit 0
fi

build_plan
((${#PLAN_SRC[@]})) || die "El plan quedó vacío; revisa los componentes y dependencias."
check_dependencies
show_plan

if ((APPLY == 0)); then
  printf '\nVista previa completada. No se escribió ningún archivo.\n'
  exit 0
fi

prepare_backup_dir
printf '\nAplicando cambios. Cada archivo requiere confirmación.\n'
for ((i=0; i<${#PLAN_SRC[@]}; i++)); do
  install_one "${PLAN_SRC[$i]}" "${PLAN_DST[$i]}" "${PLAN_COMP[$i]}" "${PLAN_SYSTEM[$i]}"
done
printf '\nProceso terminado. No se crearon copias salvo que hayas indicado --backup-dir.\n'
