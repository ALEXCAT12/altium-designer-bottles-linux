# SPDX-License-Identifier: GPL-3.0-only
#!/usr/bin/env bash
# Lanza Altium Designer 26 en la botella "Altium" de Bottles con la
# configuración verificada. Copiar a ~/AltiumExperiment/launch-altium.sh
# y darle permiso de ejecución (chmod +x).
set -euo pipefail

APP=com.usebottles.bottles
BOTTLE=Altium
DATA="$HOME/.var/app/$APP/data/bottles"
CFG="$DATA/bottles/$BOTTLE/bottle.yml"
PREFIX="$DATA/bottles/$BOTTLE"

[ -f "$CFG" ] || { echo "No existe la botella '$BOTTLE'" >&2; exit 1; }

if pgrep -f 'Altium/AD26/X2.EXE' >/dev/null 2>&1; then
    echo "Altium Designer ya está en ejecución."
    exit 0
fi

# Un segundo wineserver sobre el mismo prefix corrompe el registry.
pids=$(grep -lzxF "WINEPREFIX=$PREFIX" /proc/[0-9]*/environ 2>/dev/null \
    | sed 's|^/proc/||; s|/environ$||' || true)
if [ -n "$pids" ]; then
    echo "Limpiando procesos residuales de la botella..."
    for p in $pids; do kill -TERM "$p" 2>/dev/null || true; done
    sleep 2
    pids=$(grep -lzxF "WINEPREFIX=$PREFIX" /proc/[0-9]*/environ 2>/dev/null \
        | sed 's|^/proc/||; s|/environ$||' || true)
    for p in $pids; do kill -KILL "$p" 2>/dev/null || true; done
fi

# Repara la configuración crítica si se cambió desde la GUI de Bottles.
runner=$(sed -n 's/^Runner: //p' "$CFG")
[ "$runner" = "kron4ek-11.22-staging" ] || \
    flatpak run --command=bottles-cli "$APP" edit -b "$BOTTLE" --runner kron4ek-11.22-staging >/dev/null 2>&1

grep -q '^    WINEDLLOVERRIDES: mscoree=b$' "$CFG" || \
    flatpak run --command=bottles-cli "$APP" edit -b "$BOTTLE" --env-var 'WINEDLLOVERRIDES=mscoree=b' >/dev/null 2>&1

grep -q '^    DOTNET_ROOT: ' "$CFG" || \
    flatpak run --command=bottles-cli "$APP" edit -b "$BOTTLE" --env-var 'DOTNET_ROOT=C:\Program Files\Altium\AD26\System\DotNet\Runtime' >/dev/null 2>&1

echo "Arrancando Altium Designer..."
exec flatpak run --command=bottles-cli "$APP" run -b "$BOTTLE" -p 'Altium Designer'
