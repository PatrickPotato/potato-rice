# Privacidad

## Criterio aplicado

Se usó una lista permitida de archivos. No se copiaron carpetas completas de
configuración. Antes de incluir un archivo se revisó su contenido buscando
rutas personales, nombre de usuario local, correos, direcciones IP, URLs con
identificadores, claves, tokens, contraseñas, cookies, sesiones, datos de
cuentas, identificadores de dispositivo y metadatos de perfil.

## Archivos excluidos deliberadamente

- Perfil completo de LibreWolf salvo los tres archivos revisados: bases de datos de inicios de sesión, claves, cookies, historial, formularios, descargas, copias de sesión, marcadores, extensiones, datos de extensiones, sincronización, `prefs.js`, `installs.ini`, `profiles.ini` y metadatos de perfil.
- `wallpaper.jpg`: imagen local del tema; además, el proyecto de origen declara que la imagen no es de su autoría.
- Marcadores GTK, `btop.conf`, quicklinks, `mimeapps.list`, `user-dirs.dirs` y ajustes que contenían rutas personales.
- Configuración de monitor, escritorios y fondos de Hyprland por contener datos del equipo y rutas locales.
- Logs de sesión, cachés, directorios de aplicaciones de terceros y metadatos `.git` de los repositorios de origen.
- Imágenes y avatares de SDDM, capturas y artefactos que podían mostrar el escritorio real.
- `userChrome.css` se incluye solo después de verificar la declaración MIT del tema Frieren Fox y conservar el crédito a su base original.

## Comprobaciones realizadas

- Inspección de enlaces simbólicos para identificar la configuración activa real.
- Auditoría por patrones sensibles sin mostrar valores, sobre todos los árboles candidatos.
- Revisión explícita de `user.js`, `config.json` de QuickShell y fragmentos de shell.
- Verificación de licencias y archivos originales en fuentes públicas antes de decidir créditos.
- Revisión de que los QML y SVG incluidos no contenían rutas ni identificadores personales.

## Riesgos restantes

- El clon local de ML4W no conserva historial Git útil; no fue posible generar un diff exacto contra la versión original para separar cada cambio propio. La procedencia se marca de forma conservadora.
- Algunos componentes dependen de ML4W OS 2.16, QuickShell, Hyprland y SDDM; su funcionamiento en otras versiones no está garantizado.
- La imagen de fondo se sustituyó por una instrucción genérica en `userContent.css`; quien instale debe decidir si añade una imagen propia.
- El instalador escribe en rutas reales solo tras confirmación. Crea copias automáticas de los archivos que reemplaza en `.install-state/backups/`, salvo que se indique otra ruta; una ruta externa al repositorio exige autorización explícita.
- El instalador solo usa la red si el usuario autoriza instalar dependencias con `pacman`; no descarga configuraciones ni envía datos.
- Ningún navegador ofrece privacidad absoluta. Una VPN, si se usa, es una herramienta opcional útil en ciertos contextos: no garantiza anonimato ni sustituye otras medidas.
