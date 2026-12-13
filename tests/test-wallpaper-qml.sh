#!/usr/bin/env bash
# Pruebas del selector de fondos animados. Genera dos vídeos temporales con
# ffmpeg y ejecuta la prueba QML del reproductor (cambio vídeo -> vídeo y
# vídeo -> imagen -> vídeo).

set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
QML_TESTS="$REPO_DIR/tests/qml"
LIVE_SOURCE="$REPO_DIR/configs/quickshell/dotfiles/CustomTheme/LiveWallpaper.qml"
TMP="$REPO_DIR/.tmp"
IMPORT_ROOT="$TMP/qml-imports"
VIDEO_A="$TMP/qml-wallpaper-video-a.mp4"
VIDEO_B="$TMP/qml-wallpaper-video-b.mp4"
PASS=0
FAIL=0
SKIP=0

mkdir -p "$TMP"
cleanup() {
  rm -f "$VIDEO_A" "$VIDEO_B"
  rm -rf "$IMPORT_ROOT"
  rmdir "$TMP" 2>/dev/null || true
}
trap cleanup EXIT

ok() { PASS=$((PASS + 1)); printf 'ok: %s\n' "$1"; }
bad() { FAIL=$((FAIL + 1)); printf 'FALLO: %s\n' "$1" >&2; }
skip() { SKIP=$((SKIP + 1)); printf 'omitida: %s\n' "$1"; }

# Preferir el runner de Qt 6: Qt 5 no admite las importaciones sin versión.
QMLTEST=""
for candidate in /usr/lib/qt6/bin/qmltestrunner "$(command -v qmltestrunner 2>/dev/null || true)"; do
  [[ -n "$candidate" && -x "$candidate" ]] || continue
  if ldd "$candidate" 2>/dev/null | grep -q 'libQt6QuickTest'; then
    QMLTEST="$candidate"
    break
  fi
done

if [[ -z "$QMLTEST" ]]; then
  skip "qmltestrunner de Qt 6 no está instalado"
elif ! command -v ffmpeg >/dev/null 2>&1; then
  skip "ffmpeg no está instalado; no se pueden generar los vídeos de prueba"
elif [[ ! -d "$QML_TESTS" || ! -f "$LIVE_SOURCE" ]]; then
  bad "no se encontraron las pruebas QML o LiveWallpaper.qml"
else
  # Módulo temporal para importar el singleton real desde las pruebas.
  mkdir -p "$IMPORT_ROOT/LwTest"
  ln -sf "$LIVE_SOURCE" "$IMPORT_ROOT/LwTest/LiveWallpaper.qml"
  printf 'module LwTest\nsingleton LiveWallpaper 1.0 LiveWallpaper.qml\n' \
    > "$IMPORT_ROOT/LwTest/qmldir"

  make_video() {
    local output="$1" color="$2" duration="$3"
    ffmpeg -hide_banner -loglevel error -y \
      -f lavfi -i "color=c=$color:s=160x90:r=15:d=$duration" \
      -c:v mpeg4 -q:v 5 -pix_fmt yuv420p "$output"
  }

  if make_video "$VIDEO_A" red 1 && make_video "$VIDEO_B" blue 2; then
    ok "se generaron los vídeos de prueba"
  else
    bad "no se pudieron generar los vídeos de prueba"
  fi

  if [[ -f "$VIDEO_A" && -f "$VIDEO_B" ]]; then
    for test_file in "$QML_TESTS"/tst_*.qml; do
      test_name="$(basename "$test_file")"
      if QT_QPA_PLATFORM=offscreen "$QMLTEST" -import "$IMPORT_ROOT" \
          -input "$test_file" -o -,txt >/dev/null 2>&1; then
        ok "$test_name"
      else
        bad "$test_name"
        QT_QPA_PLATFORM=offscreen "$QMLTEST" -import "$IMPORT_ROOT" \
          -input "$test_file" -o -,txt -v1 2>&1 \
          | sed 's/^/  /' >&2 || true
      fi
    done
  fi
fi

printf '\n%d prueba(s) correcta(s), %d fallo(s), %d omitida(s).\n' "$PASS" "$FAIL" "$SKIP"
((FAIL == 0))
