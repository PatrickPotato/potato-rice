# Sincronizar los dotfiles actuales con el repositorio

`sync.sh` copia hacia este repositorio los archivos que tú indiques en
`sync-manifest.tsv`. No busca configuraciones, no analiza contenidos y no
intenta adivinar qué es privado: solo lee el manifiesto y el archivo de
exclusiones.

## Uso rápido

```sh
./sync.sh --dry-run     # ver qué se copiaría (no escribe nada)
./sync.sh               # ver el plan y pedir confirmación global
./sync.sh --apply       # aplicar, confirmando cada archivo que ya exista
```

En el modo normal:

1. Se muestra el plan con los archivos nuevos, modificados, iguales, excluidos
   y ausentes.
2. Se pide confirmación global antes de escribir.
3. Si un archivo del repositorio ya existe y su contenido es distinto, se pide
   confirmación otra vez. Puedes responder `s` (sí), `n` (no), `t` (todos),
   `d` (ver diferencias) o `q` (salir).

Los archivos nuevos se copian sin pregunta porque no sobrescriben nada. Los
archivos idénticos se omiten. Los conflictos (por ejemplo, un archivo de origen
que choca con un directorio del repositorio) se avisan y no se tocan.

El programa **no borra** archivos del repositorio que ya no existan en el
sistema. Si quieres eliminar algo, hazlo a mano y revisa el cambio con `git`.

## Manifiesto

Cada línea de `sync-manifest.tsv` tiene dos columnas separadas por un
tabulador:

```text
ORIGEN<TAB>DESTINO
```

- `ORIGEN` es relativo a `$HOME`, o una ruta absoluta, o empieza por `~/`.
- `DESTINO` es siempre relativo a la raíz de este repositorio.
- Si el origen es un directorio, se copian sus archivos (siguiendo enlaces
  simbólicos). Si es un archivo, se copia solo ese archivo.
- Las líneas vacías y las que empiezan por `#` se ignoran.

Ejemplo:

```text
.config/hypr	configs/hypr
.zshrc	configs/shell/zshrc
~/.config/app/config.conf	configs/app/config.conf
```

Para añadir una configuración nueva, añade su línea y comprueba el resultado con
`./sync.sh --dry-run`. Si la ruta no existe, aparecerá como `FALTA` y la
aplicación se bloqueará hasta que la corrijas o uses `--ignore-missing`.

## Exclusiones

`sync-excludes.txt` contiene patrones de nombres y rutas que nunca se copian,
aunque estén dentro de un directorio listado en el manifiesto:

- Se comparan con la ruta relativa, el nombre del archivo y cada una de sus
  carpetas.
- Admiten comodines de Bash: `*`, `?` y `[...]`.
- Una regla `.git` excluye todo el contenido de cualquier carpeta `.git`.

Para excluir un archivo concreto, añade su nombre o ruta:

```text
*.key
*.sqlite
mi-token.txt
chrome/prefs.js
```

Para añadir o quitar una exclusión, edita el archivo y vuelve a ejecutar
`./sync.sh --dry-run --verbose`: las rutas excluidas se muestran con la etiqueta
`[EXCLUIDO]`.

## Valores personales dentro de un archivo

Las exclusiones actúan sobre **nombres de archivo**, no sobre su contenido. No
hay detección automática de contraseñas, tokens, cookies, correos, nombres de
usuario, IP ni rutas locales. Por eso:

- Si un archivo contiene secretos que no quieres publicar, **no lo añadas al
  manifiesto**.
- Si solo una parte del archivo es privada, guarda en el repositorio una
  versión plantilla sin esos valores y mantén la versión real fuera del
  manifiesto.
- Si un directorio contiene tanto archivos útiles como privados, lista los
  archivos concretos en lugar del directorio completo, o añade patrones a
  `sync-excludes.txt`.
- Revisa siempre `git diff` antes de hacer commit. Un `.gitignore` no protege
  un archivo privado que ya esté rastreado por git.

El programa no inspecciona los archivos para avisarte de un secreto: esa
responsabilidad queda explícitamente en el manifiesto y en la revisión previa
al commit.

## Antes de aplicar

El repositorio git es la red de seguridad. Se recomienda hacer commit o guardar
los cambios pendientes antes de sincronizar, para poder comparar y revertir:

```sh
git status
git diff
./sync.sh --dry-run
./sync.sh
```

## Opciones

```text
--dry-run            Muestra el plan y termina sin escribir nada.
--apply              Aplica el plan; pregunta antes de sobrescribir.
--yes                No pregunta nada; solo válido junto con --apply.
--ignore-missing     Continúa aunque falte alguna ruta de origen.
--verbose            Muestra también archivos iguales y excluidos.
--manifest ARCHIVO   Usa otro manifiesto.
--excludes ARCHIVO   Usa otro archivo de exclusiones.
--home DIR           Usa DIR como raíz de los orígenes relativos.
```

También se pueden usar las variables `SYNC_HOME`, `SYNC_MANIFEST`,
`SYNC_EXCLUDES` y `SYNC_REPO`.

## Pruebas

```sh
./tests/test-sync.sh
```

Las pruebas usan un HOME y un repositorio temporales dentro de `.tmp` y no
escriben en las rutas reales.
