#!/usr/bin/env bash
# Pruebas locales del instalador. No tocan rutas reales del sistema:
# usan un directorio temporal dentro de .tmp y un os-release simulado.

set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
INSTALL="$REPO_DIR/install.sh"
TMP="$REPO_DIR/.tmp/test-install.$$"
PASS=0
FAIL=0

mkdir -p "$TMP"
cleanup() { rm -rf "$TMP"; rmdir "$REPO_DIR/.tmp" 2>/dev/null || true; }
trap cleanup EXIT

ok() { PASS=$((PASS + 1)); printf 'ok: %s\n' "$1"; }
bad() { FAIL=$((FAIL + 1)); printf 'FALLO: %s\n' "$1" >&2; }

cat > "$TMP/os-arch" <<'EOF'
ID=arch
ID_LIKE=arch
EOF

cat > "$TMP/os-other" <<'EOF'
ID=debian
ID_LIKE=debian
EOF

bash -n "$INSTALL" && ok "sintaxis de install.sh"

if "$INSTALL" --list | grep -q 'shell-history'; then
  ok "--list muestra componentes"
else
  bad "--list no muestra shell-history"
fi

if "$INSTALL" --list | grep -q 'fastfetch-config'; then
  ok "--list muestra el componente de Fastfetch"
else
  bad "--list no muestra fastfetch-config"
fi

if out="$(SYSTEM_CONFIGS_OS_RELEASE="$TMP/os-arch" "$INSTALL" --dry-run --target "$TMP/dry" --component shell-history)" \
  && [[ "$out" == *"VISTA PREVIA"* ]] \
  && [[ "$out" == *"No se escribió"* ]] \
  && [[ ! -e "$TMP/dry" ]]; then
  ok "--dry-run no escribe ni crea el destino"
else
  bad "--dry-run escribió o no mostró la vista previa"
fi

if out="$(SYSTEM_CONFIGS_OS_RELEASE="$TMP/os-arch" "$INSTALL" --dry-run --component shell-history)" \
  && [[ "$out" == *"Destino base: $HOME"* ]]; then
  ok "sin --target usa \$HOME como destino"
else
  bad "el destino por defecto no es \$HOME"
fi

set +e
out="$(SYSTEM_CONFIGS_OS_RELEASE="$TMP/os-other" "$INSTALL" --dry-run --target "$TMP/other" --component shell-history 2>&1)"
rc=$?
set -e
if ((rc != 0)) && [[ "$out" == *"Arch Linux"* ]]; then
  ok "rechaza sistemas no Arch sin autorización"
else
  bad "no rechazó un os-release no Arch (rc=$rc)"
fi

if out="$(printf 'n\n' | SYSTEM_CONFIGS_OS_RELEASE="$TMP/os-arch" "$INSTALL" --target "$TMP/ask" --component shell-history 2>&1)" \
  && [[ "$out" == *"Cancelado"* ]] \
  && [[ ! -e "$TMP/ask/.bashrc_custom" ]]; then
  ok "el modo interactivo pide confirmación antes de escribir"
else
  bad "el modo interactivo escribió sin confirmación"
fi

mkdir -p "$TMP/target" "$TMP/state"
printf 'antiguo bash\n' > "$TMP/target/.bashrc_custom"
printf 'antiguo zsh\n' > "$TMP/target/.zshrc_custom"

if SYSTEM_CONFIGS_OS_RELEASE="$TMP/os-arch" "$INSTALL" --apply --yes --force \
  --target "$TMP/target" --state-dir "$TMP/state" --component shell-history >/dev/null \
  && grep -q 'set +o history' "$TMP/target/.bashrc_custom" \
  && grep -q 'Personalizaciones locales' "$TMP/target/.zshrc_custom" \
  && [[ -f "$TMP/state/manifest.tsv" ]]; then
  ok "aplica archivos y registra el manifiesto"
else
  bad "no aplicó los archivos o no creó el manifiesto"
fi

