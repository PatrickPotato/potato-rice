# System Configs

Configuraciones personales de escritorio organizadas para publicarse de forma
selectiva y reinstallarse con un instalador revisable. El repositorio está
pensado para contener **solo archivos de configuración revisados**, sin datos de
cuentas, sesiones, credenciales ni rutas personales.

## Estado y procedencia

La estructura actual se basa parcialmente en **ML4W** y **ML4W OS**: el árbol
instalado corresponde a los dotfiles v2.16 y varias piezas —QuickShell, barra,
temas y el tema de SDDM— proceden de esos proyectos o de proyectos que ML4W
integra. Sobre esa base hay modificaciones propias, documentadas en
[`CREDITS.md`](CREDITS.md).

Este repositorio es una **configuración personal derivada**. No es un proyecto
oficial de ML4W ni de ML4W OS, y quien lo prepara no es autor, mantenedor ni
integrante de esos proyectos.

### Visión a largo plazo

El objetivo es evolucionar hacia un proyecto **técnica y organizativamente
independiente**, con estructura, decisiones y filosofía propias. Esa dirección
no es un rechazo ni una crítica al trabajo de ML4W o ML4W OS: responde al deseo
de crear un proyecto independiente y con prioridades propias, especialmente en
privacidad y elección de herramientas. Las atribuciones y licencias de los
componentes de los que se parte se conservan íntegramente en
[`LICENSES/`](LICENSES/).

## Navegador recomendado

Para este proyecto, el navegador recomendado es **LibreWolf**, por su enfoque
en la privacidad. No se presenta Firefox como opción predeterminada. Ningún
navegador garantiza privacidad absoluta: la configuración ayuda, pero no
sustituye buenas prácticas, actualizaciones ni criterio al usar la red.

## Contenido

- `configs/librewolf/`: preferencia mínima de hojas de estilo, tema `userChrome`/`userContent` adaptado y archivos GTK del tema usado.
- `configs/quickshell/ml4w/`: shell, barra de estado, temas e iconos procedentes del árbol de ML4W.
- `configs/quickshell/overview/`: copia local modificada del módulo standalone de vista general.
- `configs/quickshell/settings/`: paleta y ajustes de la sesión local.
- `configs/sddm/`: configuración general y archivos del tema con textos en español.
- `configs/shell/`: fragmentos opcionales de historial de shell.
- `install.sh`: instalador interactivo, selectivo y sin red.

## Documentación

- [`INSTALL.md`](INSTALL.md): instalación, vista previa, desinstalación y copias de seguridad.
- [`docs/COMPATIBILITY.md`](docs/COMPATIBILITY.md): dependencias y límites de compatibilidad.
- [`PRIVACY.md`](PRIVACY.md): criterios de exclusión, comprobaciones y riesgos restantes.
- [`RECOMMENDATIONS.md`](RECOMMENDATIONS.md): recomendaciones opcionales generales y específicas de ML4W OS.
- [`CREDITS.md`](CREDITS.md): procedencia, licencias y modificaciones propias.
- [`LICENSES/`](LICENSES/): textos legales íntegros.

## Uso rápido

```sh
./install.sh --list
./install.sh --dry-run --component librewolf-profile
./install.sh --apply --component librewolf-profile
```

La vista previa es el modo predeterminado. El instalador nunca escribe sin
confirmación explícita y no crea copias de seguridad automáticas.

## Licencias

Cada componente conserva su licencia. No se ha unificado todo el repositorio
bajo una única licencia: consulta `CREDITS.md` y `LICENSES/` antes de redistribuir.
