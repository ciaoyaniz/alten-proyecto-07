# Práctica: Despliegue continuo de una aplicación en contenedores

## 1. Contexto

Desplegar a mano tiene dos problemas: depende de que alguien se acuerde de cada paso y no deja rastro de qué versión está en producción ni de quién la aprobó. Un flujo DevOps resuelve las dos cosas. El código vive en un repositorio con ramas separadas para desarrollo y producción, nada llega a producción sin una revisión, y cada cambio aprobado se construye, se publica y se despliega solo.

Ese flujo solo sirve si el servidor de destino es seguro. La aplicación no debe correr como `root` dentro del contenedor, los datos de la base de datos tienen que sobrevivir a los reinicios, solo el proxy inverso puede verse desde fuera y el cortafuegos deja pasar únicamente lo imprescindible. Además, ninguna contraseña, token o clave puede acabar en el repositorio.

En esta práctica se construye una aplicación web mínima conectada a PostgreSQL, se empaqueta en contenedores aislados detrás de un proxy inverso Nginx y se automatiza su despliegue desde GitHub con ramas protegidas, Pull Requests y GitHub Actions. El proyecto final es el **servidor `vm-ubu-web`** sirviendo la aplicación por HTTPS y actualizándose solo cada vez que se integra un cambio en `main`.

## 2. Objetivos de aprendizaje

Al finalizar la práctica, la persona será capaz de:

1. Desarrollar una aplicación web mínima que lea su configuración de variables de entorno y se conecte a PostgreSQL.
2. Empaquetar la aplicación en una imagen que se ejecute con un usuario sin privilegios.
3. Desplegar la aplicación y la base de datos en contenedores aislados, con los datos en un volumen persistente.
4. Aplicar una estrategia de ramas que separe desarrollo de producción.
5. Proteger la rama principal para que solo se integren cambios revisados mediante Pull Request.
6. Automatizar con GitHub Actions la construcción y la publicación de la imagen en un registro.
7. Actualizar el servicio en el servidor sin intervención manual y sin guardar secretos en el repositorio.
8. Publicar la aplicación detrás de un proxy inverso en los puertos web estándar.
9. Configurar el cortafuegos del servidor para dejar pasar solo el tráfico necesario.

## 3. Arquitectura propuesta

La práctica usa **una sola máquina virtual nueva**, `vm-ubu-web`, con Docker Engine y los tres contenedores de la aplicación. GitHub aloja el repositorio, ejecuta la CI y guarda la imagen en su registro `ghcr.io`.

![Arquitectura del laboratorio: el navegador del PC entra por el 80 y el 443 de vm-ubu-web, Nginx reenvía a la aplicación Flask, la aplicación consulta PostgreSQL con sus datos en el volumen pgdata, y GitHub Actions publica la imagen en ghcr.io de donde la descarga el actualizador de la VM](../img/arquitectura.svg)

> ***Diagrama 01:*** el navegador de mi PC solo puede llegar a Nginx por el `80` y el `443`. La aplicación y PostgreSQL no publican ningún puerto, y el despliegue va de dentro afuera: GitHub Actions publica la imagen en `ghcr.io` y es `vm-ubu-web` la que va a buscarla.

| Elemento                        | Función                                                                                                                                                                                                      |
| ------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ |
| PC con Windows (`192.168.60.1`) | VMware Workstation, el navegador desde el que se prueba la aplicación y el repositorio local desde el que se trabaja en las ramas                                                                            |
| `vm-ubu-web` (`192.168.60.72`)  | Ubuntu Server 24.04 con Docker Engine, `ufw` y el actualizador (un timer de systemd). Ejecuta los contenedores `proxy` (Nginx), `app` (Flask con gunicorn) y `db` (PostgreSQL 18). 2 GB RAM · 2 vCPU · 25 GB |
| GitHub                          | El repositorio público `alten-proyecto-07` con las ramas `main` y `develop`, los workflows de GitHub Actions y la imagen de la aplicación en `ghcr.io`                                                       |

