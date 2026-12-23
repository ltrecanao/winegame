# winegame

Instalador y lanzador de juegos de Windows con Wine, pensado para usarse desde la terminal. Un prefix por juego, un archivo de configuración por juego y comandos para instalar, registrar, lanzar y mantener.

- Proyecto: esta carpeta del repositorio (por ejemplo `~/winegame/`)
  - `winegame` — el script ejecutable (CLI).
  - `winegame-tui` — la interfaz de terminal (TUI, Python + `curses`).
  - `README.md` — esta documentación (`winegame docs` la abre).
  - `defaults.conf.example` — ejemplo de configuración global.
  - `instalar.sh` — crea los enlaces en `/usr/local/bin` y la config inicial.
- Comando: `/usr/local/bin/winegame` (enlace al script del proyecto)
- Configuración: `~/.local/share/winegame/`
- Prefixes por defecto: `~/Games/<id>`
- Wine descargados: `~/.local/share/winegame/wine/<nombre>/`

---

## Índice

1. [Requisitos](#requisitos)
2. [Inicio rápido](#inicio-rápido)
3. [Comandos](#comandos)
4. [Interfaz de terminal (TUI)](#interfaz-de-terminal-tui)
5. [Cómo funciona `install`](#cómo-funciona-install)
6. [Archivos de configuración](#archivos-de-configuración)
7. [Gestión de Wine](#gestión-de-wine)
8. [Variables de entorno](#variables-de-entorno)
9. [Solución de problemas](#solución-de-problemas)
10. [Ejemplo: instalar un juego desde una ISO](#ejemplo-instalar-un-juego-desde-una-iso)
11. [Limitaciones](#limitaciones)

---

## Requisitos

- Linux con `bash` (probado con bash 5.2).
- `curl`, `tar`, `find`, `sha256sum`/`sha512sum` (de `coreutils`), `timeout`
  (también de `coreutils`) y `df`.
- Para la TUI (`winegame tui`): `python3` (solo biblioteca estándar, `curses`).
- Para el autocompletado opcional: `bash`, `zsh` o `fish` (ver
  [`completions`](#completions-bashzshfish)).

**No hace falta tener Wine instalado de antemano.** `winegame wine fetch`
descarga y extrae su propio Wine (GE-Proton) usando solo `curl` y `tar`. Ese
build ya trae `wine`, `wineboot` y `wineserver`.

Para *jugar* sí se necesita un Wine, pero puede ser el recién descargado:

```bash
winegame wine fetch ge --use   # descarga GE-Proton y lo deja por defecto
winegame wine ls               # ver qué Wine detecta el programa
```

Si preferís el Wine del sistema (o uno de tu `PATH`), winegame lo detecta
solo. En ese caso los requisitos son los del propio Wine: en distribuciones de
64 bits, las librerías de 32 bits (`i386`) para crear prefixes de 32 bits y
mostrar diálogos correctamente.

### Instalación del propio winegame

El script no depende de una ruta concreta: podés clonar o copiar el proyecto
donde quieras. Para dejarlo disponible como comando del sistema crea los
enlaces en `/usr/local/bin` (y, si falta, la configuración inicial):

```bash
cd /ruta/al/repo/winegame
./instalar.sh
winegame help
winegame doctor
```

`/usr/local/bin` normalmente requiere permisos de root: `instalar.sh` usa
`sudo` solo para crear los enlaces si hace falta (te va a pedir la contraseña).
Si preferís una instalación solo para tu usuario, podés usar
`WINEGAME_BIN_DIR="$HOME/.local/bin" ./instalar.sh`; si ya existían enlaces
antiguos en `~/.local/bin` apuntando a este repo, se limpian solos.

`instalar.sh` no copia los scripts: crea enlaces simbólicos (`winegame` y
`winegame-tui`), así que cualquier edición en el repo se aplica al instante. La
documentación que abre `winegame docs` es este mismo `README.md`. Si el repo se
copió sin permisos de ejecución, `instalar.sh` los restaura; también podés
ejecutar `bash winegame` o `python3 winegame-tui` sin cambiar permisos.

Para tener autocompletado en bash, agregá esto a tu `~/.bashrc`:

```bash
eval "$(winegame completions bash)"
```

---

## Inicio rápido

```bash
# Ver la ayuda general o la de un comando concreto
winegame help
winegame help install

# Revisar que todo esté listo (Wine, librerías, herramientas, juegos)
winegame doctor

# Abrir la interfaz de terminal (TUI): sin argumentos o con 'tui'
winegame
winegame tui

# Instalar un juego desde su Setup.exe
winegame install "Mi Juego" /ruta/al/Setup.exe

# Instalar un DLC en un juego ya instalado
winegame dlc mi-juego /ruta/al/setup_dlc.exe

# Ver el comando exacto que se ejecutaría, sin lanzarlo
winegame run --dry-run mi-juego

# Jugar
winegame run mi-juego

# Listar lo registrado y su estado
winegame list
```

Si el instalador está dentro de un ISO:

```bash
sudo mount -o loop,ro juego.iso /mnt/iso
winegame install "Mi Juego" /mnt/iso/Setup.exe
sudo umount /mnt/iso
winegame run mi-juego
```

---

## Comandos

### `install <nombre> <setup.exe>`

Crea un prefix nuevo y ejecuta el instalador. Al terminar busca los `.exe`
nuevos dentro del prefix y registra el juego. El instalador se ejecuta desde la
carpeta donde está el `setup.exe` (así encuentra los `.bin` que lo acompañan).

Opciones:

| Opción | Descripción |
|---|---|
| `--prefix DIR` | Usa otro directorio para el prefix (por defecto `~/Games/<id>`). |
| `--arch win32\|win64` | Arquitectura del prefix (por defecto `win64`). |
| `--exe RUTA` | No preguntar: usa este ejecutable como juego. |
| `--no-laa` | No desactiva *Large Address Aware* al instalar (por defecto se desactiva). |
| `--reuse` | Permite reutilizar un prefix ya existente (o reinstalar sobre un juego ya registrado con el mismo id). |
| `--setup-args "..."` | Argumentos extra para el instalador (admite comillas). Ej: `"/VERYSILENT /SUPPRESSMSGBOXES /NORESTART /SP-"` para Inno Setup/GOG. |

Durante la instalación aplica automáticamente:

- `WINE_LARGE_ADDRESS_AWARE=0` y `PROTON_FORCE_LARGE_ADDRESS_AWARE=0`
  (evita el clásico error `unarc.dll`/`ISDone.dll` de los repacks al 80–99 %).
- `WINEDLLOVERRIDES=mscoree,mshtml=` (evita los avisos de Wine Mono/Gecko).
- `WINEDEBUG=-all` salvo que se exporte `WINEGAME_VERBOSE=1`.
- Copia al prefix las DLL de runtime que incluya el build de Wine (DXVK y
  `libvkd3d-*` de GE-Proton) para que Direct3D funcione al ejecutar el juego.

También avisa si el `setup.exe` está en una ruta con caracteres no ASCII, una
causa habitual de fallos de `unarc.dll`.

Si la creación del prefix tarda más de 4 minutos, la aborta y sugiere cambiar
de Wine (bug de prefix colgado en `Wow64Install` en builds antiguos).

Si el instalador falla, borra el prefix si lo acababa de crear (para que puedas
reintentar limpio). Si no hay terminal interactiva y no se puede decidir el
ejecutable solo (no se detectó ninguno o hay varios), el comando termina con un
mensaje claro en lugar de quedarse esperando; repetilo con `--exe RUTA`. Con
`--reuse` sobre un juego ya registrado se conserva su ejecutable si sigue
existiendo.

### `dlc <juego> <setup_dlc.exe> [más setups...] [--setup-args "..."]`

Instala uno o más DLCs dentro del prefix de un juego ya registrado, sin crear
un prefix nuevo ni registrar otro juego. Sirve para DLCs de GOG y de otras
tiendas que se instalan sobre el juego base:

```bash
winegame dlc grim-dawn ~/Descargas/DLC/setup_grim_dawn_-_crucible.exe
winegame dlc grim-dawn DLC/setup_dlc1.exe DLC/setup_dlc2.exe
winegame dlc grim-dawn DLC/setup_dlc.exe --setup-args "/VERYSILENT /NORESTART"
```

- Usa el prefix, el Wine y la configuración del juego elegido.
- Ejecuta cada instalador desde la carpeta donde está el `.exe` (así encuentra
  los `.bin` que lo acompañan).
- Aplica las mismas variables anti-`unarc` y el chequeo de librerías i386 que
  `install`.

### `add <nombre> <juego.exe>`

Registra un juego ya instalado, sin instalar nada.

| Opción | Descripción |
|---|---|
| `--prefix DIR` | Prefix donde vive el juego. Si se omite y el `.exe` está dentro de `.../drive_c/...`, el prefix se deduce automáticamente; si no, `~/Games/<id>`. |
| `--wine BIN` | Fija un Wine concreto solo para este juego. |
| `--force`, `-f` | Sobrescribe un juego ya registrado con el mismo id. |

Las rutas relativas se convierten a absolutas. Si el id ya existe, el comando
avisa y no pisa nada salvo que pases `--force`.

### `run <nombre> [--dry-run] [--verbose] [--] [argumentos...]`

Lanza el ejecutable registrado dentro de su prefix, con su `workdir`, su
`ENV` y sus `ARGS`. Todo lo que vaya después del nombre se pasa al `.exe`
(el `--` opcional sirve para separar). Silencia `WINEDEBUG` y los logs de DXVK
salvo que exportes `WINEGAME_VERBOSE=1`, uses `--verbose`/`-v`, o definas esas
variables en el `ENV` del juego.

- `--dry-run`, `-n`: muestra el `cd`, el entorno y el comando exacto sin
  ejecutarlo. Útil para diagnosticar.
- Si DXVK está activo y el juego define su propio `WINEDLLOVERRIDES`, se
  fusionan los overrides en lugar de pisarse.
- Si el `workdir` configurado ya no existe, avisa y usa la carpeta del `.exe`.
- Las opciones propias van antes del nombre del juego; si necesitás pasar algo
  que empieza con `-` al juego, poné `--` antes.

Desde la TUI, al cerrar el juego se vuelve automáticamente al panel; si terminó
con error, espera `Enter` para que puedas leer el mensaje.

### `list` (alias `ls`)

Muestra id, nombre, estado y ejecutable de cada juego registrado. La columna
`ESTADO` indica `ok`, `sin exe`, `falta exe` o `falta prefix`. Con `--quiet`
(`-q`) imprime solo los ids, ideal para scripts:

```bash
winegame list
winegame list --quiet
```

### `show <nombre>` (alias `info`)

Muestra la configuración efectiva: prefix, exe, workdir, Wine, argumentos,
variables de entorno y fecha de registro. Marca si faltan el ejecutable o el
prefix y funciona aunque todavía no tengas un Wine configurado.

### `set <nombre> <clave> <valor>`

Cambia un dato del juego. Claves válidas: `exe`, `workdir`, `prefix`, `wine`,
`args`.

```bash
winegame set mi-juego exe "$HOME/Games/mi-juego/drive_c/Juego/game.exe"
winegame set mi-juego workdir "$HOME/Games/mi-juego/drive_c/Juego"
winegame set mi-juego prefix "$HOME/Games/mi-juego"
winegame set mi-juego wine /ruta/bin/wine
winegame set mi-juego args '"-windowed" "-foo bar" --novsync'
winegame set mi-juego wine ""      # volver al Wine por defecto
```

Las rutas se normalizan a absolutas y `wine` debe ser ejecutable (o vacío).
`args` respeta comillas simples/dobles y `\`, así que los argumentos con
espacios funcionan; las comillas sin cerrar dan error.

### `env <nombre> [--unset CLAVE ...] [CLAVE=VALOR ...]`

Sin argumentos muestra las variables del juego (una `CLAVE=VALOR` por línea).
Con `CLAVE=VALOR` las añade (si la clave ya existía, la reemplaza) y con
`--unset CLAVE` las quita. Los nombres deben ser válidos
(`[A-Za-z_][A-Za-z0-9_]*`):

```bash
winegame env mi-juego WINEDLLOVERRIDES=mscoree,mshtml= DXVK_HUD=1
winegame env mi-juego --unset DXVK_HUD
```

### `edit <nombre>`

Abre el `.conf` del juego en `$EDITOR` (o `nano`). `$EDITOR` puede incluir
argumentos (por ejemplo `EDITOR="code --wait"`).

### `remove <nombre> [--purge] [--yes]`

Quita el juego de la lista. Con `--purge` borra además el prefix completo
(partidas y archivos incluidos); se niega a borrar rutas peligrosas como `/`,
tu `$HOME` o la carpeta raíz de prefixes. Pide confirmación (también para el
purge) salvo que pases `--yes` (`-y`). Sin terminal interactiva, usá `--yes`:
el comando falla con un mensaje claro en vez de colgarse.

```bash
winegame remove mi-juego
winegame remove mi-juego --purge --yes
```

### `winecfg <nombre>` / `regedit <nombre>` / `cmd <nombre> ...`

Ejecuta herramientas de Wine dentro del prefix del juego:

```bash
winegame winecfg mi-juego
winegame regedit mi-juego
winegame cmd mi-juego /c "echo hola"
```

### `wine [show|ls|use <ruta>|fetch ...|remove <nombre>]`

Ver [Gestión de Wine](#gestión-de-wine).

### `deps [--install]`

Comprueba las librerías de 32 bits que necesita el Wine configurado (loader
`ld-linux.so.2`, X11, ALSA, PulseAudio, PipeWire, Wayland, Vulkan/GL, etc.).
Si falta alguna, muestra el comando `apt` exacto para tu distribución.

```bash
winegame deps
winegame deps --install   # pide sudo y ejecuta dpkg --add-architecture + apt
```

`winegame install` y `winegame run` hacen esta comprobación automáticamente y
avisan (o se detienen) si falta soporte de 32 bits. Desde la TUI podés hacer lo
mismo con la tecla `D` (ver [Dependencias de 32 bits](#dependencias-de-32-bits-d)).

### `doctor`

Diagnóstico completo de winegame y de tus juegos: comprueba que la
configuración sea escribible, que haya un Wine ejecutable y que responda a
`--version`, si faltan librerías de 32 bits, herramientas básicas (`curl`,
`tar`, checksums), `python3` para la TUI, entorno gráfico (`DISPLAY` /
`WAYLAND_DISPLAY`) y el estado de cada juego registrado. Devuelve código 1 si
encuentra errores, así que sirve en scripts:

```bash
winegame doctor
```

### `paths` (alias `where`)

Muestra las rutas de configuración, juegos, prefixes, Wines descargados y el
Wine efectivo (o `(ninguno configurado)`). Funciona sin tener Wine instalado.

### `docs` (alias `doc`, `manual`)

Muestra esta misma documentación con `$PAGER`.

### `completions <bash|zsh|fish>`

Imprime el script de autocompletado para tu shell (comandos, subcomandos, ids
de juegos, claves de `set`, etc.):

```bash
# bash (~/.bashrc)
eval "$(winegame completions bash)"

# zsh: guardalo como _winegame en una carpeta de tu $fpath
winegame completions zsh > ~/.zfunc/_winegame

# fish
winegame completions fish > ~/.config/fish/completions/winegame.fish
```

### `tui`

Abre la interfaz de terminal (`winegame-tui`). También se puede lanzar
directamente con `winegame-tui` si está en el `PATH`. Acepta `--help`.

### `help [comando]`

`winegame help` muestra la ayuda agrupada; `winegame help install`,
`winegame help run`, `winegame help wine`, etc. muestran la ayuda específica de
ese comando.

---

## Interfaz de terminal (TUI)

Ejecutar `winegame` sin argumentos (en una terminal interactiva) abre la TUI;
también se puede invocar explícitamente con `winegame tui`. Es un panel
interactivo (hecho con `curses` y Python 3, sin dependencias externas) para
manejar juegos y Wines sin escribir comandos.

Requiere una terminal interactiva y `python3` (la biblioteca `curses` viene con
Python en Debian/Ubuntu). Si el terminal es demasiado chico (menos de 50×12),
la TUI lo avisa y solo permite salir con `q`. Respetá `NO_COLOR=1` si querés
desactivar los colores. `winegame-tui --help` muestra esta misma ayuda.

### Panel principal

Muestra a la izquierda la lista de juegos y a la derecha los detalles del
seleccionado (nombre, id, prefix, ejecutable, workdir, Wine, argumentos,
variables de entorno y fecha de instalación). Los juegos cuyo `.exe` o prefix
faltan se marcan con `!` o en rojo. El título de la lista indica cuántos juegos
hay y, si hay un filtro activo, cuántos coinciden y el texto buscado.

| Tecla | Acción |
|---|---|
| `↑` / `↓` (o `j` / `k`) | Moverse por la lista |
| `Inicio` / `Fin` (o `g` / `G`) | Primero / último |
| `Enter` o `r` | Lanzar el juego seleccionado |
| `R` | Lanzar el juego con argumentos personalizados para esta ejecución |
| `/` | Buscar/filtrar juegos por nombre o id |
| `Esc` | Quitar el filtro de búsqueda |
| `i` | Instalar un juego nuevo desde un `setup.exe` |
| `a` | Registrar un juego ya instalado (`add`) |
| `l` | Instalar un DLC en el juego seleccionado (`dlc`) |
| `d` | Ver detalles del juego seleccionado |
| `e` | Editar variables de entorno del juego |
| `s` | Ajustes del juego (exe, workdir, prefix, wine, args, editar `.conf`) |
| `w` | Gestor de Wine (usar, descargar, listar versiones, eliminar) |
| `D` | Revisar o instalar dependencias de 32 bits (`winegame deps`) |
| `x` | Quitar el juego de la lista (con opción de borrar el prefix) |
| `p` | Ver las rutas de configuración, juegos y prefixes |
| `m` | Ver la documentación completa (`README.md`) |
| `?`, `h` o `F1` | Ayuda de teclas |
| `q` | Salir |

Al lanzar un juego, instalar, cargar un DLC o descargar un Wine, la TUI se
suspende y devuelve el terminal a su modo normal para que el programa interactúe
con vos. Al cerrar el juego vuelve automáticamente a la TUI; si el juego terminó
con error, espera `Enter` para que puedas leer el mensaje. En instalaciones,
DLCs, ediciones y descargas también pedirá presionar `Enter` para volver.

### Instalar y registrar

- **Instalar (`i`)**: formulario con nombre, ruta del `setup.exe`, prefix
  opcional, arquitectura (`win64`/`win32`) y argumentos extra del instalador.
  Valida los datos y luego ejecuta `winegame install` en primer plano.
- **Registrar (`a`)**: formulario con nombre, ruta del `juego.exe`, prefix
  opcional y Wine específico opcional; equivale a `winegame add`.
- **Instalar DLC (`l`)**: para el juego seleccionado pide la ruta del
  `setup` del DLC y argumentos opcionales; lo instala dentro del prefix del
  juego (equivale a `winegame dlc`). Se puede repetir para cada DLC.

En los formularios, con el campo de ruta activo (por ejemplo `Ruta del
setup.exe`), presioná `F2` o `Ctrl-O` para abrir el **explorador de archivos**:

| Tecla | Acción |
|---|---|
| `↑` / `↓` (o `j` / `k`) | Moverse por carpetas y archivos |
| `Enter` | Entrar en una carpeta o elegir el archivo seleccionado |
| `Espacio` o `s` | En modo carpeta (por ejemplo al elegir `workdir` o `prefix` en Ajustes), usar la carpeta actual |
| `Retroceso` / `←` | Subir al directorio padre |
| `a` | Alternar entre mostrar solo `.exe` (por defecto) y todos los archivos |
| `h` | Mostrar/ocultar archivos y carpetas ocultos |
| `/` (o `Ctrl-L`) | Escribir una ruta de directorio o archivo directamente |
| `~` | Ir al directorio personal |
| `q` / `Esc` | Cancelar el explorador |

El explorador arranca en la carpeta personal del usuario (`~`); si el campo ya
tiene una ruta, arranca en la carpeta de esa ruta. Al elegir un archivo, su
ruta se completa en el campo del formulario; después se puede editar a mano si
hace falta y confirmar con `Enter`. El mismo explorador (`F2`/`Ctrl-O`) está
disponible en los campos de ruta de la pantalla de Ajustes (`exe`, `workdir`,
`prefix`, `wine`).

### Variables de entorno (`e`)

Lista las variables del juego. `Enter` edita la seleccionada (permite cambiar
el valor o el nombre), `a` agrega una `CLAVE=VALOR` (reemplazando la clave si
ya existía) y `d`/`Supr` quita la seleccionada. Usa internamente `winegame env`
y `winegame env --unset`.

### Ajustes (`s`)

Permite cambiar `exe`, `workdir`, `prefix`, `wine` o `args` con validaciones
básicas de rutas, o abrir el `.conf` en `$EDITOR` (por defecto `nano`). En los
campos de ruta se puede usar `F2` o `Ctrl-O` para abrir el explorador; en
`args` se admiten comillas (`-windowed "-foo bar"`). `wine` vacío vuelve al
Wine por defecto.

### Gestor de Wine (`w`)

Lista los Wines detectados (el del `PATH` y los descargados en
`~/.local/share/winegame/wine/`), marcando el actual con `*`.

| Tecla | Acción |
|---|---|
| `Enter` o `u` | Usar el Wine seleccionado por defecto |
| `f` | Menú para descargar GE-Proton o Kron4ek (última o versión específica) y listar versiones disponibles |
| `x` | Borrar un Wine descargado por `winegame wine fetch` |
| `q` / `Esc` | Volver al panel principal |

### Dependencias de 32 bits (`D`)

Abre un menú para revisar o instalar las librerías que necesita Wine:

- **Revisar dependencias**: ejecuta `winegame deps` y muestra el resultado en
  una ventana.
- **Instalar dependencias con apt**: confirma y ejecuta
  `winegame deps --install` en primer plano (pide `sudo`, habilita `i386` y
  usa `apt`). Al terminar pide `Enter` para volver a la TUI.

---

## Cómo funciona `install`

1. Valida el `setup.exe` y avisa de rutas problemáticas.
2. Crea el directorio del prefix y ejecuta:

   ```bash
   WINEPREFIX=<prefix> WINEARCH=<arch> wineboot --init
   ```

   con un límite de 240 s.
3. Toma una instantánea de los `.exe` candidatos que ya había en
   `<prefix>/drive_c` y ejecuta el instalador desde la carpeta del `setup.exe`
   con las variables anti-`unarc` descritas arriba.
4. Al salir el instalador, vuelve a tomar la instantánea y compara las listas
   para detectar los `.exe` nuevos, excluyendo `Temp`, `windows`,
   desinstaladores, redistribuibles y crash handlers. Comparar listas evita
   falsos negativos por marcas de tiempo poco precisas. Si hay varios, te deja
   elegir; si no hay ninguno y el prefix ya existía (por ejemplo con
   `--reuse`), revisa los candidatos existentes. Con `--reuse` sobre un juego ya
   registrado conserva su ejecutable si sigue existiendo. Si no hay terminal
   interactiva, pide `--exe RUTA` en vez de esperar.
5. Guarda el `.conf` del juego en `~/.local/share/winegame/games/<id>.conf`.
   La escritura es atómica (archivo temporal + `mv`) y conserva `INSTALLED_AT`
   cuando editás otros campos.

El instalador se ejecuta en primer plano: las ventanas de Windows aparecen
normalmente y hay que completarlas a mano. El script espera a que termine.

---

## Archivos de configuración

### Global: `~/.local/share/winegame/defaults.conf`

```bash
WINE_DEFAULT="$HOME/.local/share/winegame/wine/GE-Proton11-18/bin/wine"
I386_LIBS="/usr/lib/i386-linux-gnu"
```

- `WINE_DEFAULT`: Wine a usar cuando el juego no fija uno.
- `I386_LIBS`: directorio opcional con librerías de 32 bits (por ejemplo
  FreeType i386) que se añade a `LD_LIBRARY_PATH` al ejecutar Wine.

### Por juego: `~/.local/share/winegame/games/<id>.conf`

```bash
NAME='Mi Juego'
SLUG='mi-juego'
PREFIX="$HOME/Games/mi-juego"
EXE="$HOME/Games/mi-juego/drive_c/Juego/JUEGO.exe"
WORKDIR="$HOME/Games/mi-juego/drive_c/Juego"
GAME_WINE=''
ARGS=()
ENV=('WINEDLLOVERRIDES=mscoree,mshtml=')
INSTALLED_AT='2024-01-01T12:00:00+00:00'
```

Es un archivo de bash que se carga con `source`; los valores se escriben con
`printf %q`, así que las rutas con espacios funcionan. Se puede editar a mano
con `winegame edit <nombre>`.

**Precedencia de Wine** al lanzar un juego:

1. `GAME_WINE` del `.conf` del juego.
2. `WINEGAME_WINE` (variable de entorno).
3. `WINE_DEFAULT` de `defaults.conf`.
4. `wine` encontrado en `PATH`.
5. El último build encontrado en `~/.local/share/winegame/wine/*/bin/wine`.

---

## Gestión de Wine

### `winegame wine show`

Muestra el Wine que se usaría ahora mismo.

### `winegame wine ls`

Lista candidatos: el `wine` del `PATH`, el configurado en `defaults.conf` y los
builds propios en `~/.local/share/winegame/wine/*/bin/wine` (sin duplicados).

### `winegame wine use /ruta/bin/wine`

Fija el Wine por defecto en `defaults.conf`. Normaliza la ruta a absoluta y
verifica que sea ejecutable antes de guardarla.

### `winegame wine fetch`

Descarga un build en `~/.local/share/winegame/wine/` y verifica su checksum.

```bash
winegame wine fetch                  # último GE-Proton (GloriousEggroll)
winegame wine fetch ge               # ídem
winegame wine fetch ge GE-Proton11-18
winegame wine fetch kron4ek          # último Kron4ek estable
winegame wine fetch kron4ek 11.23
winegame wine fetch --list           # versiones disponibles de GE
winegame wine fetch kron4ek --list   # versiones de Kron4ek
winegame wine fetch ge --use         # y lo deja como predeterminado
```

- **GE** descarga `GE-ProtonX.tar.gz` del repo `GloriousEggroll/proton-ge-custom`
  y usa su carpeta interna `files/` (que es un Wine completo: `bin/wine`,
  `lib/`, `share/`). Verifica `sha512`.
- **Kron4ek** descarga `wine-<ver>-staging-amd64.tar.xz` del repo
  `Kron4ek/Wine-Builds`. Verifica `sha256`.
- Ambas descargas van a un temporal dentro de `~/.local/share/winegame/` que se
  borra al terminar, y el build queda como
  `~/.local/share/winegame/wine/<nombre>/`.
- Al final pregunta (si hay terminal interactiva) si usarlo por defecto; con
  `--use` lo hace directamente.
- Si esa versión ya está descargada, aborta sin volver a bajar nada; se borra
  con `winegame wine remove`.
- Si falla la consulta a GitHub o la descarga, muestra un error claro y limpia
  el temporal; podés pasar una versión concreta si `latest` no responde.

> GE-Proton está pensado originalmente para Steam, pero su `files/bin/wine`
> funciona como un Wine normal. Es una buena opción para juegos modernos.

### `winegame wine remove <nombre>`

Borra un build descargado por `wine fetch`. Pide confirmación salvo `--yes`
(`-y`); sin terminal interactiva requiere `--yes`. Rechaza nombres con `/` o
`..` y, si el build borrado era el Wine por defecto, lo desconfigura y avisa
para que elijas otro.

---

## Variables de entorno

| Variable | Efecto |
|---|---|
| `WINEGAME_HOME` | Cambia la carpeta de configuración (por defecto `~/.local/share/winegame`). |
| `WINEGAME_PREFIX_ROOT` | Dónde crear los prefixes nuevos (por defecto `~/Games`). |
| `WINEGAME_BIN_DIR` | Carpeta donde `instalar.sh` crea los enlaces (por defecto `/usr/local/bin`). |
| `WINEGAME_WINE` | Fuerza el binario de Wine (pisa `defaults.conf`). |
| `WINEGAME_VERBOSE=1` | No silencia `WINEDEBUG` ni los logs de DXVK al instalar o ejecutar. |
| `WINEGAME_DXVK=0` | No copia ni activa el DXVK incluido en el build de Wine (fuerza `wined3d`). |
| `NO_COLOR` | Si está definida (por ejemplo `NO_COLOR=1`), desactiva los colores de la CLI y la TUI. |

---

## Solución de problemas

### Primer paso: `winegame doctor`

Antes de tocar nada, corré `winegame doctor`: revisa Wine, librerías de 32
bits, herramientas, `python3`, entorno gráfico y el estado de cada juego
registrado. Para ver el comando exacto que se ejecutaría al lanzar un juego,
usá `winegame run --dry-run <juego>`.

### Un comando pide confirmación y dice que la entrada no es interactiva

Los comandos destructivos (`remove`, `remove --purge`, `wine remove`) piden
confirmación solo si hay TTY; si los usás desde un script, pasá `--yes`. Esto
evita que se queden colgados o que cancelen en silencio. De forma parecida,
`install` sin TTY no puede preguntarte por el ejecutable: pasale `--exe RUTA`.

### `unarc.dll returned an error code: -1 / -11 / -12 / -14`

Es el descompresor de los repacks (FreeArc/Inno Setup). Causas típicas:

- **Memoria / LAA**: el script ya pone `WINE_LARGE_ADDRESS_AWARE=0`. Si el
  instalador trae la casilla "limitar RAM a 2 GB", marcala.
- **Ruta con caracteres no ASCII o demasiado larga**: mové el `setup.exe` y sus
  `.bin` a algo como `~/repacks/juego`.
- **Archivo corrupto**: verificá hashes del repack.
- **Espacio**: dejá libre el doble del tamaño instalado.
- **Antivirus no aplica en Linux**, pero sí los temporales llenos de basura:
  limpiá `~/.cache` si el disco está justo.

### El prefix se queda en "La configuración de Wine está siendo actualizada..."

Suele ser el bug de `rundll32 setupapi,InstallHinfSection Wow64Install` en
Wine viejos. `install` lo detecta a los 4 minutos y aborta. Solución: usar un
Wine moderno:

```bash
winegame wine fetch ge --use
# o
winegame wine use /ruta/a/un/wine/nuevo/bin/wine
```

### `/lib/ld-linux.so.2: could not open` o instaladores que fallan con `System Error. Code: 2`

Falta el soporte de 32 bits del sistema. GE-Proton y otros Wines completos
incluyen librerías `lib/wine/i386-unix/*.so` que necesitan `/lib/ld-linux.so.2`
y librerías de 32 bits (X11, ALSA, etc.). Si faltan, los instaladores de 32
bits (por ejemplo Inno Setup/GOG) no pueden crear ventanas y terminan con
`System Error. Code: 2. Archivo no encontrado`. En Debian/Ubuntu de 64 bits:

```bash
sudo dpkg --add-architecture i386
sudo apt update
sudo apt install libc6:i386 libfreetype6:i386 libx11-6:i386 libxext6:i386 \
  libxrandr2:i386 libxcomposite1:i386 libxfixes3:i386 libxi6:i386 \
  libxcursor1:i386 libxrender1:i386 libxinerama1:i386 libxkbcommon0:i386 \
  libxkbregistry0:i386 libgl1:i386 libasound2t64:i386 libpulse0:i386 \
  libpipewire-0.3-0t64:i386 libwayland-client0:i386 libwayland-egl1:i386 \
  libudev1:i386 libusb-1.0-0:i386 libstdc++6:i386 libdrm2:i386 \
  libdrm-amdgpu1:i386 libpcsclite1:i386 libgnutls30t64:i386
```

`winegame` ahora detecta estas librerías faltantes antes de instalar/ejecutar y
muestra el comando exacto con los paquetes que falten en tu sistema. También
podés comprobarlas o instalarlas directamente con:

```bash
winegame deps
winegame deps --install
```

Después volvé a intentar la instalación (si falló a mitad de camino, winegame
borra el prefix recién creado para que puedas reintentar).

### `Library libvkd3d-shader-1.dll ... not found` / `wined3d.dll ... not found`

Algunos builds de GE-Proton traen `libvkd3d-*.dll` en `lib/vkd3d/` en lugar de
`lib/wine/`, y `wineboot` no las copia al prefix. Sin ellas `wined3d` no carga
y Direct3D falla (la ventana del juego no abre o se queja de `dxgi.dll`,
`d3d9.dll`, etc.).

`winegame` ya las copia automáticamente al prefix antes de instalar, ejecutar o
cargar DLCs (`ensure_prefix_runtime_dlls`), incluso en prefixes creados antes.
Solo hace falta volver a lanzar el juego con `winegame run` para repararlo.

### El juego se ve raro (colores extraños, franjas, imagen recortada o sin color)

Es el renderizado de `wined3d` (OpenGL) con algunos juegos/drivers gráficos.
GE-Proton incluye DXVK (DLL de Direct3D sobre Vulkan) en `lib/wine/dxvk/`;
`winegame` las copia automáticamente al prefix y activa los overrides nativos
al ejecutar (`ensure_prefix_dxvk`). En un prefix ya creado alcanza con volver a
lanzar el juego con `winegame run`.

Si el build de Wine no trae DXVK (por ejemplo, el Wine del sistema), usá uno
que sí lo incluya (`winegame wine fetch ge --use`) o instalá DXVK vos mismo.
Para desactivar DXVK y forzar `wined3d`:

```bash
WINEGAME_DXVK=0 winegame run <juego>
# o por juego:
winegame env <juego> WINEDLLOVERRIDES=d3d8,d3d9,d3d10core,d3d11,dxgi=builtin
```

DXVK necesita un driver Vulkan funcional (en Debian/Ubuntu suele ser
`mesa-vulkan-drivers`).

### `gnutls_process_attach failed to load libgnutls`

Falta GnuTLS de 32 bits (Wine lo carga con `dlopen`). Instalalo con:

```bash
sudo apt install libgnutls30t64:i386
# o, si tu distro usa el nombre anterior:
sudo apt install libgnutls30:i386
```

No impide jugar sin conexión, pero elimina los avisos de Schannel/TLS.

### Los diálogos de Windows salen sin texto

Falta FreeType de 32 bits. Instalalo con el gestor de paquetes:

```bash
sudo apt install libfreetype6:i386
```

o apuntá `I386_LIBS` en `defaults.conf` a un directorio con
`libfreetype.so.6` de 32 bits (como se hizo en este equipo).

### `wine: failed to load ... syswow64\ntdll.dll` / "wine32 is missing"

El Wine del sistema no tiene soporte de 32 bits. No uses ese binario para
instalar; elegí un build completo con `winegame wine use`.

### El instalador abre pero no avanza

Mirá si hay un diálogo tapado. Con Manjaro/GNOME/Wayland a veces queda detrás:
`Alt+Tab` o revisá la barra de tareas.

### Ruido de ALSA (`libasound_module_pcm_pipewire.so`)

Es un aviso, no un error. Si molesta, instalá el plugin de PipeWire para ALSA
de 32 bits o ignorá el mensaje.

### "No detecté ningún ejecutable nuevo" al instalar

`winegame` compara la lista de `.exe` candidatos antes y después del instalador,
así que no depende de marcas de tiempo. Si aun así no encuentra nada, puede que
el juego esté fuera de `drive_c`, que el `.exe` sea muy chico o que el
instalador haya fallado silenciosamente. Revisá el prefix y registralo a mano:

```bash
winegame add "Mi Juego" "/ruta/al/juego.exe" --prefix ~/Games/mi-juego
```

Si el `.exe` está dentro de `.../drive_c/...`, `add` deduce el prefix solo y
podés omitir `--prefix`. Para reinstalar sobre un prefix o juego existente usá
`install --reuse`; si querés forzar un ejecutable concreto, `--exe RUTA`.

---

## Ejemplo: instalar un juego desde una ISO

```bash
# Un instalador repack suele venir dentro de una ISO; montala en solo lectura
sudo mount -o loop,ro /ruta/juego.iso /mnt/iso

# Si el Wine del sistema es viejo y se cuelga creando el prefix,
# descargá uno moderno y usalo como predeterminado
winegame wine fetch kron4ek --use

# Instalación con las variables anti-unarc automáticas
winegame install "Mi Juego" /mnt/iso/Setup.exe

# Jugar
winegame run mi-juego

# Desmontar cuando termine
sudo umount /mnt/iso
```

Resultado: el prefix queda en `~/Games/mi-juego` (o el que se haya elegido) y
el `.conf` en `~/.local/share/winegame/games/mi-juego.conf`.

---

## Limitaciones

- No descarga juegos ni gestiona licencias: solo instala lo que le pases.
- No configura MangoHud. Usa automáticamente el DXVK y las DLL de runtime de
  `vkd3d` incluidos en el build de Wine (GE-Proton) copiándolos al prefix; no
  descarga DXVK por separado. Se puede desactivar con `WINEGAME_DXVK=0`.
- No crea accesos directos de escritorio ni entradas de menú.
- No gestiona múltiples versiones de un mismo juego con perfiles separados
  (podés duplicar el `.conf` a mano).
- `args` en `set` admite comillas simples/dobles y `\`, pero no hace expansión
  de variables ni de comodines; para casos raros podés editar el array a mano
  con `winegame edit`.
- El checksum de GE depende de que el release publique `.sha512sum`; si no
  existe, avisa y continúa sin verificar.
- La TUI necesita una terminal interactiva; para scripts usá la CLI.

---

*Documento de winegame.*
