# PASO 5: Configurar el cortafuegos

Este paso lo hago en `vm-ubu-web`, desde `~/alten-proyecto-07`, y las pruebas desde fuera en el PC.

La consigna pide que el cortafuegos solo deje pasar el tráfico estrictamente necesario. En este servidor eso es el `80` y el `443` de Nginx para cualquiera y el `22` de SSH solo para mi PC, porque es el único equipo desde el que administro la VM. La salida la dejo abierta porque la VM necesita llegar a los repositorios de Ubuntu, a Docker Hub y a `ghcr.io`.

## Docker y ufw

> [!info] Cómo se cruzan Docker y ufw
> **ufw** es la forma sencilla de manejar el cortafuegos del núcleo en Ubuntu, y sus reglas van en la cadena `INPUT`. Por esa cadena pasa el tráfico dirigido a la propia VM. Docker escribe sus propias reglas de iptables: cuando publico un puerto, el tráfico que llega a ese puerto se redirige al contenedor en la tabla `nat` y pasa por la cadena `FORWARD`, no por `INPUT`. Por eso ufw no ve el tráfico de los puertos publicados por Docker y no lo puede bloquear. La consecuencia es que la aplicación y la base de datos no quedan protegidas por ufw sino porque no publican ningún puerto, y ufw protege lo que sí escucha en la propia VM: SSH.

Abro igualmente el `80` y el `443` en ufw. No cambian lo que hace Docker, pero así las reglas de ufw dicen exactamente qué ofrece este servidor y siguen siendo correctas si algún día Nginx deja de estar en un contenedor.

## Activar ufw

Pongo primero la regla de SSH y después activo el cortafuegos, porque si lo activara al revés perdería la conexión de VS Code en ese mismo momento:

```bash
sudo ufw default deny incoming
# Todo lo que entra se rechaza salvo lo que permitan las reglas
sudo ufw default allow outgoing
# La VM puede salir a Internet para apt, Docker Hub y ghcr.io
sudo ufw allow from 192.168.60.1 to any port 22 proto tcp comment 'SSH solo desde el PC'
# SSH solo desde la IP de mi PC en VMnet1
sudo ufw allow 80/tcp comment 'HTTP de Nginx'
# El 80 para cualquiera porque solo redirige al 443
sudo ufw allow 443/tcp comment 'HTTPS de Nginx'
# El 443 para cualquiera porque es la aplicación
sudo ufw --force enable
# Activa ufw sin preguntar y lo deja activo en cada arranque
sudo ufw status verbose
# Tienen que salir las tres reglas y la política deny (incoming) y allow (outgoing)
```

Uso `--force` porque `ufw enable` pregunta si quiero seguir aunque pueda cortar las conexiones SSH, y la regla del `22` ya la tengo puesta. Las reglas valen también para IPv6 porque Ubuntu activa IPv6 en ufw por defecto.

## Lo que escucha la VM

Compruebo qué puertos están abiertos en la propia VM:

```bash
ss -tln
# En 0.0.0.0 solo tienen que salir el 22, el 80 y el 443; el 53 en 127.0.0.53 y 127.0.0.54 es el DNS local de Ubuntu
docker compose ps --format '{{.Service}}: {{.Ports}}'
# Solo proxy tiene puertos; app y db salen vacíos
```

No sale ni el `5432` ni el `8000` porque PostgreSQL y gunicorn solo escuchan dentro de sus redes de Docker.

## Probar desde el PC

Este apartado es en el PC. Pruebo cada puerto desde PowerShell, porque así veo lo que vería cualquier equipo de la red:

```powershell
Test-NetConnection 192.168.60.72 -Port 443 -InformationLevel Quiet
# Tiene que responder True: HTTPS de Nginx
Test-NetConnection 192.168.60.72 -Port 80 -InformationLevel Quiet
# Tiene que responder True: HTTP de Nginx para la redirección
Test-NetConnection 192.168.60.72 -Port 22 -InformationLevel Quiet
# Tiene que responder True: SSH desde mi PC
Test-NetConnection 192.168.60.72 -Port 5432 -InformationLevel Quiet
# Tiene que responder False: PostgreSQL no se ve desde fuera
Test-NetConnection 192.168.60.72 -Port 8000 -InformationLevel Quiet
# Tiene que responder False: la aplicación no se ve sin pasar por Nginx
```

Los dos últimos tardan unos segundos y antes del `False` enseñan la línea `ADVERTENCIA: TCP connect to (192.168.60.72 : 5432) failed`, o la del `8000`. No es un error del comando: es justo lo que quiero ver, porque desde fuera nadie puede abrir una conexión a PostgreSQL ni a gunicorn.

## Reiniciar la VM

Reinicio la VM con `sudo reboot` para comprobar que todo vuelve solo y que los datos siguen. Cuando reconecto VS Code compruebo:

```bash
sudo ufw status
# Tiene que salir el estado activo con las tres reglas
docker compose ps
# Tienen que salir proxy, app y db en marcha, y app y db con (healthy)
docker compose exec db psql -U inventario_admin -d inventario -c "SELECT nombre FROM equipos"
# Tiene que seguir saliendo prueba-volumen: los datos han sobrevivido al reinicio
```

Los contenedores vuelven solos porque Docker arranca con la VM y los tres servicios tienen `restart: unless-stopped`. Ya he visto que los datos sobreviven a un reinicio, así que borro la fila de prueba:

```bash
docker compose exec db psql -U inventario_admin -d inventario -c "DELETE FROM equipos WHERE nombre = 'prueba-volumen'"
# Tiene que responder DELETE 1
```

Siguiente: [PASO 6: Subir el repositorio](06-subir-repositorio.md)
