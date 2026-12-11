# PASO 3: Crear la aplicación

Todo este paso lo hago en `vm-ubu-web`, en la terminal de VS Code y desde `~/alten-proyecto-07`. Aquí monto la aplicación y la base de datos en sus contenedores, y el proxy lo dejo para el [PASO 4](04-configurar-proxy.md).

## La aplicación

La aplicación es un inventario de equipos en Python con **Flask**, igual de sencilla que la del proyecto 01, pero ahora devuelve una página HTML en lugar de un JSON. Lee la variable de entorno `APP_ENTORNO` y la enseña en la página, así que la misma imagen puede decir `desarrollo` o `produccion` según dónde la arranque. También enseña `APP_VERSION`, el commit con el que se construyó la imagen. Con eso veré en el navegador qué versión está desplegada cuando lo automatice en el [PASO 8](08-automatizar-despliegue.md).

Copio [app.py](../app/app.py) y [requirements.txt](../app/requirements.txt) a `~/alten-proyecto-07/app/`.

La conexión a PostgreSQL la saca de `DB_HOST`, `DB_NAME`, `DB_USER` y `DB_PASSWORD`, y no hay ningún dato de la base escrito en el código. La aplicación tiene dos rutas: `/` enseña la tabla de equipos y `/salud` responde `200` si llega a la base y `503` si no. La segunda la usa Docker para saber si el contenedor está sano de verdad y no solo arrancado.

En el repositorio también está [test_app.py](../app/test_app.py) con tres pruebas de `pytest` que no necesitan base de datos porque sustituyen la consulta por una lista fija. En el servidor no lo copio porque solo lo usa la CI de GitHub del [PASO 6](06-subir-repositorio.md).

## La imagen sin root

Copio [Dockerfile](../app/Dockerfile) y [.dockerignore](../app/.dockerignore) a `~/alten-proyecto-07/app/`.

La consigna pide que el contenedor de la aplicación no se ejecute como `root`. Por defecto un contenedor corre como root salvo que la imagen diga otra cosa, así que el [Dockerfile](../app/Dockerfile) crea el usuario `appuser` con el UID `10001` y termina con `USER 10001`. Desde esa línea todo lo que arranca el contenedor, gunicorn incluido, corre con ese usuario. Pongo el UID en número y no el nombre porque así Docker puede comprobar que no es `0` sin mirar dentro de la imagen.

**gunicorn** es el servidor WSGI que ejecuta Flask en producción con varios procesos. El servidor que trae Flask es solo para desarrollo y su propia documentación avisa de que no se use en producción.

El [.dockerignore](../app/.dockerignore) deja fuera de la imagen las pruebas y sus dependencias, porque en producción no hacen falta.

## La base de datos

> [!info] Cómo prepara su base la imagen de PostgreSQL
> La imagen oficial `postgres` comprueba al arrancar si su carpeta de datos está vacía. Si lo está, crea el clúster con `POSTGRES_USER`, `POSTGRES_PASSWORD` y `POSTGRES_DB`, y después ejecuta en orden los `.sql` y `.sh` de `/docker-entrypoint-initdb.d/`. Si la carpeta ya tiene datos se salta todo eso y arranca sin más. Por eso los scripts de inicio solo se ejecutan la primera vez, y si cambio uno después no pasa nada hasta que borre el volumen. Desde PostgreSQL 18 la imagen guarda los datos en `/var/lib/postgresql/18/docker` y el volumen se monta en `/var/lib/postgresql`. En las versiones anteriores se montaba en `/var/lib/postgresql/data`, y si lo monto ahí con la 18 los datos quedan fuera del volumen y se pierden al recrear el contenedor.

Copio [01-inventario.sh](../db/01-inventario.sh) a `~/alten-proyecto-07/db/`.

Es un `.sh` y no un `.sql` porque tiene que crear el usuario `inventario_app` con una contraseña, y no quiero esa contraseña escrita en el repositorio. El script le pasa a `psql` la variable de entorno `APP_DB_PASSWORD` y `psql` la mete en el `CREATE ROLE`. Después crea la tabla `equipos` con dos filas y le da a `inventario_app` solo permiso de lectura. Así hay dos usuarios: `inventario_admin` es el administrador que crea la imagen y `inventario_app` es el que usa la aplicación y solo puede hacer `SELECT`.

