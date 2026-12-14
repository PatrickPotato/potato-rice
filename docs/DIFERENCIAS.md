# Diferencias con ML4W OS / dotfiles

Este proyecto se inspiró originalmente en **ML4W OS / dotfiles v2.16**
(<https://github.com/mylinuxforwork/dotfiles>). La estructura de Hyprland, la
barra, parte de los temas y varios scripts parten de ahí. Este documento
explica qué se conserva, qué cambia y por qué. No es una crítica a ML4W: es la
descripción de un proyecto personal independiente.

## Resumen

| Área | ML4W OS / dotfiles | Este repositorio |
|---|---|---|
| Nombre y rutas propias | `ml4w`, `~/.config/ml4w/` | `dotfiles`, `~/.config/dotfiles/` |
| Idioma de la interfaz | Inglés | Español |
| Portapapeles | Servicio que vaciaba el historial al iniciar sesión | Historial persistente; solo se vacía a petición |
| Fondos | Generación al cambiar de fondo | Caché de variantes y reutilización |
| Actualizaciones | Comprobación secuencial | Repositorios y AUR en paralelo |
| Instalación | Instalador del proyecto original | `install.sh` selectivo y `bootstrap.sh` por `curl` |
| Tema SDDM | Tema `ml4w` | Tema `dotfiles` incluido y completo |
| Estado de instalación | Gestión del instalador original | Manifiesto propio y copias de seguridad |

## Nombres y rutas

El árbol propio usa `dotfiles` en lugar de `ml4w` para evitar ambigüedad con el
proyecto original:

- `configs/dotfiles/` en lugar de `configs/ml4w/`.
- `configs/quickshell/dotfiles/` en lugar de `configs/quickshell/ml4w/`.
- `configs/sddm/dotfiles/` en lugar de `configs/sddm/ml4w/`.
- `~/.config/dotfiles/`, `~/.config/dotfiles-statusbar/`,
  `~/.local/share/dotfiles-settings/` y `~/.cache/dotfiles/`.
- Scripts `dotfiles-*` en lugar de `ml4w-*`.

Se conservan los identificadores de software externo que no pertenecen a este
repositorio, por ejemplo `ml4w-dock`, `~/.config/ml4w-dock/`,
`com.ml4w.hyprlandsettings` y los repositorios `mylinuxforwork/*`. Cambiarlos
rompería esas dependencias.

## Portapapeles: el cambio más importante

La versión de ML4W incluía un servicio que **borraba el historial de
cliphist al iniciar sesión**. Eso hacía que el gestor pareciera no funcionar o
que el historial desapareciera sin explicación.

Este repositorio usa `dotfiles-cliphist` con estas reglas:

- El historial se conserva entre sesiones.
- Solo se vacía cuando el usuario elige explícitamente la opción de vaciado.
- No se instala ni habilita un servicio systemd que borre el historial.
- El menú Rofi está traducido y separa las acciones destructivas.

## Fondos de pantalla

`dotfiles-wallpaper` mantiene una caché de variantes:

- Genera una versión con blur a resolución de trabajo y una versión cuadrada.
- Reutiliza las variantes si el fondo no cambió.
- Evita repetir `magick` en cada cambio o recarga.
- Permite elegir monitor de salida, posición, efecto y carpeta de fondos.
- Detecta imágenes y vídeos por el contenido (MIME), conserva la ruta original
  y restaura el vídeo configurado al volver a iniciar la sesión.
- Guarda un fotograma del vídeo como fondo estático de arranque. Quickshell
  pinta el vídeo sobre ese mismo fotograma, así no aparece el fondo anterior
  mientras se crea la superficie. Al cambiar de vídeo o volver a una imagen, la
  captura se invalida o se elimina.
- Se integra con Quickshell y con el tema generado por `matugen`.
- Para SDDM genera una captura estática del vídeo y la activa en el tema sin
  modificar la configuración si la captura falla.

## Actualizaciones del sistema

`dotfiles-check-system-updates` consulta repositorios oficiales y AUR en
paralelo. La barra no se queda esperando a que termine una consulta antes de
empezar la siguiente. Si falta `checkupdates`, `paru` o `yay`, el script lo
indica y sigue con lo que esté disponible.

## Idioma

La interfaz de Quickshell, los menús Rofi, los mensajes de los scripts y el tema
SDDM están en español. La traducción se hizo con un diccionario controlado de
cadenas visibles, no con un reemplazo global, para no romper identificadores,
rutas, nombres de propiedades ni código.

Los nombres propios de herramientas (`HyprMod`, `Hyprland`, `Quickshell`,
`Rofi`, `SDDM`, `LibreWolf`, `ML4W Dock`) se mantienen tal cual.

## Instalador

`install.sh` es propio y añade:

- Plan previo con origen, destino y descripción de cada archivo.
- Comprobación de Arch y de dependencias.
- Copias de seguridad antes de reemplazar.
- Manifiesto para desinstalar solo lo instalado.
- Confirmación por archivo, salvo con `--yes`.
- Componentes separados para instalar solo lo necesario.
- Rutas SDDM propias y completas.

`bootstrap.sh` añade la instalación de un solo comando:

- Descarga un tarball de GitHub; no exige `git`.
- Instala paquetes oficiales con `pacman`.
- No instala helpers de AUR ni activa SDDM sin avisar.
- Usa un directorio de estado persistente para copias y manifiesto.

## Tema SDDM

El tema incluido en `configs/sddm/dotfiles/` es completo: `Main.qml`,
componentes, iconos, fondos y configuración. No depende de que
`/usr/share/sddm/themes/ml4w` exista. Está basado en SilentSDDM a través de
ML4W SDDM, y conserva la atribución y la licencia GPL-3.0-or-later.

La configuración usa fechas y textos en español (`locale = "es_MX"`).

El QML del tema puede reproducir vídeo con QtMultimedia, pero la opción
«Copiar fondo o captura a SDDM» usa una captura JPEG estática. Así el greeter no
depende de los códecs del sistema ni del rendimiento de la reproducción durante
el arranque. Si la captura falla, no se modifica el fondo ni la configuración
anteriores.

## Lo que se conserva de ML4W

- La estructura general de configuración de Hyprland y sus variantes.
- La barra y las aplicaciones de Quickshell, con ajustes propios.
- La integración con `matugen`, `awww`, `hypridle`, `hyprlock` y `hyprpaper`.
- El tema GTK derivado de Adwaita-AMOLED.
- El módulo de vista general de Quickshell (MIT).
- Las dependencias externas `ml4w-dock`, `com.ml4w.hyprlandsettings` y
  `ml4w-nvim`, que se invocan o instalan aparte.

## Lo que no se copia

- Datos de cuentas, sesiones, historiales, cookies, credenciales o rutas
  personales.
- Fondos, avatares y capturas del escritorio real.
- Configuración de monitor, escritorios y quicklinks con datos del equipo.
- Metadatos `.git` de los proyectos de origen.
- Backups locales y cachés generadas.

## Licencias y atribución

Los componentes derivados de ML4W siguen bajo GPL-3.0. Los componentes de
terceros conservan sus licencias. Los textos están en `LICENSES/` y la
procedencia detallada en `CREDITS.md`. La independencia del proyecto no elimina
esas obligaciones.
