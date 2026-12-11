# PASO 11: Comprobar el proyecto

Este paso lo hago en `vm-ubu-web`. Cierro el proyecto con la comprobación final del servidor y los criterios de la consigna.

## Comprobación final

En `vm-ubu-web` copio [comprobar.sh](../scripts/comprobar.sh) a `~/alten-proyecto-07/scripts/` y lo lanzo:

```bash
bash scripts/comprobar.sh
# Tienen que salir 16 líneas con OK y acabar con "Servidor vm-ubu-web correcto"
```

El script comprueba de una vez lo que he ido viendo en los pasos anteriores. Mira el cortafuegos y los tres contenedores con el usuario y los puertos de cada uno. También mira la red interna y el volumen, el proxy y la página, y el timer y el permiso del `.env`. Si alguna línea sale con `FALLO`, vuelvo al paso de esa comprobación. La lista de todos los archivos, dónde va cada uno y en qué paso lo uso está en el [README](../README.md).

### Criterios de aceptación

| Criterio | Cómo lo compruebo |
|---|---|
| La aplicación lee una variable de entorno y se conecta a PostgreSQL | La página enseña `produccion` y la tabla de equipos ([PASO 3](03-crear-aplicacion.md)) |
| La aplicación y la base de datos están en contenedores aislados | `app` y `db` no publican puertos y `backend` es una red interna ([PASO 3](03-crear-aplicacion.md)) |
| El contenedor de la aplicación no corre como `root` | `docker compose exec app id` da el UID `10001` ([PASO 3](03-crear-aplicacion.md)) |
| Los datos de la base sobreviven a los reinicios | La fila de prueba sigue tras `down` y `up` y tras reiniciar la VM ([PASO 3](03-crear-aplicacion.md) y [PASO 5](05-configurar-cortafuegos.md)) |
| La aplicación se publica con un proxy inverso en los puertos web estándar | El `80` devuelve `301` y el `443` devuelve la página ([PASO 4](04-configurar-proxy.md)) |
| La aplicación y la base no son accesibles directamente | `Test-NetConnection` da `False` en el `5432` y en el `8000` ([PASO 5](05-configurar-cortafuegos.md)) |
| El cortafuegos solo deja pasar lo necesario | `ufw status verbose` con `deny (incoming)` y solo el `22` desde el PC, el `80`, el `443` y el `10050` desde `vm-ubu-zbx` ([PASO 5](05-configurar-cortafuegos.md) y [PASO 10](10-vigilar-zabbix.md)) |
| Desarrollo y producción están separados en ramas | `develop` y `main` con sus rulesets ([PASO 7](07-proteger-ramas.md)) |
| A `main` solo se llega con una Pull Request revisada | El `push` directo falla con `GH013` y el merge necesita la aprobación de `MI-REVISOR-GITHUB` ([PASO 7](07-proteger-ramas.md) y [PASO 9](09-probar-flujo.md)) |
| Cada cambio en producción construye y sube una imagen nueva | La ejecución de **CD** y la etiqueta `sha-` nueva en el paquete ([PASO 9](09-probar-flujo.md)) |
| El servidor se actualiza sin intervención manual | El diario del actualizador y la versión nueva en la página ([PASO 8](08-automatizar-despliegue.md) y [PASO 9](09-probar-flujo.md)) |
| No hay contraseñas, tokens ni claves en el repositorio | `.env` y `certs/` fuera de Git, sin secretos en GitHub y sin alertas de secret scanning ([PASO 6](06-subir-repositorio.md) y [PASO 9](09-probar-flujo.md)) |
| El servidor está vigilado en Zabbix (añadido al laboratorio) | El dashboard `LAB P7 · Despliegue continuo` en verde y el aviso al parar `db` ([PASO 10](10-vigilar-zabbix.md)) |
