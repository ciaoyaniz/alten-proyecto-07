# Proyecto 07: Despliegue continuo de una aplicación en contenedores

Una aplicación web mínima en Flask conectada a PostgreSQL, en contenedores aislados detrás de un proxy inverso Nginx con HTTPS. Su despliegue está automatizado desde GitHub con ramas protegidas, Pull Requests revisadas y GitHub Actions, y el servidor se actualiza solo cada vez que se integra un cambio en `main`. Forma parte del curso de ASIR de ALTEN y está montado en VMware Workstation sobre la red solo anfitrión `192.168.60.0/24`.

![Arquitectura del proyecto 07](img/arquitectura.svg)

## Máquinas y servicios

| Elemento | Dirección | Función |
|---|---|---|
| `vm-ubu-web` | `192.168.60.72` | Ubuntu Server con Docker, `ufw` y los contenedores `proxy`, `app` y `db` |
| GitHub Actions | `github.com` | Pasa las pruebas en cada Pull Request y publica la imagen en cada merge a `main` |
| GitHub Container Registry | `ghcr.io` | Guarda la imagen de la aplicación que descarga `vm-ubu-web` |

La aplicación se abre en https://inventario.lab desde el PC.

## Pasos

0. [Enunciado](docs/00-enunciado.md)
1. [Preparar el servidor](docs/01-preparar-servidor.md)
2. [Instalar Docker](docs/02-instalar-docker.md)
3. [Crear la aplicación](docs/03-crear-aplicacion.md)
4. [Configurar el proxy](docs/04-configurar-proxy.md)
5. [Configurar el cortafuegos](docs/05-configurar-cortafuegos.md)
6. [Subir el repositorio](docs/06-subir-repositorio.md)
7. [Proteger las ramas](docs/07-proteger-ramas.md)
8. [Automatizar el despliegue](docs/08-automatizar-despliegue.md)
9. [Probar el flujo](docs/09-probar-flujo.md)
10. [Vigilar con Zabbix](docs/10-vigilar-zabbix.md)
11. [Comprobar el proyecto](docs/11-comprobar-proyecto.md)

## Qué hay en el repositorio

| Carpeta | Contenido |
|---|---|
| `docs/` | El enunciado y un documento por paso |
| `img/` | Los diagramas |
| El resto | Los archivos de la solución, explicados en las tablas siguientes |

Este repositorio es la carpeta `solucion` de mi PC. Su raíz es la aplicación porque así lo pide la consigna para que funcionen los workflows de `.github/workflows/`.

## Antes de montarlo


| Marcador | Qué va |
|---|---|
| `MI-USUARIO-GITHUB` | Mi usuario de GitHub, en minúsculas (`mi-usuario-github`) en el `.env` porque `ghcr.io` no admite mayúsculas |
| `MI-REVISOR-GITHUB` | La segunda cuenta que aprueba las Pull Requests a `main` |
| `MI-CLAVE-PG-ADMIN` y `MI-CLAVE-PG-APP` | Las contraseñas de los dos usuarios de PostgreSQL en el `.env` |

El `.env` no está en el repositorio porque lo deja fuera el [.gitignore](.gitignore), como pide la consigna. Sus variables están explicadas en el [PASO 3](docs/03-crear-aplicacion.md).

## Qué hay en la solución

