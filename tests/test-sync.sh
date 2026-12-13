#!/usr/bin/env bash
# Pruebas locales de sync.sh. Usan un repositorio y un HOME temporales.

set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SYNC="$REPO_DIR/sync.sh"
TMP="$REPO_DIR/.tmp/test-sync.$$"
PASS=0
FAIL=0

mkdir -p "$TMP"
cleanup() { rm -rf "$TMP"; rmdir "$REPO_DIR/.tmp" 2>/dev/null || true; }
trap cleanup EXIT

ok() { PASS=$((PASS + 1)); printf 'ok: %s\n' "$1"; }
bad() { FAIL=$((FAIL + 1)); printf 'FALLO: %s\n' "$1" >&2; }

write_manifest() {
  local file="$1"
  shift
  printf '%b\n' "$@" > "$file"
}

make_fixture() {
  local root="$1"
  mkdir -p "$root/home/.config/app" "$root/repo" "$root/repo/configs/app"
  printf 'version nueva\n' > "$root/home/.config/app/a.conf"
  printf 'secreto\n' > "$root/home/.config/app/private.key"
  printf 'registro\n' > "$root/home/.config/app/debug.log"
  : > "$root/excludes"
  printf '%s\n' '*.key' '*.log' '.git' > "$root/excludes"
  write_manifest "$root/manifest" ".config/app\tconfigs/app"
}

run_sync() {
  local root="$1"
  shift
  SYNC_HOME="$root/home" \
  SYNC_REPO="$root/repo" \
  SYNC_MANIFEST="$root/manifest" \
  SYNC_EXCLUDES="$root/excludes" \
    "$SYNC" "$@"
}

bash -n "$SYNC" && ok "sintaxis de sync.sh"

make_fixture "$TMP/dry"
out="$(run_sync "$TMP/dry" --dry-run)"
if [[ "$out" == *"VISTA PREVIA"* && "$out" == *"[NUEVO"* && ! -e "$TMP/dry/repo/configs/app/a.conf" ]]; then
  ok "--dry-run muestra el plan y no escribe"
else
  bad "--dry-run escribió o no mostró el plan"
fi

out="$(run_sync "$TMP/dry" --dry-run --verbose)"
if [[ "$out" == *"EXCLUIDO"* && "$out" == *"private.key"* && "$out" == *"debug.log"* ]]; then
  ok "las exclusiones se aplican y se muestran con --verbose"
else
  bad "las exclusiones no se aplicaron o no se mostraron"
fi

out="$(run_sync "$TMP/dry" --apply --yes)"
if [[ -f "$TMP/dry/repo/configs/app/a.conf" ]] \
  && grep -q 'version nueva' "$TMP/dry/repo/configs/app/a.conf" \
  && [[ ! -e "$TMP/dry/repo/configs/app/private.key" ]] \
  && [[ ! -e "$TMP/dry/repo/configs/app/debug.log" ]]; then
  ok "--apply --yes copia solo lo permitido"
else
  bad "--apply --yes no copió lo esperado o copió archivos excluidos"
fi

# Un archivo existente y distinto no se sobrescribe al responder "n".
make_fixture "$TMP/keep"
printf 'version anterior\n' > "$TMP/keep/repo/configs/app/a.conf"
out="$(printf 'n\n' | run_sync "$TMP/keep" --apply)"
if grep -q 'version anterior' "$TMP/keep/repo/configs/app/a.conf" && [[ "$out" == *"OMITIDO"* ]]; then
  ok "no sobrescribe sin confirmación"
else
  bad "sobrescribió sin confirmación o no mostró OMITIDO"
fi

# Respondiendo "s" sí se sobrescribe.
out="$(printf 's\n' | run_sync "$TMP/keep" --apply)"
if grep -q 'version nueva' "$TMP/keep/repo/configs/app/a.conf" && [[ "$out" == *"COPIADO"* ]]; then
  ok "sobrescribe tras confirmar"
else
  bad "no sobrescribió tras confirmar"
fi

# El modo por defecto pide confirmación global y se puede cancelar.
make_fixture "$TMP/ask"
out="$(printf 'n\n' | run_sync "$TMP/ask")"
if [[ "$out" == *"Cancelado"* && ! -e "$TMP/ask/repo/configs/app/a.conf" ]]; then
  ok "el modo por defecto cancela sin escribir"
else
  bad "el modo por defecto escribió tras cancelar"
fi

# Una ruta ausente se avisa en la vista previa y bloquea la aplicación.
make_fixture "$TMP/missing"
write_manifest "$TMP/missing/manifest" ".config/app\tconfigs/app" ".config/no-existe\tconfigs/no-existe"
out="$(run_sync "$TMP/missing" --dry-run)"
if [[ "$out" == *"FALTA"* ]]; then
  ok "la vista previa muestra rutas ausentes"
else
  bad "la vista previa no mostró la ruta ausente"
fi
set +e
run_sync "$TMP/missing" --apply --yes >/dev/null 2>&1
rc=$?
set -e
if ((rc != 0)); then
  ok "la aplicación se bloquea si falta un origen"
else
  bad "la aplicación continuó con un origen ausente"
fi

# Un destino fuera del repositorio se rechaza.
make_fixture "$TMP/escape"
write_manifest "$TMP/escape/manifest" ".config/app\t../fuera"
set +e
out="$(run_sync "$TMP/escape" --dry-run 2>&1)"
rc=$?
set -e
if ((rc != 0)) && [[ "$out" == *"destino no puede contener"* ]]; then
  ok "rechaza destinos fuera del repositorio"
else
  bad "no rechazó un destino fuera del repositorio (rc=$rc)"
fi

printf '\n%d prueba(s) correcta(s), %d fallo(s).\n' "$PASS" "$FAIL"
((FAIL == 0))
