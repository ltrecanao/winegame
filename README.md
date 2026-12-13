# winegame

Instalador y lanzador de juegos de Windows con Wine, pensado para usarse desde la terminal. Un prefix por juego, un archivo de configuración por juego y comandos para instalar, registrar, lanzar y mantener.

- Proyecto: esta carpeta del repositorio (por ejemplo `~/winegame/`)
  - `winegame` — el script ejecutable.
  - `README.md` — esta documentación (`winegame docs` la abre).
  - `defaults.conf.example` — ejemplo de configuración global.
  - `instalar.sh` — crea el enlace en `~/.local/bin` y la config inicial.
- Comando: `~/.local/bin/winegame` (enlace al script del proyecto)
- Configuración: `~/.local/share/winegame/`
- Prefixes por defecto: `~/Games/<id>`
- Wine descargados: `~/.local/share/winegame/wine/<nombre>/`

---

## Índice

1. [Requisitos](#requisitos)
2. [Inicio rápido](#inicio-rápido)
3. [Comandos](#comandos)
4. [Cómo funciona `install`](#cómo-funciona-install)
5. [Archivos de configuración](#archivos-de-configuración)
6. [Gestión de Wine](#gestión-de-wine)
7. [Variables de entorno](#variables-de-entorno)
8. [Solución de problemas](#solución-de-problemas)
9. [Ejemplo: instalar un juego desde una ISO](#ejemplo-instalar-un-juego-desde-una-iso)
10. [Limitaciones](#limitaciones)

---

## Requisitos

- Linux con `bash` (probado con bash 5.2).
- `curl`, `tar`, `find`, `sha256sum`/`sha512sum` (de `coreutils`), `timeout`
  (también de `coreutils`) y `df`.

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
donde quieras. Para dejarlo disponible como comando (crea el enlace en
`~/.local/bin` y, si falta, la configuración inicial):

```bash
cd /ruta/al/repo/winegame
./instalar.sh
winegame help
```

`instalar.sh` no copia el script: crea un enlace simbólico, así que cualquier
edición en el script del repo se aplica al instante. La documentación que abre
`winegame docs` es este mismo `README.md`.

---

## Inicio rápido

```bash
# Ver la ayuda
winegame help

# Instalar un juego desde su Setup.exe
winegame install "Mi Juego" /ruta/al/Setup.exe

# Jugar
winegame run mi-juego

# Listar lo registrado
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
nuevos dentro del prefix y registra el juego.

Opciones:

| Opción | Descripción |
|---|---|
| `--prefix DIR` | Usa otro directorio para el prefix (por defecto `~/Games/<id>`). |
| `--arch win32\|win64` | Arquitectura del prefix (por defecto `win64`). |
| `--exe RUTA` | No preguntar: usa este ejecutable como juego. |
| `--no-laa` | No desactiva *Large Address Aware* al instalar (por defecto se desactiva). |
| `--reuse` | Permite reutilizar un prefix ya existente. |
| `--setup-args "..."` | Argumentos extra para el instalador (separados por espacios). Ej: `"/VERYSILENT /SUPPRESSMSGBOXES /NORESTART /SP-"` para Inno Setup/GOG. |

Durante la instalación aplica automáticamente:

- `WINE_LARGE_ADDRESS_AWARE=0` y `PROTON_FORCE_LARGE_ADDRESS_AWARE=0`
  (evita el clásico error `unarc.dll`/`ISDone.dll` de los repacks al 80–99 %).
- `WINEDLLOVERRIDES=mscoree,mshtml=` (evita los avisos de Wine Mono/Gecko).
- `WINEDEBUG=-all` salvo que se exporte `WINEGAME_VERBOSE=1`.

También avisa si el `setup.exe` está en una ruta con caracteres no ASCII, una
causa habitual de fallos de `unarc.dll`.

Si la creación del prefix tarda más de 4 minutos, la aborta y sugiere cambiar
de Wine (bug de prefix colgado en `Wow64Install` en builds antiguos).

### `add <nombre> <juego.exe>`

Registra un juego ya instalado, sin instalar nada.

| Opción | Descripción |
|---|---|
| `--prefix DIR` | Prefix donde vive el juego (si no, `~/Games/<id>`). |
| `--wine BIN` | Fija un Wine concreto solo para este juego. |

### `run <nombre> [--] [argumentos...]`

Lanza el ejecutable registrado dentro de su prefix, con su `workdir`, su
`ENV` y sus `ARGS`. Todo lo que vaya después del nombre se pasa al `.exe`
(el `--` opcional sirve para separar).

### `list`

Muestra id, nombre y ejecutable de cada juego registrado.

### `show <nombre>`

Muestra la configuración efectiva: prefix, exe, workdir, Wine, argumentos,
variables de entorno y fecha de registro.

### `set <nombre> <clave> <valor>`

Cambia un dato del juego:

```bash
winegame set mi-juego exe "$HOME/Games/mi-juego/drive_c/Juego/game.exe"
winegame set mi-juego workdir "$HOME/Games/mi-juego/drive_c/Juego"
winegame set mi-juego wine /ruta/bin/wine
winegame set mi-juego args "-windowed -novsync"
```

`args` se separa por espacios (no admite comillas anidadas).

### `env <nombre> [CLAVE=VALOR ...]`

Sin argumentos muestra las variables del juego. Con argumentos las añade:

```bash
winegame env mi-juego WINEDLLOVERRIDES=mscoree,mshtml= DXVK_HUD=1
```

### `edit <nombre>`

Abre el `.conf` del juego en `$EDITOR` (o `nano`).

### `remove <nombre> [--purge]`

Quita el juego de la lista. Con `--purge` pregunta además si borrar el prefix
completo (partidas y archivos incluidos). Pide confirmación en ambos pasos.

### `winecfg <nombre>` / `regedit <nombre>` / `cmd <nombre> ...`

Ejecuta herramientas de Wine dentro del prefix del juego:

```bash
winegame winecfg mi-juego
winegame regedit mi-juego
winegame cmd mi-juego /c "echo hola"
```

### `wine [show|ls|use <ruta>|fetch ...|remove <nombre>]`

Ver [Gestión de Wine](#gestión-de-wine).

### `paths`

Muestra las rutas de configuración, juegos y prefixes.

### `docs`

Muestra esta misma documentación con `$PAGER`.

---

## Cómo funciona `install`

1. Valida el `setup.exe` y avisa de rutas problemáticas.
2. Crea el directorio del prefix y ejecuta:

   ```bash
   WINEPREFIX=<prefix> WINEARCH=<arch> wineboot --init
   ```

   con un límite de 240 s.
3. Crea un archivo marcador y ejecuta el instalador con las variables
   anti-`unarc` descritas arriba.
4. Al salir el instalador, busca en `<prefix>/drive_c` los `.exe` más nuevos
   que el marcador, excluyendo `Temp`, `windows`, desinstaladores,
   redistribuibles y crash handlers. Si hay varios, te deja elegir.
5. Guarda el `.conf` del juego en `~/.local/share/winegame/games/<id>.conf`.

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

Lista candidatos: `PATH` y builds propios.

### `winegame wine use /ruta/bin/wine`

Fija el Wine por defecto en `defaults.conf`.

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

> GE-Proton está pensado originalmente para Steam, pero su `files/bin/wine`
> funciona como un Wine normal. Es una buena opción para juegos modernos.

### `winegame wine remove <nombre>`

Borra un build descargado por `wine fetch`. Pide confirmación y avisa si era el
Wine por defecto.

---

## Variables de entorno

| Variable | Efecto |
|---|---|
| `WINEGAME_HOME` | Cambia la carpeta de configuración (por defecto `~/.local/share/winegame`). |
| `WINEGAME_PREFIX_ROOT` | Dónde crear los prefixes nuevos (por defecto `~/Games`). |
| `WINEGAME_WINE` | Fuerza el binario de Wine (pisa `defaults.conf`). |
| `WINEGAME_VERBOSE=1` | No silencia `WINEDEBUG` durante la instalación. |

---

## Solución de problemas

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

El instalador pudo haber creado el `.exe` con fecha anterior al marcador o
fuera de `drive_c`. Registralo a mano:

```bash
winegame add "Mi Juego" "/ruta/al/juego.exe" --prefix ~/Games/mi-juego
```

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
- No configura DXVK, vkd3d ni MangoHud. Si los necesitás, agregalos como
  variables (`env`) o usá un runner que ya los incluya.
- No crea accesos directos de escritorio ni entradas de menú.
- No gestiona múltiples versiones de un mismo juego con perfiles separados
  (podés duplicar el `.conf` a mano).
- `args` en `set` se separa por espacios; para argumentos con espacios usá
  `edit` y escribí el array a mano.
- El checksum de GE depende de que el release publique `.sha512sum`; si no
  existe, avisa y continúa sin verificar.

---

*Documento generado para winegame 1.1.*
