# PASO 2: Instalar Docker

Todo este paso lo hago en `vm-ubu-web`, en la terminal de VS Code y desde `~/alten-proyecto-07`.

## Instalar Docker Engine

Instalo **Docker Engine** desde el repositorio oficial de Docker y no desde el paquete `docker.io` de Ubuntu, porque el de Ubuntu va por detrás de la versión que publica Docker. Fijo Docker 29.10.1 y el plugin de Compose 5.8.0, las mismas versiones que usé en el proyecto 06, para que el servidor se pueda repetir con lo mismo. Copio [install-docker.sh](../scripts/install-docker.sh) a `~/alten-proyecto-07/scripts/` y lo lanzo:

```bash
bash scripts/install-docker.sh
# Instala Docker 29.10.1 y Compose 5.8.0 desde el repositorio oficial y tiene que acabar con "Docker instalado"
```

El script deja los paquetes de Docker retenidos con `apt-mark hold`. Así un `apt full-upgrade` no me cambia la versión del motor sin que yo lo decida, y si algún día lo subo lo hago a propósito.

## Usar Docker sin sudo

> [!info] Cómo se habla con Docker
> Docker tiene un **daemon** (`dockerd`) que corre como root y gestiona los contenedores, las redes y los volúmenes. El comando `docker` no hace nada por sí solo: le manda los comandos al daemon por un socket de Unix, `/var/run/docker.sock`. Ese socket pertenece al grupo `docker`, así que solo entran root y los usuarios de ese grupo. Estar en ese grupo equivale a ser root en la VM, y por eso solo meto a mi usuario. Como los grupos se cargan al iniciar sesión, la sesión que ya tengo abierta no se entera del cambio.

Añado mi usuario al grupo `docker`:

```bash
sudo usermod -aG docker ciaoyaniz
# -a añade el grupo sin quitar los otros y -G dice cuál
```

Necesito el grupo por dos motivos: para trabajar sin `sudo` y porque el actualizador del [PASO 8](08-automatizar-despliegue.md) corre con mi usuario y no como root. Antes de usar `docker` sin `sudo` reconecto VS Code a la VM con **Remote-SSH: Kill VS Code Server on Host...** y vuelvo a conectar. Abrir otra terminal no sirve porque todas dependen de la misma sesión SSH y todavía no conocen el grupo. Compruebo el grupo y lanzo el contenedor de prueba:

```bash
id -nG
# Tiene que salir docker entre los grupos
docker run --rm hello-world
# Tiene que imprimir "Hello from Docker!" sin usar sudo
systemctl is-enabled docker
# Tiene que responder enabled: Docker arranca solo con la VM
```

Que Docker arranque con la VM es lo que permite que los contenedores vuelvan solos después de un reinicio, porque en el Compose todos llevan `restart: unless-stopped`.

## Comprobar las versiones

Compruebo las versiones y las anoto para la documentación:

```bash
docker version --format 'Cliente {{.Client.Version}} · Servidor {{.Server.Version}}'
# Tiene que salir 29.10.1 en el cliente y en el servidor: el daemon contesta
docker compose version
# Tiene que salir Docker Compose version v5.8.0
```

`docker version` pregunta también al daemon, así que si el servicio no estuviera en marcha la parte del servidor daría un error.

| Herramienta | Versión | Cómo la compruebo |
|---|---|---|
| Docker Engine | 29.10.1 | `docker version` |
| Docker Compose | 5.8.0 | `docker compose version` |

Siguiente: [PASO 3: Crear la aplicación](03-crear-aplicacion.md)