backup_bash="$(find "$TMP/state/backups" -type f -name '.bashrc_custom' -print -quit 2>/dev/null || true)"
if [[ -n "$backup_bash" ]] && grep -q 'antiguo bash' "$backup_bash"; then
  ok "crea copia automática del archivo reemplazado"
else
  bad "no se encontró la copia automática de .bashrc_custom"
fi

mkdir -p "$TMP/keep"
printf 'original\n' > "$TMP/keep/.bashrc_custom"
SYSTEM_CONFIGS_OS_RELEASE="$TMP/os-arch" "$INSTALL" --apply --yes \
  --target "$TMP/keep" --state-dir "$TMP/keepstate" --component shell-history >/dev/null
if grep -q '^original$' "$TMP/keep/.bashrc_custom"; then
  ok "sin --force no sobrescribe un archivo existente"
else
  bad "sobrescribió un archivo existente sin --force"
fi

if SYSTEM_CONFIGS_OS_RELEASE="$TMP/os-arch" "$INSTALL" --uninstall --yes \
  --target "$TMP/target" --state-dir "$TMP/state" >/dev/null \
  && [[ ! -e "$TMP/target/.bashrc_custom" ]] \
  && [[ ! -e "$TMP/target/.zshrc_custom" ]]; then
  ok "desinstala solo lo registrado"
else
  bad "la desinstalación no eliminó los archivos registrados"
fi

mkdir -p "$TMP/badstate" "$TMP/outside"
printf 'no borrar\n' > "$TMP/outside/keep"
printf 'shell-history\t%s\t%s\n' "$TMP/outside/keep" "origen" > "$TMP/badstate/manifest.tsv"
SYSTEM_CONFIGS_OS_RELEASE="$TMP/os-arch" "$INSTALL" --uninstall --yes \
  --target "$TMP/target" --state-dir "$TMP/badstate" >/dev/null 2>&1 || true
if [[ -f "$TMP/outside/keep" ]]; then
  ok "la desinstalación bloquea rutas fuera de las raíces permitidas"
else
  bad "la desinstalación borró una ruta fuera del destino"
fi

mkdir -p "$TMP/sel/prof" "$TMP/selstate"
SYSTEM_CONFIGS_OS_RELEASE="$TMP/os-arch" "$INSTALL" --apply --yes --force \
  --target "$TMP/sel" --librewolf-profile "$TMP/sel/prof" --state-dir "$TMP/selstate" \
  --component shell-history --component librewolf-profile >/dev/null
if [[ -f "$TMP/sel/prof/user.js" && -f "$TMP/sel/.bashrc_custom" ]]; then
  ok "aplica varios componentes a la vez"
else
  bad "no aplicó ambos componentes"
fi
SYSTEM_CONFIGS_OS_RELEASE="$TMP/os-arch" "$INSTALL" --uninstall --yes \
  --target "$TMP/sel" --state-dir "$TMP/selstate" --component librewolf-profile >/dev/null
if [[ ! -e "$TMP/sel/prof/user.js" && -f "$TMP/sel/.bashrc_custom" ]]; then
  ok "la desinstalación selectiva conserva otros componentes"
else
  bad "la desinstalación selectiva borró de más o de menos"
fi

mkdir -p "$TMP/dotfilesstate"
SYSTEM_CONFIGS_OS_RELEASE="$TMP/os-arch" "$INSTALL" --apply --yes --force \
  --target "$TMP/dotfiles" --state-dir "$TMP/dotfilesstate" --component dotfiles-base >/dev/null
if [[ -x "$TMP/dotfiles/.config/dotfiles/scripts/dotfiles-wallpaper" ]] \
  && [[ -x "$TMP/dotfiles/.config/dotfiles/scripts/dotfiles-check-system-updates" ]] \
  && [[ -x "$TMP/dotfiles/.config/dotfiles/listeners.sh" ]] \
  && [[ -x "$TMP/dotfiles/.config/dotfiles/bin/dotfiles-screenshot" ]] \
  && [[ -f "$TMP/dotfiles/.config/dotfiles/version.json" ]]; then
  ok "instala la base de dotfiles con permisos de ejecución"
