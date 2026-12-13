# Privacidad

## Criterio aplicado

Se partió de una selección revisada de directorios de configuración activos.
Antes de incluir un archivo se revisó su contenido buscando rutas personales,
nombre de usuario local, correos, direcciones IP, URLs con identificadores,
claves, tokens, contraseñas, cookies, sesiones, datos de cuentas,
identificadores de dispositivo y metadatos de perfil.

Se excluyeron los archivos que no eran necesarios para reconstruir el
escritorio, aunque estuvieran en esos directorios.

## Archivos excluidos deliberadamente

- Perfil completo de LibreWolf salvo los tres archivos revisados: bases de datos de inicios de sesión, claves, cookies, historial, formularios, descargas, copias de sesión, marcadores, extensiones, datos de extensiones, sincronización, `prefs.js`, `installs.ini`, `profiles.ini` y metadatos de perfil.
- `wallpaper.jpg`: imagen local del tema; no se incluye en el repositorio.
- Marcadores GTK, `btop.conf`, quicklinks, `mimeapps.list`, `user-dirs.dirs` y ajustes que contenían rutas personales.
- Variantes personalizadas de monitor, escritorios y fondos de Hyprland que contenían datos del equipo o rutas locales; sí se incluyen las variantes genéricas y la configuración por defecto.
- Logs de sesión, cachés, directorios de aplicaciones de terceros y metadatos `.git` de los repositorios de origen.
- Imágenes y avatares de SDDM, capturas y artefactos que podían mostrar el escritorio real.
- `userChrome.css` y `userContent.css` son originales y se incluyen bajo la licencia del tema (`LICENSES/UNLICENSE.txt`).

## Comprobaciones realizadas

- Inspección de enlaces simbólicos para identificar la configuración activa real.
- Auditoría por patrones sensibles sin mostrar valores, sobre todos los árboles candidatos.
- Revisión explícita de `user.js`, `config.json` de QuickShell y fragmentos de shell.
- Verificación de licencias y archivos originales en fuentes públicas antes de decidir créditos.
- Revisión de que los QML y SVG incluidos no contenían rutas ni identificadores personales.

## Sincronización desde el sistema

`sync.sh` actualiza el repositorio a partir de las rutas indicadas manualmente
en `sync-manifest.tsv`. No inspecciona los archivos ni busca secretos de forma
automática. Las exclusiones de nombres y carpetas se declaran en
`sync-excludes.txt`; los valores privados dentro de un archivo (tokens,
contraseñas, correos, rutas locales) deben excluirse omitiendo la ruta,
listando archivos concretos o manteniendo una plantilla revisada. El flujo
recomendado es `./sync.sh --dry-run`, revisar el plan y confirmar cada
sobrescritura; después, revisar `git diff` antes del commit.

## Riesgos restantes

- El clon local de ML4W no conserva historial Git útil; no fue posible generar un diff exacto contra la versión original para separar cada cambio propio. La procedencia se marca de forma conservadora en `CREDITS.md` y `docs/DIFERENCIAS.md`.
- Algunos componentes dependen de ML4W OS 2.16, QuickShell, Hyprland y SDDM; su funcionamiento en otras versiones no está garantizado.
- La imagen de fondo local no se incluye; el tema usa transparencia y deja ver el fondo del escritorio.
- `install.sh` escribe en rutas reales solo tras confirmación. Crea copias automáticas de los archivos que reemplaza en `.install-state/backups/` o en el directorio indicado; una ruta externa al repositorio exige autorización explícita.
- `install.sh` no descarga configuraciones ni envía datos. Solo usa la red si el usuario autoriza instalar dependencias con `pacman`.
- `bootstrap.sh` sí usa la red para descargar el tarball del repositorio desde GitHub y para instalar paquetes oficiales con `pacman`. No descarga configuraciones de otros sitios, no instala helpers de AUR y no envía datos.
- Ningún navegador ofrece privacidad absoluta. Una VPN, si se usa, es una herramienta opcional útil en ciertos contextos: no garantiza anonimato ni sustituye otras medidas.
