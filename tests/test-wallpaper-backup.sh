#!/usr/bin/env bash
# Pruebas del fotograma estático de respaldo del fondo animado.
#
# Comprueba que dotfiles-wallpaper captura y persiste un JPEG del vídeo, que lo
# aplica con awww, que reutiliza la captura mientras el vídeo no cambie, que la
# invalida al cambiar de vídeo o al volver a una imagen, y que el script de
# arranque solo aplica un respaldo que corresponde al vídeo actual.

set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
WALLPAPER="$REPO_DIR/configs/dotfiles/scripts/dotfiles-wallpaper"
BACKUP_HELPER="$REPO_DIR/configs/dotfiles/scripts/dotfiles-video-backup"
AUTOSTART="$REPO_DIR/configs/dotfiles/scripts/dotfiles-autostart"
TMP="$REPO_DIR/.tmp/test-wallpaper-backup.$$"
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

# --- Arranque: el fotograma se aplica antes de crear la superficie de vídeo ---
BACKUP_LINE="$(grep -n 'dotfiles-video-backup apply' "$AUTOSTART" | cut -d: -f1)"
QS_LINE="$(grep -n '^qs &$' "$AUTOSTART" | cut -d: -f1)"
if [[ -n "$BACKUP_LINE" && -n "$QS_LINE" && "$BACKUP_LINE" -lt "$QS_LINE" ]]; then
  ok "dotfiles-autostart aplica el fotograma antes de iniciar Quickshell"
else
  bad "dotfiles-autostart no aplica el fotograma antes de Quickshell"
fi

if ! command -v ffmpeg >/dev/null 2>&1; then
  skip "ffmpeg no está instalado; no se puede crear el vídeo de prueba"
else
  # awww simulado: solo registra la imagen aplicada; nunca toca el escritorio.
  cat > "$TMP/bin/awww" <<'EOF'
#!/usr/bin/env bash
case "$1" in
  --version) echo "awww 0.12.1" ;;
  query) exit 0 ;;
  img) printf '%s\n' "$2" >> "$AWWW_LOG" ;;
esac
EOF
  chmod +x "$TMP/bin/awww"
  export AWWW_LOG="$TMP/awww.log"
  : > "$AWWW_LOG"

  # qs simulado para no intentar IPC real durante las pruebas.
  cat > "$TMP/bin/qs" <<'EOF'
