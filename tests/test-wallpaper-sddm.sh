#!/usr/bin/env bash
# Pruebas del capturador de fondo para SDDM. Genera un vídeo temporal, ejecuta
# el helper sobre una copia del tema en .tmp y comprueba que:
#   - el vídeo original no se modifica ni se renombra;
#   - la captura es un JPEG válido en backgrounds/default.jpg;
#   - si ffmpeg no está disponible, no se sobrescribe nada.

set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
HELPER="$REPO_DIR/configs/dotfiles/scripts/dotfiles-sddm-background"
TMP="$REPO_DIR/.tmp/test-wallpaper-sddm.$$"
PASS=0
FAIL=0
SKIP=0

mkdir -p "$TMP/bin" "$TMP/home/.cache/dotfiles"
cleanup() { rm -rf "$TMP"; rmdir "$REPO_DIR/.tmp" 2>/dev/null || true; }
trap cleanup EXIT

ok() { PASS=$((PASS + 1)); printf 'ok: %s\n' "$1"; }
bad() { FAIL=$((FAIL + 1)); printf 'FALLO: %s\n' "$1" >&2; }
skip() { SKIP=$((SKIP + 1)); printf 'omitida: %s\n' "$1"; }

if ! command -v ffmpeg >/dev/null 2>&1; then
  skip "ffmpeg no está instalado; no se puede probar la captura de vídeo"
else
  if [[ ! -f "$HELPER" ]]; then
    bad "no se encontró dotfiles-sddm-background"
  else
    # sudo simulado: ejecuta el comando como el usuario actual.
    cat > "$TMP/bin/sudo" <<'EOF'
#!/usr/bin/env bash
exec "$@"
EOF
    chmod +x "$TMP/bin/sudo"

    VIDEO="$TMP/fondo animado.mp3"
    ffmpeg -hide_banner -loglevel error -y \
      -f lavfi -i "color=c=red:s=320x180:r=15:d=2" \
      -c:v mpeg4 -q:v 5 -pix_fmt yuv420p -f mp4 "$VIDEO"
    before="$(sha256sum "$VIDEO" | awk '{print $1}')"

    CACHE="$TMP/home/.cache/dotfiles/current_wallpaper"
    printf '%s\n' "$VIDEO" > "$CACHE"
    THEME="$TMP/theme"
    mkdir -p "$THEME/backgrounds" "$THEME/configs"
    printf 'OLD CAPTURE\n' > "$THEME/backgrounds/default.jpg"
    cat > "$THEME/configs/dotfiles.conf" <<'EOF'
[LockScreen]
background = "otro-fondo.jpg"

[LoginScreen]
background = "otro-fondo.jpg"
EOF

    if PATH="$TMP/bin:$PATH" HOME="$TMP/home" \
        DOTFILES_SDDM_THEME_DIR="$THEME" \
        DOTFILES_SDDM_WALLPAPER_CACHE="$CACHE" \
        bash "$HELPER" >"$TMP/out" 2>"$TMP/err"; then
      ok "el helper captura un fotograma del vídeo"
    else
      bad "el helper falló al capturar el vídeo"
      sed 's/^/  /' "$TMP/err" >&2 || true
    fi

    if [[ -s "$THEME/backgrounds/default.jpg" ]] \
      && [[ "$(file --mime-type -b "$THEME/backgrounds/default.jpg")" == "image/jpeg" ]]; then
      ok "la captura es un JPEG válido en backgrounds/default.jpg"
    else
      bad "la captura no es un JPEG válido"
    fi

    after="$(sha256sum "$VIDEO" | awk '{print $1}')"
    if [[ "$before" == "$after" && -f "$VIDEO" ]]; then
      ok "el vídeo original conserva su contenido, ruta y extensión"
    else
      bad "el vídeo original fue modificado"
    fi

    if [[ "$(grep -c '^background = "default.jpg"$' "$THEME/configs/dotfiles.conf")" == "2" ]] \
      && ! grep -q 'otro-fondo.jpg' "$THEME/configs/dotfiles.conf"; then
      ok "la captura se activa como fondo de LoginScreen y LockScreen"
    else
      bad "la configuración del tema no apunta a la captura"
    fi

    # Fallo controlado: sin ffmpeg no debe tocarse la captura ni la
    # configuración anteriores.
    printf 'OLD CAPTURE\n' > "$THEME/backgrounds/default.jpg"
    cat > "$THEME/configs/dotfiles.conf" <<'EOF'
[LockScreen]
background = "fallo.jpg"

[LoginScreen]
background = "fallo.jpg"
EOF
    config_before="$(sha256sum "$THEME/configs/dotfiles.conf" | awk '{print $1}')"
    set +e
    PATH="$TMP/bin:$PATH" HOME="$TMP/home" \
      DOTFILES_SDDM_THEME_DIR="$THEME" \
      DOTFILES_SDDM_WALLPAPER_CACHE="$CACHE" \
      DOTFILES_FFMPEG="$TMP/ffmpeg-inexistente" \
      bash "$HELPER" >"$TMP/out2" 2>"$TMP/err2"
    rc=$?
    set -e

    if ((rc != 0)) && grep -qi 'ffmpeg' "$TMP/err2"; then
      ok "sin ffmpeg muestra un error claro y falla"
    else
      bad "el fallo sin ffmpeg no mostró un error útil (rc=$rc)"
    fi

    config_after="$(sha256sum "$THEME/configs/dotfiles.conf" | awk '{print $1}')"
    if [[ "$(cat "$THEME/backgrounds/default.jpg")" == "OLD CAPTURE" ]] \
      && [[ "$config_before" == "$config_after" ]]; then
      ok "si la captura falla, se conserva el fondo y la configuración anteriores"
    else
      bad "un fallo de captura sobrescribió el fondo o la configuración de SDDM"
    fi
  fi
fi

printf '\n%d prueba(s) correcta(s), %d fallo(s), %d omitida(s).\n' "$PASS" "$FAIL" "$SKIP"
((FAIL == 0))
