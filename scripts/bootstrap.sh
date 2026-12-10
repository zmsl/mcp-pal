#!/usr/bin/env bash
# Headless Lua 5.1 toolchain in .lua/ (git-ignored): hererocks, luarocks, busted, luacheck, plus Pillow for art/.
# Pattern from the Hekili Forever bootstrap.
set -euo pipefail
cd "$(dirname "$0")/.."
ENV_DIR=.lua
PILLOW_PIN=11.0.0

if [ ! -x "$ENV_DIR/bin/luarocks" ]; then
    PY=$(command -v python3 || command -v python)
    "$PY" -m venv "$ENV_DIR/venv"
    "$ENV_DIR/venv/bin/pip" install --quiet hererocks==0.25.1
    "$ENV_DIR/venv/bin/hererocks" "$ENV_DIR" --lua 5.1 --luarocks 3.8.0 --no-readline
fi

install_rock() {
    "$ENV_DIR/bin/luarocks" show "$1" >/dev/null 2>&1 || "$ENV_DIR/bin/luarocks" install "$1" "$2"
}
install_rock busted 2.2.0-1
install_rock luacheck 1.2.0-1

if [ "$("$ENV_DIR/venv/bin/python" -c 'import PIL; print(PIL.__version__)' 2>/dev/null || true)" != "$PILLOW_PIN" ]; then
    "$ENV_DIR/venv/bin/pip" install --quiet "pillow==$PILLOW_PIN"
fi
"$ENV_DIR/venv/bin/python" -c 'import PIL'
echo "bootstrap: Lua toolchain and Pillow $PILLOW_PIN ready in $ENV_DIR/"
