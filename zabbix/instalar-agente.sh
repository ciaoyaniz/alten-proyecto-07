#!/usr/bin/env bash
# Instala Zabbix Agent 2 (rama 7.4) en vm-ubu-web y el temporizador que escribe el estado del inventario.
# Uso: sudo bash instalar-agente.sh   (desde la carpeta donde está estado-web.sh)
set -euo pipefail
[ "$(id -u)" -eq 0 ] || { echo "Lánzalo con sudo"; exit 1; }
USUARIO=${SUDO_USER:?Lánzalo con sudo desde tu usuario}
AQUI=$(cd "$(dirname "$0")" && pwd)

if ! dpkg -s zabbix-agent2 >/dev/null 2>&1; then
  deb=$(mktemp --suffix=.deb)
  wget -qO "$deb" https://repo.zabbix.com/zabbix/7.4/release/ubuntu/pool/main/z/zabbix-release/zabbix-release_latest_7.4+ubuntu24.04_all.deb
  dpkg -i "$deb"
  rm -f "$deb"
  apt-get update -qq
  DEBIAN_FRONTEND=noninteractive apt-get install -y -qq zabbix-agent2
fi
command -v jq >/dev/null || DEBIAN_FRONTEND=noninteractive apt-get install -y -qq jq

sed -i -E 's|^Server=.*|Server=192.168.60.62|; s|^Hostname=.*|Hostname=vm-ubu-web|; s|^ServerActive=|# ServerActive=|' /etc/zabbix/zabbix_agent2.conf
ufw allow from 192.168.60.62 to any port 10050 proto tcp comment 'Zabbix desde vm-ubu-zbx'

install -m 755 "$AQUI/estado-web.sh" /usr/local/bin/estado-web.sh
cat > /etc/systemd/system/lab-web.service <<FIN
[Unit]
Description=Estado del inventario para Zabbix
After=docker.service

[Service]
Type=oneshot
User=$USUARIO
StateDirectory=lab-web
StateDirectoryMode=0755
ExecStart=/usr/local/bin/estado-web.sh
TimeoutStartSec=50
FIN
cat > /etc/systemd/system/lab-web.timer <<'FIN'
[Unit]
Description=Estado del inventario cada minuto

[Timer]
OnBootSec=1min
OnUnitActiveSec=1min
AccuracySec=5s

[Install]
WantedBy=timers.target
FIN
systemctl daemon-reload
systemctl enable --now lab-web.timer
systemctl start lab-web.service
systemctl enable zabbix-agent2
systemctl restart zabbix-agent2

echo "agente: $(systemctl is-active zabbix-agent2)  temporizador: $(systemctl is-active lab-web.timer)"
zabbix_agent2 -V | head -1
runuser -u zabbix -- cat /var/lib/lab-web/estado.json
echo "INSTALACION TERMINADA"

# Opciones configuradas:
# ----------------------
# Server=192.168.60.62 -> el agente solo acepta al servidor de Zabbix
# ServerActive comentado -> solo comprobaciones pasivas
# ufw allow from 192.168.60.62 -> el 10050 no se abre a nadie más; el resto del cortafuegos del PASO 5 no cambia
# User=$USUARIO -> docker lo lanza mi usuario y el usuario zabbix no entra en el grupo docker, que equivale a root
# StateDirectory=lab-web -> systemd crea /var/lib/lab-web
# OnUnitActiveSec=1min -> el estado se refresca cada minuto
