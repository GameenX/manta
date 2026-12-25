#!/bin/bash
# Captura cada pantalla con datos de ejemplo. Uso: ./capturas.sh <id del simulador> <Manta.app> <carpeta>
set -euo pipefail
sim=$1 app=$2 dest=$3
mkdir -p "$dest"
xcrun simctl bootstatus "$sim" -b
xcrun simctl install "$sim" "$app"

captura() { # nombre demo [sección] [hoja]
  SIMCTL_CHILD_MANTA_DEMO=$2 SIMCTL_CHILD_MANTA_SECCION="${3:-}" SIMCTL_CHILD_MANTA_HOJA="${4:-}" \
    xcrun simctl launch --terminate-running-process "$sim" com.gameenx.manta
  sleep "${ESPERA:-6}"
  xcrun simctl io "$sim" screenshot "$dest/$1.png"
}

ESPERA=20 captura 00-calentar espera
rm "$dest/00-calentar.png"
captura 01-nueva nueva
captura 02-espera espera
captura 03-sin-inicio sinInicio
captura 04-durmiendo durmiendo
captura 05-pausa pausa
captura 06-sin-fin sinFin
captura 07-hecha hecha
captura 08-noches hecha Noches
captura 09-automatico espera Automático
captura 10-parar durmiendo "" parar
captura 11-corregir hecha "" corregir
captura 12-atajos espera "" atajos
captura 13-noche espera "" noche
# Con la app detrás, la Live Activity aparece en la Isla Dinámica.
captura 14-vivo vivo
xcrun simctl launch "$sim" com.apple.Preferences
sleep 6
xcrun simctl io "$sim" screenshot "$dest/15-isla.png"
