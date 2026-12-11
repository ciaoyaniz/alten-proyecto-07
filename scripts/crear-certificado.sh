#!/usr/bin/env bash
set -euo pipefail

NOMBRE="inventario.lab"
IP="192.168.60.72"
CARPETA="certs"

mkdir -p "$CARPETA"
openssl req -x509 -newkey rsa:2048 -nodes -days 825 \
  -subj "/CN=$NOMBRE" \
  -addext "subjectAltName=DNS:$NOMBRE,IP:$IP" \
  -keyout "$CARPETA/inventario.key" \
  -out "$CARPETA/inventario.crt"
chmod 600 "$CARPETA/inventario.key"
chmod 644 "$CARPETA/inventario.crt"

openssl x509 -in "$CARPETA/inventario.crt" -noout -subject -ext subjectAltName -enddate
echo "Certificado creado"

# Opciones configuradas:
# ----------------------
# -x509 -> certificado autofirmado, sin CA
# -nodes -> la clave privada sin contraseña; Nginx arranca sin pedirla
# -days 825 -> el máximo que aceptan los navegadores para un certificado de servidor
# subjectAltName DNS e IP -> los navegadores solo miran el SAN y no el CN
# chmod 600 en la clave -> solo la leen ciaoyaniz y el root del contenedor de Nginx
# certs/ -> se queda en la VM y no se sube al repositorio
