#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")/.."
APP_IMAGE=$(grep '^APP_IMAGE=' .env | cut -d= -f2-)

docker compose pull --quiet app
NUEVA=$(docker image inspect --format '{{.Id}}' "$APP_IMAGE")
CONTENEDOR=$(docker compose ps -q app)
ACTUAL=$(docker inspect --format '{{.Image}}' "$CONTENEDOR" 2>/dev/null || echo "ninguna")

if [ "$NUEVA" = "$ACTUAL" ]; then
  echo "Sin cambios: app ya usa ${NUEVA:7:12}"
  exit 0
fi

echo "Imagen nueva ${NUEVA:7:12} (antes ${ACTUAL:7:12}): recreo app"
docker compose up -d --no-deps app
docker image prune -f > /dev/null
echo "app actualizada a la versión $(docker inspect --format '{{range .Config.Env}}{{println .}}{{end}}' "$APP_IMAGE" | grep '^APP_VERSION=' | cut -c13-19)"

# Opciones configuradas:
# ----------------------
# cd a la carpeta del proyecto -> docker compose lee ahí el docker-compose.yml y el .env
# grep de APP_IMAGE en el .env -> el script usa la misma imagen que Compose
# pull --quiet app -> descarga solo la imagen de app si en ghcr.io hay otra con la etiqueta main
# .Id de la imagen frente a .Image del contenedor -> si son iguales no hay nada que desplegar
# || echo "ninguna" -> si app no está creado lo trata como una imagen distinta y lo crea
# ${NUEVA:7:12} -> 12 caracteres del identificador sin el prefijo sha256:
# up -d --no-deps app -> recrea solo app; proxy y db no se tocan
# image prune -f -> borra la imagen anterior, que ya no tiene etiqueta
# APP_VERSION de la imagen -> el commit que construyó la CI, cortado a 7 caracteres
