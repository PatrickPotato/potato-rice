# Recomendaciones opcionales

Son sugerencias, no requisitos. No se atribuyen beneficios que no se puedan
comprobar en la configuración incluida.

## Generales

- Mantén el sistema, el navegador y el gestor de contraseñas actualizados.
- Revisa periódicamente los permisos de sitio, notificaciones y extensiones de tu navegador.
- LibreWolf es la opción recomendada aquí por su enfoque en privacidad; recuerda que ningún navegador garantiza privacidad absoluta.
- Usa contraseñas únicas y autenticación en dos pasos donde esté disponible.
- Una VPN puede ser útil en ciertos contextos, por ejemplo en redes no confiables. Es una herramienta opcional: no garantiza anonimato, no oculta todas las actividades y no sustituye otras medidas de privacidad. No se recomienda aquí ningún proveedor concreto.
- Antes de publicar cambios, revisa el diff buscando datos accidentales; el repositorio no incluye secretos, pero conviene repetir la comprobación.

## Específicas de esta configuración

Estas notas describen lo que hacen los archivos incluidos, no promesas generales:

- `configs/quickshell/dotfiles/overview/config.json` usa `appearance.colorSource = "matugen"` y define fuentes, radios, animaciones y una rejilla de 2×5 para la vista general. Si cambias de fondo, consulta la documentación de `matugen` para regenerar la paleta.
- `configs/quickshell/dotfiles/StatusbarApp/config.json` controla altura, módulos, reloj, fecha y formato de calendario de la barra; se puede editar sin tocar el QML.
- `configs/sddm/dotfiles/configs/dotfiles.conf` contiene el formato de fecha en español y `locale = "es_MX"`, además de la selección del tema `dotfiles` en `sddm.conf`.
- El tema GTK incluido usa archivos `gtk.css` y `gtk-dark.css` modificados sobre Adwaita-AMOLED; `libadwaita-tweaks.css` debe acompañarlos para que el `@import` local resuelva.
- El fragmento `configs/shell/bashrc_custom` desactiva el historial interactivo en shells bash. Si no lo deseas, omite el componente `shell-history`.

## Cambio de tema o navegador

Si este proyecto se separa todavía más de ML4W OS con el tiempo, conserva los archivos de
`LICENSES/` y `CREDITS.md`: la independencia futura del proyecto no elimina las
obligaciones de atribución de los componentes de los que se partió.