else
  bad "no instaló la base de dotfiles o perdió el permiso de ejecución"
fi

mkdir -p "$TMP/fastfetchstate"
SYSTEM_CONFIGS_OS_RELEASE="$TMP/os-arch" "$INSTALL" --apply --yes --force --ignore-missing-deps \
  --target "$TMP/fastfetch" --state-dir "$TMP/fastfetchstate" --component fastfetch-config >/dev/null
if cmp -s "$REPO_DIR/configs/fastfetch/config.jsonc" "$TMP/fastfetch/.config/fastfetch/config.jsonc" \
  && cmp -s "$REPO_DIR/configs/fastfetch/Fast.png" "$TMP/fastfetch/.config/fastfetch/Fast.png"; then
  ok "instala la configuración y el logo de Fastfetch sin modificarlos"
else
  bad "no instaló la configuración de Fastfetch o cambió su contenido"
fi

mkdir -p "$TMP/ffkeep/.config/fastfetch" "$TMP/ffkeepstate"
printf 'configuración personal\n' > "$TMP/ffkeep/.config/fastfetch/config.jsonc"
SYSTEM_CONFIGS_OS_RELEASE="$TMP/os-arch" "$INSTALL" --apply --yes --ignore-missing-deps \
  --target "$TMP/ffkeep" --state-dir "$TMP/ffkeepstate" --component fastfetch-config >/dev/null
if grep -q '^configuración personal$' "$TMP/ffkeep/.config/fastfetch/config.jsonc"; then
  ok "sin --force respeta la configuración de Fastfetch existente"
else
  bad "sobrescribió la configuración de Fastfetch existente sin --force"
fi

mkdir -p "$TMP/rofistate"
SYSTEM_CONFIGS_OS_RELEASE="$TMP/os-arch" "$INSTALL" --apply --yes --force \
  --target "$TMP/rofi" --state-dir "$TMP/rofistate" --component rofi-config >/dev/null
if [[ -f "$TMP/rofi/.config/rofi/config.rasi" ]] \
  && [[ -f "$TMP/rofi/.config/rofi/config-screenshot.rasi" ]]; then
  ok "instala los menús Rofi de Hyprland"
else
  bad "no instaló los menús Rofi"
fi

mkdir -p "$TMP/clipstate"
SYSTEM_CONFIGS_OS_RELEASE="$TMP/os-arch" "$INSTALL" --apply --yes --force \
  --target "$TMP/clip" --state-dir "$TMP/clipstate" --component clipboard >/dev/null
if [[ -x "$TMP/clip/.config/dotfiles/scripts/dotfiles-cliphist" ]] \
  && [[ -f "$TMP/clip/.config/rofi/config-cliphist.rasi" ]]; then
  ok "instala el gestor de portapapeles con permisos de ejecución"
else
  bad "no instaló el gestor de portapapeles o perdió el permiso de ejecución"
fi

mkdir -p "$TMP/prompt" "$TMP/promptstate"
printf 'a\n' > "$TMP/prompt/a"; printf 'b\n' > "$TMP/prompt/b"
printf 'shell-history\t%s\torigen\nshell-history\t%s\torigen\n' \
  "$TMP/prompt/a" "$TMP/prompt/b" > "$TMP/promptstate/manifest.tsv"
out="$(printf 's\ns\n' | SYSTEM_CONFIGS_OS_RELEASE="$TMP/os-arch" "$INSTALL" --uninstall \
  --target "$TMP/prompt" --state-dir "$TMP/promptstate" 2>&1)" || true
if [[ ! -e "$TMP/prompt/a" && ! -e "$TMP/prompt/b" ]] \
  && [[ "$(grep -c 'Desinstalar:' <<<"$out")" == "2" ]]; then
  ok "la confirmación de desinstalación no consume el manifiesto"
else
  bad "la desinstalación interactiva se saltó entradas del manifiesto"
fi

printf '\nResultado: %s pruebas correctas, %s fallos.\n' "$PASS" "$FAIL"
((FAIL == 0))
