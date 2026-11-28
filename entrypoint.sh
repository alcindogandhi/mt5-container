#!/bin/bash
set -euo pipefail

# --- posse do volume (montado como root) ---
chown wine:wine /home/wine /home/wine/.wine 2>/dev/null || true
# O bind mount de MQL5/ faz o runtime criar drive_c/, Program Files/ e
# MetaTrader 5/ como root num volume novo -> wineboot não consegue criar
# drive_c/windows ("could not load kernel32.dll"). Ajusta só os pais (sem -R).
for d in "${WINEPREFIX}/drive_c" "${WINEPREFIX}/drive_c/Program Files" "${MT5_DIR}"; do
    [ -d "$d" ] && chown wine:wine "$d" 2>/dev/null || true
done
mkdir -p /home/wine/.cache/winetricks
chown -R wine:wine /home/wine/.cache 2>/dev/null || true

# --- inicialização do WINEPREFIX (o volume esconde o que foi feito no build) ---
# Sentinela própria: se a init anterior foi interrompida, tenta de novo.
if [ ! -e "${WINEPREFIX}/.mt5-init-done" ]; then
    echo ">> Inicializando WINEPREFIX  (Wine $(wine --version))"
    gosu wine wineboot --init
    gosu wine wineserver -w
    echo ">> Instalando fontes (corefonts, tahoma) + font smoothing..."
    if gosu wine winetricks -q -f corefonts tahoma fontsmooth=rgb; then
        gosu wine wineserver -w
        gosu wine touch "${WINEPREFIX}/.mt5-init-done"
        echo ">> Prefixo pronto. Rode 'mt5-setup' para instalar o MetaTrader 5."
    else
        echo "!! winetricks falhou (rede?). O container sobe mesmo assim;"
        echo "!! rode manualmente:  docker compose exec mt5 gosu wine winetricks -q corefonts tahoma"
    fi
fi

exec gosu wine "$@"
