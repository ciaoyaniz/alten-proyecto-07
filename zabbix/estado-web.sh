#!/usr/bin/env bash
# Escribe en JSON el estado de los contenedores del inventario y del actualizador para que lo lea Zabbix.
# Lo lanza cada minuto lab-web.timer con mi usuario, que está en el grupo docker.
set -uo pipefail
DESTINO=/var/lib/lab-web/estado.json

estado() {
  docker inspect -f '{{if .State.Health}}{{.State.Health.Status}}{{else}}{{.State.Status}}{{end}}' "inventario-$1-1" 2>/dev/null || echo "no existe"
}
bien() {
  case "$1" in healthy|running) echo 1 ;; *) echo 0 ;; esac
}

proxy=$(estado proxy)
app=$(estado app)
db=$(estado db)
version=$(docker inspect -f '{{range .Config.Env}}{{println .}}{{end}}' inventario-app-1 2>/dev/null | sed -n 's/^APP_VERSION=//p' | cut -c1-7)
actualizador=$(systemctl show -p Result --value inventario-actualizar.service)

jq -n \
  --argjson epoch "$(date +%s)" \
  --arg proxy "$proxy" --arg app "$app" --arg db "$db" \
  --argjson proxy_ok "$(bien "$proxy")" --argjson app_ok "$(bien "$app")" --argjson db_ok "$(bien "$db")" \
  --arg version "${version:-desconocida}" --arg actualizador "$actualizador" \
  '{epoch: $epoch, proxy: $proxy, app: $app, db: $db, proxy_ok: $proxy_ok, app_ok: $app_ok, db_ok: $db_ok, version: $version, actualizador: $actualizador}' \
  > "$DESTINO.tmp" && mv "$DESTINO.tmp" "$DESTINO"

# Opciones configuradas:
# ----------------------
# inventario-<servicio>-1 -> nombres que pone Docker Compose al proyecto inventario
# .State.Health si existe -> app y db tienen healthcheck; proxy no, y de él vale con running
# APP_VERSION cortado a 7 -> el mismo commit que enseña la página
# Result del actualizador -> success si la última ejecución acabó bien
# .tmp y mv -> Zabbix nunca lee el archivo a medio escribir
