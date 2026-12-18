#!/usr/bin/env bash
# Instalador local de winegame: crea el enlace en ~/.local/bin y la
# configuración inicial si no existe.
set -euo pipefail

DIR=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
BIN_DIR="$HOME/.local/bin"
CONF_DIR="${WINEGAME_HOME:-${XDG_DATA_HOME:-$HOME/.local/share}/winegame}"
DEFAULTS="$CONF_DIR/defaults.conf"

mkdir -p "$BIN_DIR" "$CONF_DIR"

# Enlace (no copia): editar el script del repo afecta al comando al instante.
ln -sfn "$DIR/winegame" "$BIN_DIR/winegame"
echo "Enlace creado: $BIN_DIR/winegame -> $DIR/winegame"
if [[ -f $DIR/winegame-tui ]]; then
    ln -sfn "$DIR/winegame-tui" "$BIN_DIR/winegame-tui"
    echo "Enlace creado: $BIN_DIR/winegame-tui -> $DIR/winegame-tui"
fi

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
echo "  winegame deps                  # revisar librerías de 32 bits"
echo "  winegame wine fetch ge --use   # si no tenés un Wine moderno"
