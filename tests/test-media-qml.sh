#!/usr/bin/env bash
# Pruebas de los metadatos MPRIS (títulos japoneses y otros Unicode).

set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TEST_FILE="$REPO_DIR/tests/qml/tst_mediametadata.qml"

QMLTEST=""
for candidate in /usr/lib/qt6/bin/qmltestrunner \
        "$(command -v qmltestrunner 2>/dev/null || true)"; do
    [[ -n "$candidate" && -x "$candidate" ]] || continue
    if ldd "$candidate" 2>/dev/null | grep -q 'libQt6QuickTest'; then
        QMLTEST="$candidate"
        break
    fi
done

if [[ -z "$QMLTEST" ]]; then
    printf 'omitida: qmltestrunner de Qt 6 no está instalado\n'
    exit 0
fi

QT_QPA_PLATFORM=offscreen "$QMLTEST" -input "$TEST_FILE" -o -,txt