## El Compose

Copio [docker-compose.yml](../docker-compose.yml) a `~/alten-proyecto-07/`.

Define los tres servicios: `proxy`, `app` y `db`. Lo que hace que estén aislados es esto:

| Servicio | Redes | Puertos publicados en la VM | Protección |
|---|---|---|---|
| `proxy` | `frontend` | `80` y `443` | Configuración y certificados montados en solo lectura |
| `app` | `frontend` y `backend` | ninguno | Sistema de archivos de solo lectura, sin capacidades y sin poder ganar privilegios |
| `db` | `backend` | ninguno | Red `backend` interna, sin salida a Internet |

La red `backend` lleva `internal: true`, así que Docker no le da salida y los contenedores de esa red solo se hablan entre ellos. PostgreSQL está solo en esa red y por eso únicamente `app` puede llegar a él. `app` está en las dos redes porque es el puente entre Nginx y la base.

Cada servicio recibe sus variables con `environment` y no con `env_file`. Si usara `env_file` con el `.env` entero, el contenedor de la aplicación tendría también la contraseña del administrador de la base.

La imagen de `app` no se construye en el Compose: la da la variable `APP_IMAGE`. En producción es la que publica GitHub en `ghcr.io`, y hasta que monte la CI la construyo yo en la VM con ese mismo nombre.

## El archivo .env

Copio `.env` a `~/alten-proyecto-07/` y lo protejo con `chmod 600 .env` porque lleva las contraseñas de los dos usuarios de PostgreSQL. Tiene cuatro variables: `APP_IMAGE` con el nombre de la imagen en `ghcr.io`, `APP_ENTORNO`, `POSTGRES_PASSWORD` y `APP_DB_PASSWORD`. Antes de arrancar nada cambio los marcadores `MI-CLAVE-PG-ADMIN` y `MI-CLAVE-PG-APP` por dos contraseñas mías con `code .env`.

En `APP_IMAGE` sustituyo `mi-usuario-github` por mi usuario de GitHub **en minúsculas**, porque `ghcr.io` no admite mayúsculas en el nombre de una imagen. Este `.env` no va al repositorio porque lo excluye el [.gitignore](../.gitignore) del [PASO 6](06-subir-repositorio.md).

Compruebo que el Compose está bien escrito:

```bash
docker compose config --quiet
# Sin salida y código 0: el YAML es correcto y no falta ninguna variable del .env
```

> [!warning] `docker compose config` sin `--quiet` enseña las contraseñas
> Sin `--quiet` imprime el Compose con las variables ya sustituidas, contraseñas incluidas. Por eso lo uso siempre con `--quiet` y no hago capturas de esa salida.

## Construir y arrancar

Construyo la imagen con el nombre que tiene `APP_IMAGE` en el `.env`:

```bash
docker build -t "$(grep '^APP_IMAGE=' .env | cut -d= -f2-)" app
# Construye la imagen desde la carpeta app con el nombre de ghcr.io que espera el Compose
docker image ls --filter 'reference=ghcr.io/*/alten-proyecto-07'
# Tiene que salir la imagen con la etiqueta main
```

Arranco solo la base y la aplicación, porque el proxy necesita el certificado que creo en el [PASO 4](04-configurar-proxy.md):

```bash
docker compose up -d db app
# Crea las redes, el volumen pgdata y los dos contenedores
docker compose ps
# app y db tienen que salir con (healthy) en STATUS y sin nada en PORTS
docker compose logs db | grep 01-inventario.sh
# Tiene que salir la línea sourcing /docker-entrypoint-initdb.d/01-inventario.sh
```

La primera vez `db` tarda unos segundos más porque crea el clúster y lanza el script. Sale `sourcing` y no `running` porque el script no tiene permiso de ejecución y la imagen lo carga con `source`, y por eso el script no lleva `#!` ni `set`. `app` no arranca hasta que `db` está `healthy` porque así lo pide su `depends_on`.