#!/usr/bin/env bash
printf '%s\n' "$@" >> "$QS_LOG"
EOF
  chmod +x "$TMP/bin/qs"
  export QS_LOG="$TMP/qs.log"
  : > "$QS_LOG"

  printf '0x0\n' > "$TMP/home/.config/dotfiles/settings/blur.sh"
  printf 'simple\n' > "$TMP/home/.config/dotfiles/settings/wallpaper-transition-effect"
  printf 'off\n' > "$TMP/home/.config/dotfiles/settings/wallpaper-effect"
  printf '%s\n' "$TMP/walls" > "$TMP/home/.config/dotfiles/settings/wallpaper-folder"
  printf 'adaptive\n' > "$TMP/home/.config/dotfiles/settings/theme-palette"

  VIDEO_A="$TMP/walls/video a.mp4"
  VIDEO_B="$TMP/walls/video b.mp4"
  IMAGE="$TMP/walls/estatica.png"
  ffmpeg -hide_banner -loglevel error -y \
    -f lavfi -i "color=c=red:s=320x180:r=15:d=2" \
    -c:v mpeg4 -q:v 5 -pix_fmt yuv420p "$VIDEO_A"
  ffmpeg -hide_banner -loglevel error -y \
    -f lavfi -i "color=c=blue:s=320x180:r=15:d=2" \
    -c:v mpeg4 -q:v 5 -pix_fmt yuv420p "$VIDEO_B"
  ffmpeg -hide_banner -loglevel error -y \
    -f lavfi -i "color=c=green:s=320x180" -frames:v 1 "$IMAGE"
  BEFORE_A="$(sha256sum "$VIDEO_A" | awk '{print $1}')"

  CACHE="$TMP/home/.cache/dotfiles/current_wallpaper"
  KIND="$TMP/home/.cache/dotfiles/current_wallpaper.kind"
  BACKUP="$TMP/home/.cache/dotfiles/video_wallpaper.jpg"
  INFO="$TMP/home/.cache/dotfiles/video_wallpaper.source"

  run_wallpaper() {
    PATH="$TMP/bin:$PATH" HOME="$TMP/home" bash "$WALLPAPER" "$@"
  }

  # --- Captura y persistencia ---
  if run_wallpaper --skip-theming "$VIDEO_A" >"$TMP/out1" 2>"$TMP/err1"; then
    ok "dotfiles-wallpaper procesa el vídeo"
  else
    bad "dotfiles-wallpaper falló con el vídeo"
    sed 's/^/  /' "$TMP/err1" >&2 || true
  fi

  if [[ -s "$BACKUP" ]] \
    && [[ "$(file --mime-type -b "$BACKUP")" == "image/jpeg" ]]; then
    ok "se guarda un fotograma JPEG persistente del vídeo"
  else
    bad "no se guardó un fotograma JPEG válido"
  fi

  VIDEO_A_REAL="$(realpath "$VIDEO_A")"
  SIGNATURE_A="$VIDEO_A_REAL|$(stat -c '%s|%Y' "$VIDEO_A_REAL")"
  if [[ "$(cat "$INFO" 2>/dev/null)" == "$SIGNATURE_A" ]]; then
    ok "la firma del respaldo corresponde al vídeo actual"
  else
    bad "la firma del respaldo no corresponde al vídeo"
  fi

  if [[ "$(cat "$CACHE")" == "$VIDEO_A_REAL" ]] \
    && [[ "$(cat "$KIND")" == "video" ]]; then
    ok "la caché conserva la ruta original y el tipo vídeo"
  else
    bad "la caché del fondo no quedó en estado vídeo"
  fi

  if grep -Fxq "$BACKUP" "$AWWW_LOG"; then
    ok "el fotograma se aplica con awww como fondo estático"
  else
    bad "awww no recibió el fotograma de respaldo"
    sed 's/^/  /' "$AWWW_LOG" >&2 || true
  fi

  AFTER_A="$(sha256sum "$VIDEO_A" | awk '{print $1}')"
  if [[ "$BEFORE_A" == "$AFTER_A" && -f "$VIDEO_A" ]]; then
    ok "el vídeo original no se modifica ni se renombra"
  else
    bad "el vídeo original fue modificado"
  fi

  # --- Reutilización mientras el vídeo no cambie ---
  if run_wallpaper --skip-wallpaper --skip-theming "$VIDEO_A" \
      >"$TMP/out2" 2>"$TMP/err2" \
      && grep -q 'recuperado de la caché' "$TMP/err2"; then
    ok "al reiniciar se reutiliza el fotograma del mismo vídeo"
  else
    bad "no se reutilizó el fotograma del mismo vídeo"
    sed 's/^/  /' "$TMP/err2" >&2 || true
  fi

  # --- La aplicación al arranque solo usa el respaldo vigente ---
  if PATH="$TMP/bin:$PATH" HOME="$TMP/home" \
      bash "$BACKUP_HELPER" apply >"$TMP/out3" 2>"$TMP/err3"; then
    ok "dotfiles-video-backup aplica el respaldo del vídeo actual"
  else
    bad "dotfiles-video-backup no aplicó el respaldo vigente"
    sed 's/^/  /' "$TMP/err3" >&2 || true
  fi

  printf 'firma-obsoleta\n' > "$INFO"
  : > "$AWWW_LOG"
  if PATH="$TMP/bin:$PATH" HOME="$TMP/home" \
      bash "$BACKUP_HELPER" apply >"$TMP/out4" 2>"$TMP/err4"; then
    bad "dotfiles-video-backup aceptó un respaldo obsoleto"
  else
    ok "dotfiles-video-backup rechaza un respaldo que no corresponde"
  fi
  if [[ ! -s "$AWWW_LOG" ]]; then
    ok "un respaldo obsoleto no llega a awww"
  else
    bad "se aplicó un respaldo obsoleto con awww"
  fi

  # --- Cambio de vídeo: nueva captura ---
  : > "$AWWW_LOG"
  if run_wallpaper --skip-theming "$VIDEO_B" >"$TMP/out5" 2>"$TMP/err5" \
      && [[ "$(cat "$INFO")" == "$(realpath "$VIDEO_B")|$(stat -c '%s|%Y' "$(realpath "$VIDEO_B")")" ]]; then
    ok "al cambiar de vídeo se actualiza la firma del respaldo"
  else
    bad "no se actualizó el respaldo al cambiar de vídeo"
    sed 's/^/  /' "$TMP/err5" >&2 || true
  fi
  if grep -Fxq "$BACKUP" "$AWWW_LOG"; then
    ok "el nuevo fotograma también se aplica con awww"
  else
    bad "el nuevo fotograma no se aplicó con awww"
  fi

  # --- Captura fallida: el vídeo sigue siendo válido, se avisa y no queda
  # una captura antigua visible ---
  if DOTFILES_FFMPEG="$TMP/ffmpeg-inexistente" \
      PATH="$TMP/bin:$PATH" HOME="$TMP/home" \
      bash "$WALLPAPER" --skip-theming "$VIDEO_A" >"$TMP/out6" 2>"$TMP/err6"; then
    ok "dotfiles-wallpaper conserva el vídeo aunque falle la captura"
  else
    bad "dotfiles-wallpaper abortó el fondo animado cuando ffmpeg no estaba disponible"
    sed 's/^/  /' "$TMP/err6" >&2 || true
  fi
  if grep -q "No se pudo obtener el fotograma" "$TMP/err6" \
      && grep -q "se conserva el tema actual" "$TMP/err6"; then
    ok "dotfiles-wallpaper informa del fallo de captura"
  else
    bad "dotfiles-wallpaper no avisó del fallo de captura"
  fi
  if [[ ! -e "$BACKUP" && ! -e "$INFO" ]]; then
    ok "si la captura falla se elimina el respaldo anterior"
  else
    bad "quedó un respaldo obsoleto tras fallar la captura"
  fi

  # --- Vuelta a imagen: se limpia el respaldo del vídeo ---
  if run_wallpaper --skip-theming "$IMAGE" >"$TMP/out7" 2>"$TMP/err7"; then
    ok "dotfiles-wallpaper aplica una imagen estática"
  else
    bad "dotfiles-wallpaper falló al aplicar la imagen"
    sed 's/^/  /' "$TMP/err7" >&2 || true
  fi
  if [[ ! -e "$BACKUP" && ! -e "$INFO" ]] \
      && [[ "$(cat "$KIND")" == "image" ]]; then
    ok "al volver a una imagen se descarta el respaldo del vídeo"
  else
    bad "el respaldo del vídeo sobrevivió al cambio a imagen"
  fi
fi

printf '\n%d prueba(s) correcta(s), %d fallo(s), %d omitida(s).\n' "$PASS" "$FAIL" "$SKIP"
((FAIL == 0))
