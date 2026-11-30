# Instalación

El instalador es un script local, interactivo y sin acceso a red. **No recopila
ni envía telemetría, credenciales ni datos personales.** No modifica nada en
modo vista previa.

## Componentes

| Componente | Qué instala |
|---|---|
| `librewolf-profile` | `user.js` y `chrome/userContent.css` en el perfil de LibreWolf que elijas (o el detectado). |
| `librewolf-gtk-theme` | `gtk.css`, `gtk-dark.css` y `libadwaita-tweaks.css` en el tema GTK indicado. |
| `quickshell-ml4w` | Shell, barra, tema e iconos en `~/.config/quickshell/` (o destino alternativo). |
| `quickshell-overview` | Módulo standalone modificado en su ruta de configuración. |
| `sddm-spanish` | `/etc/sddm.conf` y archivos del tema SDDM con textos en español. Requiere permisos de sistema. |
| `shell-history` | Fragmentos opcionales para `~/.bashrc` / `~/.zshrc`. |

Puedes combinar varios componentes repitiendo `--component`.

## Vista previa y aplicación

```sh
./install.sh --list
./install.sh --dry-run --component librewolf-profile --component shell-history
./install.sh --apply --component librewolf-profile --component shell-history
```

- Sin `--apply`, el script solo muestra lo que haría.
- Con `--apply`, muestra cada cambio y pide confirmación `s/N` **por archivo**.
- Si el destino ya existe, se omite. Para permitir reemplazos usa `--force`; aun así se pedirá confirmación específica.
- Si algún directorio destino es un enlace simbólico, se muestra un aviso y se exige confirmación adicional.

## Selección de destino

Por defecto se usa `$HOME`. Puedes probar en otro directorio con:

```sh
./install.sh --dry-run --target "$HOME/Public/System-Configs/.tmp/ejemplo"
```

El ejemplo usa una ruta temporal dentro de este repositorio; el script no crea
logs ni registra esa ruta. Puedes usar cualquier destino que tengas permiso
para escribir.

## Copias de seguridad

**No se crean copias automáticas.** Si quieres una copia, indica una ruta:

```sh
./install.sh --apply --component librewolf-profile --backup-dir "$HOME/Public/System-Configs/.tmp/backup"
```

Si la ruta está fuera de `~/Public/System-Configs`, el script se negará salvo
que añadas `--allow-external-backup`, que es una autorización explícita.

## SDDM

Los archivos de SDDM están fuera de `$HOME`. Por seguridad:

- Sin `--allow-system`, el componente `sddm-spanish` solo imprime los comandos manuales sugeridos y no toca `/etc` ni `/usr/share`.
- Con `--allow-system`, el script pide confirmación por archivo y usa `sudo` si no se ejecuta como root.

No se incluyen imágenes ni avatares del tema: el componente solo añade la
configuración y los QML revisados sobre un tema SDDM ya instalado. Antes de
aplicarlo, comprueba que ese tema es compatible y que tienes otra sesión
disponible por si necesitas revertir.

## Desinstalación

Cada instalación escribe un manifiesto ignorado por Git en
`~/Public/System-Configs/.install-state/manifest.tsv`. Para revertir solo lo que
el instalador registró:

```sh
./install.sh --uninstall
./install.sh --uninstall --component librewolf-profile
```

La desinstalación elimina únicamente archivos listados en ese manifiesto, pide
confirmación y no borra directorios. Si el manifiesto no existe, el script
explica qué archivos tendrías que quitar manualmente; no adivina rutas.

## Comprobaciones

El script verifica, según el componente, la presencia de `librewolf`, `qs`,
`hyprctl`, `sddm` y Qt 6. Las ausencias se avisan; no instala paquetes ni
descarga nada. Para validar el script sin ejecutarlo:

```sh
bash -n install.sh
```
