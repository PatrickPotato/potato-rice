# Decisiones y diferencias de la configuración

Este documento resume decisiones propias de **auralis-dotfiles** para que sea
fácil entender qué incluye y cómo está organizado.

## Resumen

| Área | Decisión en este repositorio |
|---|---|
| Nombre y rutas propias | `dotfiles`, `~/.config/dotfiles/` |
| Idioma de la interfaz | Español |
| Portapapeles | Historial persistente; solo se vacía a petición |
| Fondos | Caché de variantes y reutilización |
| Actualizaciones | Repositorios y AUR en paralelo |
| Instalación | `install.sh` selectivo y `bootstrap.sh` por `curl` |
| Tema SDDM | Tema `dotfiles` incluido y completo |
| Estado de instalación | Manifiesto propio y copias de seguridad |

## Nombres y rutas

El árbol propio usa nombres `dotfiles` para evitar ambigüedad:

- `configs/dotfiles/`
- `configs/quickshell/dotfiles/`
- `configs/sddm/dotfiles/`
- `~/.config/dotfiles/`, `~/.config/dotfiles-statusbar/`,
  `~/.local/share/dotfiles-settings/` y `~/.cache/dotfiles/`.
- Scripts `dotfiles-*`.

Las rutas o identificadores de dependencias externas opcionales se conservan
cuando son requeridos por esos programas.

## Portapapeles

`dotfiles-cliphist` se configura con estas reglas:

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
`Rofi`, `SDDM`, `LibreWolf`) se mantienen tal cual.

## Instalador

`install.sh` incluye:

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
componentes, iconos, fondos y configuración. Está basado en SilentSDDM y
conserva la atribución y la licencia GPL-3.0-or-later.

La configuración usa fechas y textos en español (`locale = "es_MX"`).

El QML del tema puede reproducir vídeo con QtMultimedia, pero la opción
«Copiar fondo o captura a SDDM» usa una captura JPEG estática. Así el greeter no
depende de los códecs del sistema ni del rendimiento de la reproducción durante
el arranque. Si la captura falla, no se modifica el fondo ni la configuración
anteriores.

## Componentes incluidos

- Configuración de Hyprland y sus variantes.
- Barra y aplicaciones de Quickshell, con ajustes propios.
- Integración con `matugen`, `awww`, `hypridle`, `hyprlock` y `hyprpaper`.
- Tema GTK derivado de Adwaita-AMOLED.
- Módulo de vista general de QuickShell (MIT).

## Lo que no se copia

- Datos de cuentas, sesiones, historiales, cookies, credenciales o rutas
  personales.
- Fondos, avatares y capturas del escritorio real.
- Configuración de monitor, escritorios y quicklinks con datos del equipo.
- Metadatos `.git` de los proyectos de origen.
- Backups locales y cachés generadas.

## Licencias y atribución

Los componentes de terceros conservan sus licencias. Los textos están en
`LICENSES/` y los avisos correspondientes en `LICENSES/NOTICES.md`.