| Archivo | Qué es | Dónde va | Paso |
|---|---|---|---|
| `scripts/install-docker.sh` | Instala Docker Engine 29.10.1 y Compose 5.8.0 desde el repositorio oficial | `~/alten-proyecto-07/scripts/` | 2 |
| `app/app.py` | Aplicación Flask del inventario: lee `APP_ENTORNO` y consulta PostgreSQL | `~/alten-proyecto-07/app/` | 3 |
| `app/requirements.txt` | Flask 3.1.2, gunicorn 23.0.0 y psycopg 3.2.10 | `~/alten-proyecto-07/app/` | 3 |
| `app/Dockerfile` | Imagen de la aplicación sobre `python:3.13-slim` con el usuario `10001` | `~/alten-proyecto-07/app/` | 3 |
| `app/.dockerignore` | Deja las pruebas fuera de la imagen | `~/alten-proyecto-07/app/` | 3 |
| `app/test_app.py` | Tres pruebas de `pytest` sin base de datos | Solo en el repositorio, para la CI | 6 |
| `app/requirements-dev.txt` | pytest 8.4.2 y ruff 0.13.0 para la CI | Solo en el repositorio, para la CI | 6 |
| `db/01-inventario.sh` | Crea el usuario `inventario_app` y la tabla `equipos` en el primer arranque | `~/alten-proyecto-07/db/` | 3 |
| `docker-compose.yml` | Servicios `proxy`, `app` y `db`, redes `frontend` y `backend` y volumen `pgdata` | `~/alten-proyecto-07/` | 3 |
| `.env` | Imagen de la aplicación, entorno y contraseñas de PostgreSQL, con `chmod 600` | `~/alten-proyecto-07/` (fuera de Git) | 3 |
| `scripts/crear-certificado.sh` | Crea el certificado autofirmado de `inventario.lab` | `~/alten-proyecto-07/scripts/` | 4 |
| `nginx/inventario.conf` | Proxy inverso: redirección del `80` al `443` y reenvío a `app:8000` | `~/alten-proyecto-07/nginx/` | 4 |
| `.gitignore` | Deja fuera de Git el `.env`, los certificados y las cachés | Raíz del repositorio | 6 |
| `.github/workflows/ci.yml` | CI: `ruff`, `pytest` y construcción de la imagen en cada Pull Request | Raíz del repositorio | 6 |
| `.github/workflows/cd.yml` | CD: publica la imagen en `ghcr.io` en cada `push` a `main` | Raíz del repositorio | 6 |
| `despliegue/actualizar.sh` | Descarga la imagen `main` y recrea `app` si ha cambiado | `~/alten-proyecto-07/despliegue/` | 8 |
| `despliegue/inventario-actualizar.service` | Servicio que lanza `actualizar.sh` con mi usuario | `/etc/systemd/system/` | 8 |
| `despliegue/inventario-actualizar.timer` | Lanza el servicio cada dos minutos | `/etc/systemd/system/` | 8 |
| `zabbix/estado-web.sh` | Escribe en JSON el estado de los contenedores y del actualizador para Zabbix | `~/alten-proyecto-07/zabbix/` (el instalador lo copia a `/usr/local/bin/`) | 10 |
| `zabbix/instalar-agente.sh` | Instala Zabbix Agent 2, abre el `10050` a `vm-ubu-zbx` y crea `lab-web.timer` | `~/alten-proyecto-07/zabbix/` | 10 |
| `zabbix/alta-zabbix.ps1` | Da de alta `vm-ubu-web` en Zabbix con su API | Se lanza desde el PC | 10 |
| `scripts/comprobar.sh` | Comprobación final del servidor | `~/alten-proyecto-07/scripts/` | 11 |

La carpeta `certs/` no está en la solución porque la crea `crear-certificado.sh` en la VM y la clave privada no sale de ahí.

### Archivos del sistema

| Archivo | Qué es | Dónde va | Paso |
|---|---|---|---|
| `sistema/50-cloud-init.yaml` | Netplan de `vm-ubu-web` que genera el instalador, de referencia | `/etc/netplan/` (lo escribe el instalador) | 1 |
| `sistema/config` | Bloque `Host vm-ubu-web` para el `config` de SSH del PC | `C:\Users\ciaoyaniz\.ssh\` del PC | 1 |

## Datos del laboratorio

| Elemento | Valor |
|---|---|
| VM | `vm-ubu-web`, `192.168.60.72`, 2 GB RAM, 2 vCPU, 25 GB |
| Contenedores | `proxy` (`nginx:1.30.8-alpine`), `app` (imagen de `ghcr.io`) y `db` (`postgres:18.6`) |
| Acceso | https://inventario.lab desde el PC, con `192.168.60.72 inventario.lab` en el archivo `hosts` |
| Base de datos | `inventario`, administrador `inventario_admin` y usuario de la aplicación `inventario_app` |
| Repositorio | `alten-proyecto-07` público, ramas `main`, `develop` y `feature/*` |
| Imagen | `ghcr.io/mi-usuario-github/alten-proyecto-07` con las etiquetas `main` y `sha-` |
| Cortafuegos | `22` solo desde `192.168.60.1`, `80` y `443` abiertos, `10050` solo desde `192.168.60.62`, el resto cerrado |
| Zabbix | Host `vm-ubu-web` en el grupo `Despliegue continuo` y dashboard `LAB P7 · Despliegue continuo` |

## Cómo se usa

1. Los pasos van en el orden de los documentos de [docs/](docs/). En la VM todos los comandos se lanzan desde `~/alten-proyecto-07` y en el PC desde la carpeta `solucion`.
2. Los scripts se lanzan con `bash scripts/<script>.sh` porque el permiso de ejecución no viaja al copiarlos.
3. Antes de arrancar nada sustituyo en el `.env` `mi-usuario-github` por mi usuario de GitHub en minúsculas y `MI-CLAVE-PG-ADMIN` y `MI-CLAVE-PG-APP` por mis contraseñas.
4. Para recrear la base de datos desde cero: `docker compose down -v` y `docker compose up -d`, que vuelve a lanzar `01-inventario.sh`.
5. Para volver a una versión anterior: cambio la etiqueta `main` de `APP_IMAGE` en el `.env` por la etiqueta `sha-` buena y lanzo `sudo systemctl start inventario-actualizar.service`.
6. La comprobación final se lanza con `bash scripts/comprobar.sh` y tiene que acabar con "Servidor vm-ubu-web correcto".
