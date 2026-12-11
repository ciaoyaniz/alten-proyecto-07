# PASO 9: Probar el flujo

Este paso lo hago en el PC, en PowerShell desde la carpeta `solucion` del proyecto y en la web de GitHub, y al final en `vm-ubu-web`.

Aquí llevo un cambio de principio a fin igual que haría con cualquier cambio real. Lo escribo en una rama `feature/*` y lo integro en `develop` con una Pull Request. Después lo paso a `main` con otra Pull Request revisada y espero a que `vm-ubu-web` se actualice sola. El cambio es subir el [README.md](../README.md) que dejé fuera del primer commit en el [PASO 6](06-subir-repositorio.md). No toca la aplicación, pero cada imagen lleva el commit con el que se construyó, así que la página de https://inventario.lab cambiará de versión.

## La rama de trabajo

Creo la rama desde `develop` y subo el cambio:

```powershell
git switch develop
# Parto siempre de develop
git pull
# Me traigo lo último de GitHub antes de crear la rama
git switch -c feature/readme
# Crea la rama del cambio y se cambia a ella
git add README.md
# El README que dejé fuera en el primer commit
git commit -m "Añade el README del repositorio"
# Guarda el cambio en feature/readme
git push -u origin feature/readme
# Sube la rama a GitHub
```

## De feature a develop

En GitHub sale el aviso de que `feature/readme` tiene cambios recientes con el botón **Compare & pull request**. Abro la Pull Request con **base** `develop` y **compare** `feature/readme`, y la creo con **Create pull request**.

En la parte de abajo de la Pull Request salen los checks `pruebas` e `imagen` de [ci.yml](../.github/workflows/ci.yml). Mientras están en marcha el botón de **Merge** está bloqueado por la regla `desarrollo`, y cuando los dos salen en verde se activa. La integro con **Merge pull request > Create a merge commit** y borro la rama con **Delete branch**.

Uso siempre **Create a merge commit** y no **Squash and merge**, porque el squash crea en la rama de destino un commit nuevo que la rama de origen no tiene. Con `develop` y `main` eso hace que cada Pull Request a `main` arrastre otra vez los cambios anteriores.

## De develop a main

Abro otra Pull Request con **base** `main` y **compare** `develop`. En **Reviewers** pido la revisión a `MI-REVISOR-GITHUB` y la creo.

Ahora la Pull Request tiene dos bloqueos. Los checks tienen que salir en verde y tiene que haber una aprobación. Si intento integrarla antes, GitHub dice que hace falta la revisión de alguien con permiso de escritura, y **Merge pull request** sigue gris aunque sea la administradora del repositorio, porque el ruleset `produccion` no tiene a nadie en la **Bypass list**.

`MI-REVISOR-GITHUB` entra en la Pull Request, revisa los cambios en **Files changed** y la aprueba con **Review changes > Approve > Submit review**. Con la aprobación y los checks en verde la integro con **Create a merge commit**. No borro `develop` porque es una rama fija.

## El despliegue

En **Actions** sale una ejecución de **CD** en `main` con el trabajo `publicar`. Cuando acaba, el paquete tiene una etiqueta `sha-` nueva y la etiqueta `main` apunta a esa imagen. Apunto los siete primeros caracteres del commit. Salen en la propia ejecución y en el historial de `main`.

En `vm-ubu-web` no hago nada. A los dos minutos como mucho el timer encuentra la imagen nueva. Miro el diario del actualizador:

```bash
journalctl -u inventario-actualizar.service -n 10 --no-pager
# Tiene que salir "Imagen nueva" y después "app actualizada a la versión" con los siete caracteres del commit
docker compose ps app
# app tiene que salir creado hace poco y otra vez con (healthy)
```

Recargo https://inventario.lab en el navegador del PC. La tabla es la misma y la **Versión** es la del commit del merge en `main`. Eso quiere decir que el cambio ha llegado de mi rama hasta el servidor sin que yo haya entrado en `vm-ubu-web` ni haya lanzado ningún comando de despliegue.

## Comprobar los secretos

Compruebo en GitHub que en el repositorio no hay ninguna contraseña, token ni clave:

- En la lista de archivos de `main` no salen ni `.env` ni `certs/`.
- En **Security > Secret scanning** no sale ninguna alerta.
- En **Settings > Secrets and variables > Actions** no hay ningún secreto, porque los workflows solo usan `GITHUB_TOKEN`.
- En **Settings > Deploy keys** no hay ninguna clave, porque el servidor no entra en GitHub.

En `vm-ubu-web` el único archivo con contraseñas es el `.env` y la única clave privada es la del certificado, y las dos solo las lee mi usuario.

Siguiente: [PASO 10: Vigilar con Zabbix](10-vigilar-zabbix.md)
