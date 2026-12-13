#!/usr/bin/env bash
# Sincroniza los dotfiles activos del usuario hacia este repositorio.
#
# Solo copia las rutas indicadas en sync-manifest.tsv y aplica las
# exclusiones explícitas de sync-excludes.txt. No detecta secretos de forma
# automática ni recorre el sistema en busca de configuraciones.
#
# Uso habitual:
#   ./sync.sh --dry-run    # ver qué cambiaría
#   ./sync.sh              # ver el plan y pedir confirmación
#   ./sync.sh --apply      # aplicar, confirmando cada archivo sobrescrito

set -euo pipefail

REPO_DIR="${SYNC_REPO:-$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)}"
REPO_DIR="$(realpath -m -- "$REPO_DIR")"
SOURCE_ROOT="${SYNC_HOME:-$HOME}"
MANIFEST="${SYNC_MANIFEST:-$REPO_DIR/sync-manifest.tsv}"
EXCLUDES="${SYNC_EXCLUDES:-$REPO_DIR/sync-excludes.txt}"

MODE="ask" # ask | dry | apply
ASSUME_YES=0
IGNORE_MISSING=0
VERBOSE=0

PLAN_SRC=()
PLAN_DST=()
PLAN_REL=()
PLAN_STATUS=()

MISSING=()
EXCLUDE_PATTERNS=()
declare -A SEEN_DEST=()

NEW_COUNT=0
MOD_COUNT=0
SAME_COUNT=0
CONFLICT_COUNT=0
EXCLUDED_COUNT=0
MISSING_COUNT=0

COPIED_COUNT=0
SKIPPED_COUNT=0

usage() {
  cat <<'EOF'
Uso:
  ./sync.sh [--dry-run | --apply] [opciones]

Sincroniza hacia este repositorio únicamente las rutas indicadas en
sync-manifest.tsv. Las exclusiones se definen en sync-excludes.txt.

Opciones:
  --dry-run            Muestra el plan y termina sin escribir nada.
  --apply              Aplica el plan. Pregunta antes de sobrescribir archivos.
  --yes                No pregunta nada. Solo válido junto con --apply.
  --ignore-missing     Continúa aunque falte alguna ruta de origen.
  --verbose            Muestra también archivos iguales y excluidos.
  --manifest ARCHIVO   Usa otro manifiesto (por defecto sync-manifest.tsv).
  --excludes ARCHIVO   Usa otro archivo de exclusiones.
  --home DIR           Usa DIR como raíz de los orígenes relativos (por defecto $HOME).
  -h, --help           Muestra esta ayuda.

Sin --dry-run ni --apply, el programa muestra el plan, pide confirmación
global y después confirma cada archivo que ya exista en el repositorio.

Variables de entorno equivalentes:
  SYNC_HOME, SYNC_MANIFEST, SYNC_EXCLUDES, SYNC_REPO

Formato del manifiesto (una ruta por línea, separadas por un tabulador):
  .config/hypr<TAB>configs/hypr
  .zshrc<TAB>configs/shell/zshrc

Las rutas de origen relativas se resuelven desde $HOME. Las absolutas se usan
tal cual. Los destinos son siempre relativos al repositorio.

Este programa no borra archivos del repositorio que ya no existan en el
sistema. Para eliminar algo, hazlo manualmente y revisa el cambio con git.

El programa no analiza el contenido de los archivos. Las claves, tokens,
contraseñas, cookies o valores personales deben excluirse mediante patrones en
sync-excludes.txt, omitiendo la ruta en el manifiesto o sustituyéndola por una
plantilla revisada.
EOF
}

die() { printf 'Error: %s\n' "$*" >&2; exit 1; }
warn() { printf 'Aviso: %s\n' "$*" >&2; }