- **Red**: la VM tiene el Adaptador 1 en NAT (`ens33`, con la IP que da el DHCP de VMnet8) para salir a Internet y el Adaptador 2 en Sólo host (`ens34`, VMnet1) con la IP fija. El usuario de trabajo es `ciaoyaniz`.
- **Puertos**: Nginx publica el `80` y lo redirige al `443` con un certificado autofirmado para `inventario.lab`. La aplicación escucha en el `8000` y PostgreSQL en el `5432`, los dos solo en las redes internas de Docker. `ufw` deja entrar el `80` y el `443` y el `22` solo desde el PC.
- **Nombre**: el PC resuelve `inventario.lab` a `192.168.60.72` con su archivo `hosts`.
- **Carpeta del proyecto**: el repositorio es la carpeta `solucion/` del proyecto en el PC, con los workflows en `solucion/.github/workflows/`. En `vm-ubu-web`, `~/alten-proyecto-07` tiene solo lo que necesita el servidor (el Compose, la configuración de Nginx, el `.env` y el actualizador) y los comandos se ejecutan desde ella.

> [!warning] Cambios respecto a la consigna
> - La consigna deja libre el lenguaje. La aplicación es Python con Flask y gunicorn, lista los equipos de la tabla `equipos` de la base `inventario` y enseña el valor de la variable de entorno `APP_ENTORNO`.
> - El laboratorio no tiene IP pública. El exterior es la red `192.168.60.0/24` y el navegador del PC hace de cliente de Internet. Que la aplicación y la base de datos no sean accesibles desde fuera se cumple sin publicar sus puertos, porque Docker abre los puertos publicados con sus propias reglas de iptables y `ufw` no los filtra.
> - El registro es `ghcr.io` y el repositorio es público, porque en GitHub Free la protección de ramas solo está disponible en los repositorios públicos.
> - `vm-ubu-web` está detrás del NAT de VMware y GitHub no puede conectarse a ella. GitHub tampoco recomienda un runner autoalojado en un repositorio público, porque una Pull Request desde un fork podría ejecutar código en él. Por eso el despliegue va al revés: un timer de systemd consulta `ghcr.io` cada dos minutos y recrea el contenedor cuando la imagen de `main` ha cambiado. El servidor no necesita ninguna clave SSH ni ningún token de GitHub.
> - GitHub no deja aprobar una Pull Request propia. La regla de `main` pide que apruebe otra cuenta añadida como colaboradora (`MI-REVISOR-GITHUB`). Puede ser la de un compañero o una segunda cuenta propia.
> - La estrategia de ramas es `feature/*` → `develop` → `main`: `develop` es desarrollo y `main` es producción.
> - El workflow publica la imagen con el `GITHUB_TOKEN` que GitHub le da en cada ejecución. La contraseña de PostgreSQL (en el `.env`) y la clave privada del certificado solo existen en el servidor, y el repositorio tiene activada la protección contra subida de secretos.
> - La consigna no fija versiones. Todas las versiones van fijadas en la tabla de abajo, en el [Dockerfile](../app/Dockerfile) y en el Compose, para que el servidor se pueda repetir igual.
> - Los pasos del documento cubren la consigna así: la Fase 1 en el [PASO 1](01-preparar-servidor.md), el [PASO 2](02-instalar-docker.md) y el [PASO 3](03-crear-aplicacion.md), la Fase 4 en el [PASO 4](04-configurar-proxy.md) y el [PASO 5](05-configurar-cortafuegos.md), la Fase 2 en el [PASO 6](06-subir-repositorio.md) y el [PASO 7](07-proteger-ramas.md), la Fase 3 en los workflows del [PASO 6](06-subir-repositorio.md) y en el [PASO 8](08-automatizar-despliegue.md), el proyecto final en el [PASO 9](09-probar-flujo.md) y la comprobación final en el [PASO 11](11-comprobar-proyecto.md). El [PASO 10](10-vigilar-zabbix.md) añade el servidor a Zabbix, aunque la consigna no lo pide. La Fase 4 va antes que Git porque el servidor tiene que estar listo y cerrado antes de automatizar nada.

