#!/usr/bin/env bash
set -euo pipefail

DOCKER_VERSION="29.10.1"
COMPOSE_VERSION="5.8.0"

echo "[1/3] Repositorio oficial de Docker"
sudo apt-get update
sudo apt-get install -y ca-certificates curl
sudo install -m 0755 -d /etc/apt/keyrings
sudo curl -fsSL https://download.docker.com/linux/ubuntu/gpg -o /etc/apt/keyrings/docker.asc
sudo chmod a+r /etc/apt/keyrings/docker.asc
. /etc/os-release
echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.asc] https://download.docker.com/linux/ubuntu ${UBUNTU_CODENAME} stable" | sudo tee /etc/apt/sources.list.d/docker.list > /dev/null
sudo apt-get update

echo "[2/3] Docker Engine y Compose en la versión fijada"
DOCKER_PKG=$(apt-cache madison docker-ce | awk -v v="$DOCKER_VERSION" '{s = $3; sub(/^[0-9]+:/, "", s)} !hecho && index(s, v "-") == 1 {print $3; hecho = 1}')
COMPOSE_PKG=$(apt-cache madison docker-compose-plugin | awk -v v="$COMPOSE_VERSION" '{s = $3; sub(/^[0-9]+:/, "", s)} !hecho && index(s, v "-") == 1 {print $3; hecho = 1}')
if [ -z "$DOCKER_PKG" ] || [ -z "$COMPOSE_PKG" ]; then
  echo "No encuentro Docker $DOCKER_VERSION o Compose $COMPOSE_VERSION en el repositorio" >&2
  exit 1
fi
sudo apt-get install -y "docker-ce=$DOCKER_PKG" "docker-ce-cli=$DOCKER_PKG" containerd.io docker-buildx-plugin "docker-compose-plugin=$COMPOSE_PKG"
sudo apt-mark hold docker-ce docker-ce-cli docker-compose-plugin

echo "[3/3] Compruebo con hello-world"
sudo systemctl enable --now docker
sudo docker run --rm hello-world
sudo docker --version
sudo docker compose version

echo "Docker instalado"

# Opciones configuradas:
# ----------------------
# DOCKER_VERSION y COMPOSE_VERSION -> versiones exactas y comprobadas en el repositorio de Docker
# apt-cache madison + awk -> quita la época (5:), busca el paquete con esa versión y lee toda la lista para que pipefail no corte el script
# exit 1 si no hay paquete -> prefiero parar a instalar otra versión sin avisar
# containerd.io y docker-buildx-plugin -> dependencias normales del repositorio oficial
# apt-mark hold -> full-upgrade no sube Docker sin que yo lo decida
# sudo docker run -> mi usuario todavía no está en el grupo docker