while (($#)); do
  case "$1" in
    --dry-run) MODE="dry" ;;
    --apply) MODE="apply" ;;
    --yes) ASSUME_YES=1 ;;
    --ignore-missing) IGNORE_MISSING=1 ;;
    --verbose) VERBOSE=1 ;;
    --manifest)
      (($# >= 2)) || die "--manifest necesita una ruta"
      MANIFEST="$2"; shift ;;
    --excludes)
      (($# >= 2)) || die "--excludes necesita una ruta"
      EXCLUDES="$2"; shift ;;
    --home)
      (($# >= 2)) || die "--home necesita una ruta"
      SOURCE_ROOT="$2"; shift ;;
    -h|--help) usage; exit 0 ;;
    *) die "opción desconocida: $1" ;;
  esac
  shift
done

if ((ASSUME_YES)) && [[ "$MODE" != "apply" ]]; then
  die "--yes solo puede usarse junto con --apply"
fi

[[ -f "$MANIFEST" ]] || die "No existe el manifiesto: $MANIFEST"
[[ -r "$MANIFEST" ]] || die "No se puede leer el manifiesto: $MANIFEST"
[[ -f "$EXCLUDES" ]] || die "No existe el archivo de exclusiones: $EXCLUDES (créalo vacío si no quieres excluir nada)"
[[ -r "$EXCLUDES" ]] || die "No se puede leer el archivo de exclusiones: $EXCLUDES"
[[ -d "$SOURCE_ROOT" ]] || die "No existe la raíz de origen: $SOURCE_ROOT"
[[ -d "$REPO_DIR" ]] || die "No existe el repositorio de destino: $REPO_DIR"

while IFS= read -r pattern || [[ -n "$pattern" ]]; do
  pattern="${pattern%$'\r'}"
  [[ -z "$pattern" || "$pattern" == \#* ]] && continue
  EXCLUDE_PATTERNS+=("$pattern")
done < "$EXCLUDES"

# Compara una ruta con los patrones. Además de la ruta completa y el nombre
# del archivo, se comprueban los directorios que la contienen, de modo que una
# regla como ".git" excluya todo su contenido.
matches_exclusion() {
  local rel="$1" pattern prefix="" base part
  local -a parts
  base="${rel##*/}"

  for pattern in "${EXCLUDE_PATTERNS[@]}"; do
    [[ "$rel" == $pattern ]] && return 0
    [[ "$base" == $pattern ]] && return 0
  done

  local IFS='/'
  read -r -a parts <<< "$rel"
  for part in "${parts[@]}"; do
    [[ -z "$part" ]] && continue
    if [[ -z "$prefix" ]]; then
      prefix="$part"
    else
      prefix="$prefix/$part"
    fi
    for pattern in "${EXCLUDE_PATTERNS[@]}"; do
      [[ "$part" == $pattern || "$prefix" == $pattern ]] && return 0
    done
  done
  return 1
}

display_source() {
  local path="$1"
  if [[ "$path" == "$SOURCE_ROOT"/* ]]; then
    printf '~/%s' "${path#"$SOURCE_ROOT"/}"
  else
    printf '%s' "$path"
  fi
}

display_dest() {
  local path="$1"
  printf '%s' "${path#"$REPO_DIR"/}"
}

add_plan_item() {
  local src="$1" dest="$2" rel="$3"
  local dest_real status

  if matches_exclusion "$rel"; then
    EXCLUDED_COUNT=$((EXCLUDED_COUNT + 1))
    if ((VERBOSE)); then
      printf '[EXCLUIDO]  %s\n' "$(display_source "$src")"
    fi
    return 0
  fi

  dest_real="$(realpath -m -- "$dest")" \
    || die "No se pudo resolver el destino: $dest"
  case "$dest_real" in
    "$REPO_DIR"/*) ;;
    *) die "El destino queda fuera del repositorio: $dest" ;;
  esac

  if [[ -n "${SEEN_DEST[$dest_real]:-}" ]]; then
    die "Destino duplicado en el manifiesto: $(display_dest "$dest")"
  fi
  SEEN_DEST["$dest_real"]=1

  if [[ ! -e "$dest" ]]; then
    status="NUEVO"
    NEW_COUNT=$((NEW_COUNT + 1))
  elif [[ -d "$dest" ]]; then
    status="CONFLICTO"
    CONFLICT_COUNT=$((CONFLICT_COUNT + 1))
  elif cmp -s -- "$src" "$dest"; then
    status="IGUAL"
    SAME_COUNT=$((SAME_COUNT + 1))
  else
    status="MODIFICADO"
    MOD_COUNT=$((MOD_COUNT + 1))
  fi

  PLAN_SRC+=("$src")
  PLAN_DST+=("$dest")
  PLAN_REL+=("$rel")
  PLAN_STATUS+=("$status")
}

add_source_entry() {
  local src="$1" destroot="$2" file rel

  if [[ -d "$src" ]]; then
    while IFS= read -r -d '' file; do
      rel="${file#"$src"/}"
      add_plan_item "$file" "$destroot/$rel" "$rel"
    done < <(find -L -- "$src" -type f -print0 | LC_ALL=C sort -z)
  elif [[ -f "$src" ]]; then
    rel="${src##*/}"
    add_plan_item "$src" "$destroot" "$rel"
  else
    MISSING+=("$src -> $destroot")
    MISSING_COUNT=$((MISSING_COUNT + 1))
  fi
}

build_plan() {
  local line src dst line_no=0

  while IFS= read -r line || [[ -n "$line" ]]; do
    line_no=$((line_no + 1))
    line="${line%$'\r'}"
    [[ "$line" =~ ^[[:space:]]*(#|$) ]] && continue

    [[ "$line" == *$'\t'* ]] \
      || die "Línea $line_no del manifiesto: faltan las dos columnas separadas por tabulador"

    src="${line%%$'\t'*}"
    dst="${line#*$'\t'}"

    [[ "$dst" != *$'\t'* ]] \
      || die "Línea $line_no del manifiesto: hay más de dos columnas"
    [[ -n "$src" && -n "$dst" ]] \
      || die "Línea $line_no del manifiesto: origen o destino vacío"

    case "$src" in
      '~/'*) src="$SOURCE_ROOT/${src#~/}" ;;
      /*) ;;
      *) src="$SOURCE_ROOT/$src" ;;
    esac

    case "$dst" in
      /*) die "Línea $line_no del manifiesto: el destino debe ser relativo al repositorio" ;;
      ..|../*|*/..|*/../*) die "Línea $line_no del manifiesto: el destino no puede contener '..'" ;;
    esac

    add_source_entry "$src" "$REPO_DIR/$dst"
  done < "$MANIFEST"
}

print_plan() {
  local i missing
  printf 'VISTA PREVIA — origen: %s\n' "$SOURCE_ROOT"
  printf 'Repositorio: %s\n' "$REPO_DIR"
  printf 'Manifiesto: %s\n\n' "$MANIFEST"

  for ((i = 0; i < ${#PLAN_SRC[@]}; i++)); do
    case "${PLAN_STATUS[$i]}" in
      IGUAL)
        ((VERBOSE)) && printf '[%-10s] %s -> %s\n' \
          "${PLAN_STATUS[$i]}" \
          "$(display_source "${PLAN_SRC[$i]}")" \
          "$(display_dest "${PLAN_DST[$i]}")"
        ;;
      *)
        printf '[%-10s] %s -> %s\n' \
          "${PLAN_STATUS[$i]}" \
          "$(display_source "${PLAN_SRC[$i]}")" \
          "$(display_dest "${PLAN_DST[$i]}")"
        ;;
    esac
  done

  for missing in "${MISSING[@]}"; do
    printf '[%-10s] %s\n' "FALTA" "$(display_source "${missing%% -> *}")"
  done

  printf '\nResumen: %d nuevos, %d modificados, %d iguales, %d conflictos, %d excluidos, %d ausentes.\n' \
    "$NEW_COUNT" "$MOD_COUNT" "$SAME_COUNT" "$CONFLICT_COUNT" "$EXCLUDED_COUNT" "$MISSING_COUNT"

  if ((EXCLUDED_COUNT > 0)); then
    printf 'Exclusiones aplicadas desde: %s (usa --verbose para verlas).\n' "$EXCLUDES"
  fi
}

ask_yes() {
  local prompt="$1" reply
  printf '%s' "$prompt" >&2
  if ! read -r reply; then
    printf '\n' >&2
    return 1
  fi
  [[ "$reply" =~ ^[sSyY]$ ]]
}

copy_one() {
  local src="$1" dest="$2"
  mkdir -p -- "$(dirname -- "$dest")"
  cp -L -p --remove-destination -- "$src" "$dest"
}

apply_plan() {
  local i status reply overwrite_all=0

  if ((MISSING_COUNT > 0 && !IGNORE_MISSING)); then
    die "Hay $MISSING_COUNT ruta(s) de origen ausente(s). Corrige el manifiesto o usa --ignore-missing."
  fi

  if ((NEW_COUNT + MOD_COUNT == 0)); then
    printf 'No hay archivos nuevos ni modificados que copiar.\n'
    return 0
  fi

  if [[ "$MODE" == "ask" ]] && ! ask_yes "¿Sincronizar $((NEW_COUNT + MOD_COUNT)) archivo(s)? [s/N] "; then
    printf 'Cancelado. No se escribió nada.\n'
    return 0
  fi

  for ((i = 0; i < ${#PLAN_SRC[@]}; i++)); do
    status="${PLAN_STATUS[$i]}"

    case "$status" in
      NUEVO)
        copy_one "${PLAN_SRC[$i]}" "${PLAN_DST[$i]}"
        COPIED_COUNT=$((COPIED_COUNT + 1))
        printf '[COPIADO]   %s\n' "$(display_dest "${PLAN_DST[$i]}")"
        ;;
      MODIFICADO)
        if ((ASSUME_YES || overwrite_all)); then
          copy_one "${PLAN_SRC[$i]}" "${PLAN_DST[$i]}"
          COPIED_COUNT=$((COPIED_COUNT + 1))
          printf '[COPIADO]   %s\n' "$(display_dest "${PLAN_DST[$i]}")"
          continue
        fi

        printf '\nEl archivo ya existe en el repositorio y es distinto:\n'
        printf '  origen:  %s\n' "$(display_source "${PLAN_SRC[$i]}")"
        printf '  destino: %s\n' "$(display_dest "${PLAN_DST[$i]}")"

        while true; do
          printf '¿Sobrescribir? [s/N/t=todos/d=ver diferencias/q=salir] ' >&2
          if ! read -r reply; then
            reply="n"
          fi
          case "${reply,,}" in
            s|si|sí|y|yes)
              copy_one "${PLAN_SRC[$i]}" "${PLAN_DST[$i]}"
              COPIED_COUNT=$((COPIED_COUNT + 1))
              printf '[COPIADO]   %s\n' "$(display_dest "${PLAN_DST[$i]}")"
              break
              ;;
            t|todo|todos)
              overwrite_all=1
              copy_one "${PLAN_SRC[$i]}" "${PLAN_DST[$i]}"
              COPIED_COUNT=$((COPIED_COUNT + 1))
              printf '[COPIADO]   %s\n' "$(display_dest "${PLAN_DST[$i]}")"
              break
              ;;
            d|diff|diferencias)
              diff -u --label "repositorio/${PLAN_REL[$i]}" \
                --label "origen/${PLAN_REL[$i]}" \
                "${PLAN_DST[$i]}" "${PLAN_SRC[$i]}" || true
              ;;
            q|salir)
              printf 'Detenido. Se conservaron los cambios ya copiados.\n'
              printf 'Copiados: %d. Omitidos: %d.\n' "$COPIED_COUNT" "$SKIPPED_COUNT"
              return 0
              ;;
            n|no|'')
              SKIPPED_COUNT=$((SKIPPED_COUNT + 1))
              printf '[OMITIDO]   %s\n' "$(display_dest "${PLAN_DST[$i]}")"
              break
              ;;
            *)
              printf 'Respuesta no válida. Usa s, n, t, d o q.\n' >&2
              ;;
          esac
        done
        ;;
      CONFLICTO)
        warn "Se omite porque el destino es un directorio: $(display_dest "${PLAN_DST[$i]}")"
        SKIPPED_COUNT=$((SKIPPED_COUNT + 1))
        ;;
    esac
  done

  printf '\nListo. Copiados: %d. Omitidos: %d.\n' "$COPIED_COUNT" "$SKIPPED_COUNT"
  printf 'Revisa los cambios antes de confirmarlos:\n  git -C %q diff\n' "$REPO_DIR"
}

build_plan
print_plan

case "$MODE" in
  dry)
    printf '\nVista previa: no se escribió ningún archivo.\n'
    ;;
  ask|apply)
    apply_plan
    ;;
esac
