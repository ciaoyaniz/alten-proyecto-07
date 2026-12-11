#!/usr/bin/env bash
set -uo pipefail

cd "$(dirname "$0")/.."
FALLOS=0
comprobar() {
  local nombre="$1"
  shift
  if "$@" > /dev/null 2>&1; then
    echo "OK     $nombre"
  else
    echo "FALLO  $nombre"
    FALLOS=$((FALLOS + 1))
  fi
}

id_de() {
  docker compose ps -q "$1"
}

salud() {
  docker inspect --format '{{.State.Health.Status}}' "$(id_de "$1")"
}

codigo() {
  curl -sk -o /dev/null -w '%{http_code}' --resolve "inventario.lab:$1:127.0.0.1" "$2"
}

comprobar "ufw activo" grep -q '^ENABLED=yes' /etc/ufw/ufw.conf
comprobar "proxy en marcha" test "$(docker inspect --format '{{.State.Status}}' "$(id_de proxy)")" = "running"
comprobar "app healthy" test "$(salud app)" = "healthy"
comprobar "db healthy" test "$(salud db)" = "healthy"
comprobar "app corre con el UID 10001 y no como root" test "$(docker compose exec -T app id -u)" = "10001"
comprobar "app usa la imagen de ghcr.io" sh -c "docker inspect --format '{{.Config.Image}}' $(id_de app) | grep -q '^ghcr.io/'"
comprobar "app no publica puertos" test -z "$(docker port "$(id_de app)")"
comprobar "db no publica puertos" test -z "$(docker port "$(id_de db)")"
comprobar "la VM no escucha en el 5432 ni en el 8000" sh -c "! ss -tln | grep -Eq ':(5432|8000) '"
comprobar "red backend interna" test "$(docker network inspect --format '{{.Internal}}' inventario_backend)" = "true"
comprobar "volumen pgdata creado" docker volume inspect inventario_pgdata
comprobar "el 80 redirige con un 301" test "$(codigo 80 http://inventario.lab/)" = "301"
comprobar "el 443 responde 200" test "$(codigo 443 https://inventario.lab/)" = "200"
comprobar "la página enseña el entorno produccion" sh -c "curl -sk --resolve inventario.lab:443:127.0.0.1 https://inventario.lab/ | grep -q '<strong>produccion</strong>'"
comprobar "timer del actualizador activo" systemctl is-active --quiet inventario-actualizar.timer
comprobar ".env solo legible por mí" test "$(stat -c '%a' .env)" = "600"

if [ "$FALLOS" -eq 0 ]; then
  echo "Servidor vm-ubu-web correcto"
else
  echo "$FALLOS comprobaciones han fallado"
  exit 1
fi

# Opciones configuradas:
# ----------------------
# set -uo pipefail sin -e -> el script sigue tras un fallo para listarlos todos
# comprobar() -> imprime OK o FALLO y cuenta los fallos
# grep de ENABLED=yes en ufw.conf -> no depende del idioma de ufw status ni pide sudo
# State.Health.Status -> el resultado del healthcheck del Compose, no solo que el contenedor exista
# exec -T app id -u -> el UID con el que corre de verdad gunicorn
# docker port vacío -> el contenedor no tiene ningún puerto publicado en la VM
# ss -tln -> en la VM no escucha nada en los puertos de PostgreSQL ni de gunicorn
# Internal true -> la red backend no tiene salida
# curl --resolve -> pide inventario.lab a 127.0.0.1 sin tocar el archivo hosts de la VM
# -k -> acepta el certificado autofirmado
# stat -c '%a' .env -> permiso 600: solo mi usuario lee las contraseñas