## Comprobar la aplicación

La aplicación no tiene ningún puerto publicado, así que la pruebo desde dentro de su propio contenedor con Python, porque la imagen `slim` no trae `curl`. Dentro del contenedor `127.0.0.1:8000` es gunicorn. En la VM o en el navegador del PC esa misma dirección no responde porque el `8000` no sale del contenedor, y la página no se ve en el navegador hasta el [PASO 4](04-configurar-proxy.md):

```bash
docker compose exec app python -c "import urllib.request; print(urllib.request.urlopen('http://127.0.0.1:8000/salud').read().decode())"
# Tiene que responder {"base_de_datos":"ok","estado":"ok"}
docker compose exec app python -c "import urllib.request; print(urllib.request.urlopen('http://127.0.0.1:8000/').read().decode())" | grep -E 'Entorno|vm-ubu-web'
# Tienen que salir Entorno: produccion con la versión local y la fila de vm-ubu-web con 192.168.60.72
```

Que salga la fila de `vm-ubu-web` quiere decir que la aplicación ha leído la variable de entorno y se ha conectado a PostgreSQL con `inventario_app`. La columna `ip` es del tipo `inet` de PostgreSQL y guarda la dirección con su máscara. Por eso la aplicación la lee con `host(ip)`: si la pasara a texto sin más saldría `192.168.60.72/32`.

## Comprobar que no es root

Compruebo con qué usuario corre la aplicación y qué puede hacer:

```bash
docker compose exec app id
# Tiene que salir uid=10001(appuser): no es root
docker compose exec app touch /app/prueba
# Tiene que fallar con Read-only file system: no puede escribir en su propia imagen
docker compose exec app env
# No tiene que salir POSTGRES_PASSWORD: solo ve sus propias variables
```

> [!warning] `docker compose exec app env` enseña `DB_PASSWORD`
> La salida lleva la contraseña de `inventario_app` porque es una variable de ese contenedor. Si hago captura de esta comprobación la recorto antes.

También compruebo que el usuario de la aplicación no puede cambiar datos aunque alguien se hiciera con la aplicación:

```bash
docker compose exec db psql -U inventario_app -d inventario -c "DELETE FROM equipos"
# Tiene que fallar con permiso denegado para la tabla equipos
```

Desde dentro del contenedor `db` entro sin contraseña porque la imagen deja entrar por el socket local sin pedirla. Por la red sí la pide, y ahí es por donde llega la aplicación.

## Comprobar la persistencia

Inserto una fila de prueba con el administrador, borro los contenedores y los vuelvo a crear:

```bash
docker compose exec db psql -U inventario_admin -d inventario -c "INSERT INTO equipos (nombre, ip, sistema, funcion) VALUES ('prueba-volumen', '192.168.60.250', 'Ninguno', 'Fila para probar el volumen')"
# Tiene que responder INSERT 0 1
docker compose down
# Borra los contenedores y las redes, pero no el volumen pgdata
docker compose up -d db app
# Crea los contenedores de nuevo sobre el mismo volumen
docker compose exec db psql -U inventario_admin -d inventario -c "SELECT nombre FROM equipos"
# Tiene que salir prueba-volumen junto a las otras dos filas
```

La fila sigue ahí aunque el contenedor `db` es nuevo, porque los datos están en el volumen `pgdata` y no dentro del contenedor. En los registros de `db` tampoco vuelve a salir [01-inventario.sh](../db/01-inventario.sh) porque la carpeta de datos ya no estaba vacía. La ruta donde Docker guarda el volumen sale en `Mountpoint` con `docker volume inspect inventario_pgdata`.

> [!warning] `docker compose down -v` borra la base de datos
> La opción `-v` borra también los volúmenes con nombre del proyecto, así que se perderían todos los datos de `pgdata`. Solo la uso si quiero empezar la base de cero.

Dejo la fila `prueba-volumen` en la tabla para comprobar en el [PASO 5](05-configurar-cortafuegos.md) que también sobrevive a un reinicio de la VM.

Siguiente: [PASO 4: Configurar el proxy](04-configurar-proxy.md)
