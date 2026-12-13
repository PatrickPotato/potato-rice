#!/usr/bin/env bash
# Pruebas del guardado y restauración del fondo animado.
#
# Usa un vídeo cuyo contenido es MP4 pero cuya extensión es .mp3 para comprobar
# que dotfiles-wallpaper detecta el tipo por MIME, conserva la ruta original y
# pide a Quickshell que restaure exactamente ese archivo.

set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
WALLPAPER="$REPO_DIR/configs/dotfiles/scripts/dotfiles-wallpaper"
TMP="$REPO_DIR/.tmp/test-wallpaper-restore.$$"
PASS=0
FAIL=0
SKIP=0

mkdir -p "$TMP/bin" "$TMP/home/.config/dotfiles/settings" \
  "$TMP/home/.config/dotfiles/colors" "$TMP/home/.cache/dotfiles" "$TMP/walls"
cleanup() { rm -rf "$TMP"; rmdir "$REPO_DIR/.tmp" 2>/dev/null || true; }
trap cleanup EXIT

ok() { PASS=$((PASS + 1)); printf 'ok: %s\n' "$1"; }
bad() { FAIL=$((FAIL + 1)); printf 'FALLO: %s\n' "$1" >&2; }
skip() { SKIP=$((SKIP + 1)); printf 'omitida: %s\n' "$1"; }

if ! command -v ffmpeg >/dev/null 2>&1; then
  skip "ffmpeg no está instalado; no se puede crear el vídeo de prueba"
else
  VIDEO="$TMP/walls/fondo animado.mp3"
  ffmpeg -hide_banner -loglevel error -y \
    -f lavfi -i "color=c=blue:s=320x180:r=15:d=2" \
    -c:v mpeg4 -q:v 5 -pix_fmt yuv420p -f mp4 "$VIDEO"
  before="$(sha256sum "$VIDEO" | awk '{print $1}')"
  VIDEO_REAL="$(realpath "$VIDEO")"

  # Ajustes mínimos que dotfiles-wallpaper lee antes de ejecutarse.
  printf '0x0\n' > "$TMP/home/.config/dotfiles/settings/blur.sh"
  printf 'simple\n' > "$TMP/home/.config/dotfiles/settings/wallpaper-transition-effect"
  printf 'off\n' > "$TMP/home/.config/dotfiles/settings/wallpaper-effect"
  printf '%s\n' "$TMP/walls" > "$TMP/home/.config/dotfiles/settings/wallpaper-folder"
  printf 'adaptive\n' > "$TMP/home/.config/dotfiles/settings/theme-palette"
  printf '%s\n' "$VIDEO" > "$TMP/home/.cache/dotfiles/current_wallpaper"

  # qs simulado: registra cada argumento para comprobar la llamada IPC.
  cat > "$TMP/bin/qs" <<'EOF'
#!/usr/bin/env bash
printf '%s\n' "$@" >> "$QS_LOG"
EOF
  chmod +x "$TMP/bin/qs"
  export QS_LOG="$TMP/qs.log"
  : > "$QS_LOG"

  if PATH="$TMP/bin:$PATH" HOME="$TMP/home" \
      bash "$WALLPAPER" --skip-wallpaper --skip-theming "$VIDEO" \
      >"$TMP/out" 2>"$TMP/err"; then
    ok "dotfiles-wallpaper procesa el vídeo de prueba"
  else
    bad "dotfiles-wallpaper falló con el vídeo de prueba"
    sed 's/^/  /' "$TMP/err" >&2 || true
  fi

  CACHE="$TMP/home/.cache/dotfiles/current_wallpaper"
  KIND="$TMP/home/.cache/dotfiles/current_wallpaper.kind"
  if [[ "$(cat "$CACHE")" == "$VIDEO_REAL" ]]; then
    ok "la caché conserva la ruta original del vídeo"
  else
    bad "la caché cambió o acortó la ruta original del vídeo"
  fi

  if [[ "$(cat "$KIND" 2>/dev/null)" == "video" ]]; then
    ok "el tipo se guarda como vídeo según el contenido, no por la extensión"
  else
    bad "el tipo de medio no se detectó como vídeo"
  fi

  if grep -Fxq 'ipc' "$QS_LOG" \
    && grep -Fxq 'call' "$QS_LOG" \
    && grep -Fxq 'wallpaper' "$QS_LOG" \
    && grep -Fxq 'restore' "$QS_LOG" \
    && grep -Fxq "$VIDEO_REAL" "$QS_LOG"; then
    ok "se pide a Quickshell que restaure el vídeo exacto al iniciar"
  else
    bad "no se pidió a Quickshell restaurar el vídeo guardado"
    sed 's/^/  /' "$QS_LOG" >&2 || true
  fi

  after="$(sha256sum "$VIDEO" | awk '{print $1}')"
  if [[ "$before" == "$after" && -f "$VIDEO" ]]; then
    ok "el vídeo original no se renombra ni se modifica"
  else
    bad "el vídeo original fue modificado durante la restauración"
  fi
fi

printf '\n%d prueba(s) correcta(s), %d fallo(s), %d omitida(s).\n' "$PASS" "$FAIL" "$SKIP"
((FAIL == 0))
