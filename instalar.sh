#!/usr/bin/env bash
# Instalador de winegame: crea los enlaces en /usr/local/bin y la
# configuración inicial si no existe.
set -euo pipefail

DIR=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
BIN_DIR="${WINEGAME_BIN_DIR:-/usr/local/bin}"
CONF_DIR="${WINEGAME_HOME:-${XDG_DATA_HOME:-$HOME/.local/share}/winegame}"
DEFAULTS="$CONF_DIR/defaults.conf"

# Ejecuta un comando como root solo si hace falta (por ejemplo para escribir
# en /usr/local/bin sin ser root). Para un BIN_DIR propio no pide sudo.
as_root() {
    if [[ $EUID -eq 0 ]]; then
        "$@"
    elif command -v sudo >/dev/null 2>&1; then
        sudo "$@"
    else
        echo "Error: no puedo escribir en $BIN_DIR y no encontré sudo." >&2
        echo "Instalá con permisos de root o probá: WINEGAME_BIN_DIR=\"\$HOME/.local/bin\" ./instalar.sh" >&2
        exit 1
    fi
}

mkdir -p "$CONF_DIR"

# Asegurar permisos de ejecución aunque el repo se haya copiado sin ellos.
chmod +x "$DIR/winegame" 2>/dev/null || true
[[ -f $DIR/winegame-tui ]] && chmod +x "$DIR/winegame-tui" 2>/dev/null || true

# Enlace (no copia): editar el script del repo afecta al comando al instante.
if [[ -d $BIN_DIR && -w $BIN_DIR ]] || [[ ! -e $BIN_DIR && -w $(dirname -- "$BIN_DIR") ]]; then
    mkdir -p "$BIN_DIR"
    ln -sfn "$DIR/winegame" "$BIN_DIR/winegame"
    echo "Enlace creado: $BIN_DIR/winegame -> $DIR/winegame"
    if [[ -f $DIR/winegame-tui ]]; then
        ln -sfn "$DIR/winegame-tui" "$BIN_DIR/winegame-tui"
        echo "Enlace creado: $BIN_DIR/winegame-tui -> $DIR/winegame-tui"
    fi
else
    if [[ $EUID -ne 0 && ! -w $BIN_DIR ]]; then
        echo "Instalando enlaces en $BIN_DIR (pide sudo)..."
    fi
    as_root mkdir -p "$BIN_DIR"
    as_root ln -sfn "$DIR/winegame" "$BIN_DIR/winegame"
    echo "Enlace creado: $BIN_DIR/winegame -> $DIR/winegame"
    if [[ -f $DIR/winegame-tui ]]; then
        as_root ln -sfn "$DIR/winegame-tui" "$BIN_DIR/winegame-tui"
        echo "Enlace creado: $BIN_DIR/winegame-tui -> $DIR/winegame-tui"
    fi
fi

# Limpiar enlaces antiguos en ~/.local/bin si apuntaban a este mismo repo.
OLD_BIN="$HOME/.local/bin"
if [[ $OLD_BIN != "$BIN_DIR" ]]; then
    for name in winegame winegame-tui; do
        if [[ -L $OLD_BIN/$name && "$(readlink -f -- "$OLD_BIN/$name" 2>/dev/null || true)" == "$(readlink -f -- "$DIR/$name" 2>/dev/null || true)" ]]; then
            rm -f -- "$OLD_BIN/$name" && echo "Enlace antiguo eliminado: $OLD_BIN/$name"
        fi
    done
fi

case ":$PATH:" in
    *":$BIN_DIR:"*) ;;
    *)
        echo
        echo "Aviso: $BIN_DIR no está en tu PATH."
        echo "Agregalo a tu ~/.bashrc (o ~/.zshrc) y reiniciá la terminal:"
        echo "  export PATH=\"$BIN_DIR:\$PATH\""
        ;;
esac

if [[ -f $DEFAULTS ]]; then
    echo "Ya existe $DEFAULTS, no lo toco."
else
    wine_bin=""
    if command -v wine >/dev/null 2>&1; then
        wine_bin=$(command -v wine)
    fi
    if [[ -z $wine_bin ]]; then
        wine_bin=$(compgen -G "$CONF_DIR/wine/*/bin/wine" | sort | tail -n1 || true)
    fi
    i386=""
    for d in "$HOME/.local/lib32/wine/usr/lib/i386-linux-gnu" \
             "/usr/lib/i386-linux-gnu"; do
        if [[ -e $d/libfreetype.so.6 ]]; then
            i386=$d
            break
        fi
    done
    printf 'WINE_DEFAULT=%q\nI386_LIBS=%q\n' "$wine_bin" "$i386" > "$DEFAULTS"
    echo "Configuración inicial: $DEFAULTS"
    echo "  WINE_DEFAULT=${wine_bin:-(ninguno, autodetectar)}"
    echo "  I386_LIBS=${i386:-(ninguno)}"
fi

echo
echo "Listo. Probá:"
echo "  winegame help"
echo "  winegame doctor                # diagnóstico completo"
echo "  winegame deps                  # revisar librerías de 32 bits"
echo "  winegame wine fetch ge --use   # si no tenés un Wine moderno"
echo "  winegame                       # abrir la TUI"
echo "  eval \"\$(winegame completions bash)\"   # autocompletado (bash)"