| Componente | Versión | Dónde |
|---|---|---|
| Ubuntu Server | 24.04 LTS | `vm-ubu-web` |
| Docker Engine | 29.10.1 (repositorio oficial de Docker) | `vm-ubu-web` |
| Docker Compose | 5.8.0 (plugin del repositorio oficial) | `vm-ubu-web` |
| Nginx | 1.30.8 (imagen `nginx:1.30.8-alpine`) | Contenedor `proxy` |
| Python | 3.13 (imagen `python:3.13-slim`) | Contenedor `app` |
| Flask, gunicorn y psycopg | 3.1.2, 23.0.0 y 3.2.10 | Contenedor `app` |
| PostgreSQL | 18.6 (imagen `postgres:18.6`) | Contenedor `db` |
| pytest y ruff | 8.4.2 y 0.13.0 | Runners de GitHub Actions |

## 4. Requisitos previos

- PC con VMware Workstation, las redes VMnet1 (Sólo host, `192.168.60.0/24`) y VMnet8 (NAT) y 2 GB de RAM libres para la VM.
- ISO de Ubuntu Server 24.04 en `E:\Sistemas Operativos`.
- La clave SSH `pc-windows` del proyecto 01 en `C:\Users\ciaoyaniz\.ssh\`.
- Una cuenta de GitHub (`MI-USUARIO-GITHUB`) y una segunda cuenta que haga de revisora (`MI-REVISOR-GITHUB`).
- Git instalado en el PC.

## 5. Enunciado

La práctica se organiza en cuatro fases: la primera construye la aplicación y sus contenedores, la segunda prepara el flujo de Git, la tercera automatiza el despliegue y la cuarta asegura la exposición del servidor.

### Fase 1 · Aplicación y contenerización

#### Tarea 1.1 · Crear la aplicación

**Objetivo:** tener una aplicación web mínima configurable y conectada a PostgreSQL.

1. Crear una aplicación web mínima en Python, Node.js o el lenguaje que se prefiera.
2. La aplicación lee una variable de entorno.
3. La aplicación se conecta a una base de datos PostgreSQL.

#### Tarea 1.2 · Empaquetar en contenedores

**Objetivo:** ejecutar la aplicación y la base de datos en contenedores aislados y seguros.

1. Empaquetar la aplicación y la base de datos en contenedores aislados.
2. Requisitos de seguridad:
    1. El contenedor de la aplicación no puede ejecutarse bajo el usuario `root`.
    2. Los datos de la base de datos deben ser persistentes ante reinicios.

### Fase 2 · Flujo de Git

#### Tarea 2.1 · Ramas y revisión

**Objetivo:** separar desarrollo de producción y controlar lo que llega a producción.

1. Implementar una estrategia de ramas que separe desarrollo de producción.
2. Proteger la rama principal para que los cambios solo puedan integrarse mediante revisión (Pull Request).

### Fase 3 · Integración y despliegue continuo (CI/CD)

#### Tarea 3.1 · Automatizar el despliegue

**Objetivo:** que cada cambio integrado en producción llegue al servidor sin intervención manual.

1. Automatizar el proceso para que cada cambio integrado en producción:
    1. Construya una nueva imagen.
    2. La suba al registro propio.
    3. Actualice el servicio en el servidor sin intervención manual.
2. Ninguna contraseña, token o clave SSH puede quedar expuesta en el repositorio.

### Fase 4 · Redes, seguridad y exposición

#### Tarea 4.1 · Proxy inverso y cortafuegos

**Objetivo:** exponer solo lo imprescindible del servidor.

1. Exponer la aplicación al exterior a través de un proxy inverso escuchando en los puertos estándar web.
2. El contenedor de la aplicación y la base de datos no deben ser accesibles directamente desde Internet.
3. Configurar el cortafuegos del sistema para permitir únicamente el tráfico estrictamente necesario.

### Proyecto final: «Servidor vm-ubu-web»

**Objetivo:** reunir todo lo anterior en un flujo que va del código al servidor sin pasos manuales.

La entrega final reúne:

1. La aplicación accesible por HTTPS en https://inventario.lab a través de Nginx.
2. El contenedor de la aplicación ejecutándose con un usuario sin privilegios y los datos de PostgreSQL en un volumen persistente.
3. El repositorio con las ramas `main` y `develop` y la rama `main` protegida.
4. Un cambio llevado de una rama `feature/*` a producción mediante Pull Requests revisadas, construido, publicado en `ghcr.io` y desplegado en `vm-ubu-web` sin intervención manual.
5. Ningún secreto en el repositorio.
6. Solo los puertos `80` y `443` accesibles desde la red y el `22` solo desde el PC.

## 6. Entregables

| Entregable | Descripción |
|---|---|
| Carpeta `docs/` | Este enunciado y un archivo por paso (`01-preparar-servidor.md` a `11-comprobar-proyecto.md`) con la preparación del servidor, Docker, la aplicación, el proxy, el cortafuegos, el repositorio, la protección de ramas, la automatización, la prueba del flujo completo, Zabbix y la comprobación final |
| Carpeta `img/` | Los diagramas de la arquitectura, de la estrategia de ramas y de la secuencia de un despliegue |
| Carpeta `solucion/` | El repositorio: el código de la aplicación y su [Dockerfile](../app/Dockerfile), el [docker-compose.yml](../docker-compose.yml), la configuración de Nginx, los workflows de GitHub Actions, el actualizador y su servicio y timer de systemd, los scripts y el [README.md](../README.md) |
| Capturas | Las de cada comprobación, pegadas en los pasos |

La entrega es individual.

## 7. Criterios de aceptación

- [ ] La aplicación web lee una variable de entorno y se conecta a PostgreSQL.
- [ ] La aplicación y la base de datos se ejecutan en contenedores aislados.
- [ ] El contenedor de la aplicación no se ejecuta como `root`.
- [ ] Los datos de PostgreSQL se conservan después de reiniciar los contenedores y la VM.
- [ ] Hay una estrategia de ramas que separa desarrollo de producción.
- [ ] La rama principal está protegida y solo admite cambios mediante Pull Request revisada.
- [ ] Cada cambio integrado en `main` construye una imagen nueva y la sube al registro.
- [ ] El servicio del servidor se actualiza con la nueva imagen sin intervención manual.
- [ ] Ninguna contraseña, token o clave SSH aparece en el repositorio.
- [ ] La aplicación se expone a través de un proxy inverso en los puertos `80` y `443`.
- [ ] El contenedor de la aplicación y la base de datos no son accesibles directamente desde fuera del servidor.
- [ ] El cortafuegos solo permite el tráfico estrictamente necesario.

**Resultado final esperado:** una aplicación web en contenedores servida por HTTPS detrás de Nginx, en un servidor con el cortafuegos cerrado a lo imprescindible. La aplicación se actualiza sola cada vez que una Pull Request revisada se integra en `main`, y el repositorio no guarda ningún secreto.

## 8. Normas

- Ninguna contraseña, token o clave SSH se sube al repositorio, tampoco en el historial de commits.
- Los cambios llegan a `main` solo mediante Pull Request.
- La aplicación y la base de datos no publican puertos en el servidor.
- Las direcciones IP y los nombres de las máquinas son los de la tabla de arquitectura.

## 9. Recursos

- [Docker · Install Docker Engine on Ubuntu](https://docs.docker.com/engine/install/ubuntu/)
- [Docker · Packet filtering and firewalls](https://docs.docker.com/engine/network/packet-filtering-firewalls/)
- [Docker Hub · postgres (Official Image)](https://hub.docker.com/_/postgres)
- [Docker Hub · nginx (Official Image)](https://hub.docker.com/_/nginx)
- [GitHub · About rulesets](https://docs.github.com/en/repositories/configuring-branches-and-merges-in-your-repository/managing-rulesets/about-rulesets)
- [GitHub · Working with the Container registry](https://docs.github.com/en/packages/working-with-a-github-packages-registry/working-with-the-container-registry)
- [GitHub · Publishing Docker images](https://docs.github.com/en/actions/use-cases-and-examples/publishing-packages/publishing-docker-images)
- [GitHub · Push protection for repositories](https://docs.github.com/en/code-security/secret-scanning/introduction/about-push-protection)
- [GitHub · Self-hosted runner security](https://docs.github.com/en/actions/hosting-your-own-runners/managing-self-hosted-runners/about-self-hosted-runners#self-hosted-runner-security)
- [Ubuntu · UFW](https://documentation.ubuntu.com/server/how-to/security/firewalls/)
