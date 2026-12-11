# PASO 6: Subir el repositorio

Todo este paso lo hago en el PC con PowerShell y la web de GitHub. El repositorio `alten-proyecto-07` es la carpeta `solucion/` del proyecto y tiene todo lo del servidor y los workflows de GitHub Actions.

## Lo que no se sube

La consigna pide que ninguna contraseña, token o clave SSH quede en el repositorio. Las únicas que hay en este proyecto son las contraseñas de PostgreSQL del `.env` y la clave privada del certificado. Esa clave solo existe en `vm-ubu-web`. El token para publicar la imagen no lo guardo en ningún sitio porque lo da GitHub en cada ejecución, y el servidor no necesita ni token ni clave SSH porque es él quien descarga la imagen.

[.gitignore](../.gitignore) deja fuera el `.env`, la carpeta `certs/` y las cachés de Python. Lo pongo antes del primer commit, porque una contraseña que entra en un commit se queda en el historial aunque luego borre el archivo.

## Los workflows

> [!info] Cómo funciona GitHub Actions
> **GitHub Actions** es la CI/CD de GitHub. Lee los archivos YAML de `.github/workflows/` y cada uno dice con qué eventos se lanza y qué trabajos hace. Un evento es por ejemplo un `push` a una rama o una Pull Request. Cada trabajo corre en un **runner**: una máquina virtual que GitHub crea para esa ejecución y borra al terminar. En cada ejecución GitHub crea también el token `GITHUB_TOKEN` con los permisos que pide el workflow en `permissions`, y el token caduca al acabar. Con ese token el workflow publica la imagen en **GitHub Container Registry** (`ghcr.io`) sin que yo guarde ninguna contraseña. Es el registro de imágenes de GitHub.

El repositorio tiene dos workflows, uno para integrar y otro para publicar:

| Workflow | Cuándo se lanza | Qué hace |
|---|---|---|
| [ci.yml](../.github/workflows/ci.yml) | Pull Request a `develop` o a `main` y `push` a `develop` | Trabajo `pruebas`: instala las dependencias, pasa `ruff` y `pytest`. Trabajo `imagen`: construye la imagen sin publicarla |
| [cd.yml](../.github/workflows/cd.yml) | `push` a `main` | Trabajo `publicar`: construye la imagen y la sube a `ghcr.io` con las etiquetas `main` y `sha-` más el commit |

Las herramientas de las pruebas están en [requirements-dev.txt](../app/requirements-dev.txt) y no en el [requirements.txt](../app/requirements.txt), así que solo las instala la CI y no entran en la imagen. **ruff** es un analizador de código Python que encuentra errores como nombres sin definir o imports sin usar.

Los dos workflows corren en runners de GitHub (`ubuntu-24.04`) y ninguno se conecta a `vm-ubu-web`. [cd.yml](../.github/workflows/cd.yml) es el único que puede escribir en `ghcr.io` porque es el único que pide `packages: write`, y solo se lanza con un `push` a `main`. Como en el [PASO 7](07-proteger-ramas.md) protejo `main` para que solo se pueda llegar con una Pull Request revisada, nada se publica sin revisión.

La etiqueta `main` es la que vigila el servidor y siempre apunta a la última imagen publicada. La etiqueta `sha-` no cambia nunca, y con ella sé de qué commit sale cada imagen y puedo volver a una anterior si hace falta.

## Crear el repositorio en GitHub

En GitHub, con mi cuenta `MI-USUARIO-GITHUB`, creo el repositorio en **New repository**:

| Campo | Valor |
|---|---|
| **Repository name** | `alten-proyecto-07` |
| **Visibility** | **Public** |
| **Add README**, **.gitignore** y **license** | sin marcar |

Lo hago público porque con GitHub Free la protección de ramas del [PASO 7](07-proteger-ramas.md) solo funciona en repositorios públicos. Lo creo vacío para que mi primer `push` no choque con un commit que ya esté en GitHub.

En **Settings > Advanced Security** compruebo que **Secret Protection** y **Push protection** están activados. En un repositorio público GitHub los activa solos, y con ellos rechaza un `push` que lleve algo que reconoce como un secreto, por ejemplo un token de GitHub o una clave privada.

## Primer commit

El [README.md](../README.md) lo dejo fuera de este primer commit porque es el cambio con el que pruebo el flujo completo en el [PASO 9](09-probar-flujo.md). En PowerShell me pongo en la carpeta `solucion` del proyecto y creo el repositorio con la rama `main`:

```powershell
cd "D:\Mis Estudios\02. Institutos\2026 - ALTEN Groups ASIR (192.168.60.0)\proyectos\alten-proyecto-07\solucion"
# La carpeta solucion es la raíz del repositorio
git init -b main
# Crea el repositorio con main como rama inicial
git status --short --ignored
# .env tiene que salir con !! delante: Git lo ignora
git add -- . ':!README.md'
# Añade todo menos lo que ignora el .gitignore y el README.md
git ls-files | Select-String -Pattern '\.env$', 'certs/', 'README'
# Sin salida: ni el .env, ni los certificados ni el README van a entrar en el commit
git commit -m "Primera versión del inventario"
# Guarda el primer commit en main
```

Antes de subirlo busco las dos contraseñas que puse en el `.env` en los archivos del commit, por si alguna se hubiera colado en otro archivo. En el comando sustituyo los dos marcadores por mis contraseñas:

```powershell
git grep -n -e "MI-CLAVE-PG-ADMIN" -e "MI-CLAVE-PG-APP"
# Sin salida: ninguna de las dos contraseñas está en un archivo del repositorio
```

En el Compose las contraseñas solo salen como `${POSTGRES_PASSWORD:?...}` y `${APP_DB_PASSWORD:?...}`, sin valor, porque Compose las lee del `.env` al arrancar.

## Subir main y develop

Subo `main` y creo `develop` desde ella:

```powershell
git remote add origin https://github.com/MI-USUARIO-GITHUB/alten-proyecto-07.git
# Apunta el repositorio local al de GitHub
git push -u origin main
# Sube main y lanza cd.yml por primera vez
git switch -c develop
# Crea develop desde main y se cambia a ella
git push -u origin develop
# Sube develop y lanza ci.yml
```

`main` es producción y `develop` es desarrollo. A partir de aquí no vuelvo a trabajar directamente en ninguna de las dos: cada cambio va en una rama `feature/*` que sale de `develop`, como explico en el [PASO 7](07-proteger-ramas.md).

## Comprobar los workflows

En la pestaña **Actions** del repositorio tienen que salir dos ejecuciones en verde: **CD** en `main` con el trabajo `publicar`, y **CI** en `develop` con `pruebas` e `imagen`. Si abro **CI > pruebas** veo los pasos de `ruff` y de `pytest` con sus tres pruebas pasadas.

La primera ejecución de [cd.yml](../.github/workflows/cd.yml) crea el paquete `alten-proyecto-07` en **Packages**, en mi perfil de GitHub. Un paquete nuevo de `ghcr.io` nace privado aunque el repositorio sea público, y así el servidor no podría descargar la imagen sin un token. Como la imagen no lleva ningún secreto la hago pública. En la página del paquete entro en **Package settings > Danger Zone > Change visibility** y elijo **Public**.

En la página del paquete tienen que salir las etiquetas `main` y `sha-` con los siete primeros caracteres del commit, y el repositorio `alten-proyecto-07` enlazado. El enlace sale solo por la etiqueta `org.opencontainers.image.source` que pone `metadata-action` en la imagen.

Siguiente: [PASO 7: Proteger las ramas](07-proteger-ramas.md)
