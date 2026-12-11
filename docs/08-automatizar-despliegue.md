# PASO 8: Automatizar el despliegue

Todo este paso lo hago en `vm-ubu-web`, en la terminal de VS Code y desde `~/alten-proyecto-07`.

La consigna pide que cada cambio integrado en producción actualice el servicio del servidor sin intervención manual. La CI ya construye la imagen y la sube a `ghcr.io` en cada merge a `main`, y lo que falta es que `vm-ubu-web` se entere y cambie el contenedor.

## El modelo pull

Lo habitual en GitHub Actions sería añadir a [cd.yml](../.github/workflows/cd.yml) un trabajo que entre por SSH al servidor o que corra en un runner instalado en él. Aquí no hago ninguna de las dos cosas:

- `vm-ubu-web` está en la red solo anfitrión, detrás del NAT de VMware, y los runners de GitHub no pueden conectarse a ella. Para entrar por SSH tendría que abrir el `22` a Internet y guardar una clave privada en los secretos de GitHub, y la consigna pide justo lo contrario.
- Un runner autoalojado en la VM sí funcionaría porque solo hace conexiones de salida. Pero el repositorio es público y GitHub desaconseja estos runners en repositorios públicos, porque una Pull Request desde un fork puede acabar ejecutando código en la máquina del runner.

Por eso le doy la vuelta. El servidor pregunta cada dos minutos a `ghcr.io` si la imagen con la etiqueta `main` ha cambiado y recrea el contenedor `app` cuando la encuentra distinta. Este modelo se llama **pull** porque el servidor tira de los cambios. En el modelo **push** es la CI la que empuja los cambios al servidor. Es la misma idea que usan herramientas GitOps como Argo CD o Flux.

![Secuencia de un despliegue: el merge en main lanza cd.yml, GitHub Actions sube la imagen a ghcr.io y vm-ubu-web la descarga y recrea app](../img/secuencia-despliegue.svg)

> ***Diagrama 03:*** la única conexión que llega al servidor es la de los navegadores. El despliegue lo empieza `vm-ubu-web` hacia fuera, así que ni GitHub necesita entrar en la VM ni la VM guarda ningún token o clave de GitHub.

## Descargar la imagen publicada

Como el paquete de `ghcr.io` es público, la VM descarga la imagen sin iniciar sesión. Lo compruebo con la imagen que publicó el primer `push` a `main` del [PASO 6](06-subir-repositorio.md):

```bash
docker pull "$(grep '^APP_IMAGE=' .env | cut -d= -f2-)"
# Tiene que descargar la imagen de ghcr.io sin pedir usuario ni contraseña
grep -s ghcr.io ~/.docker/config.json
# Sin salida: la VM no tiene guardada ninguna credencial de ghcr.io
```

Si el `pull` diera `denied` o `unauthorized` es que el paquete sigue privado y tengo que cambiar su visibilidad como en el [PASO 6](06-subir-repositorio.md).

## El script de actualización

Copio [actualizar.sh](../despliegue/actualizar.sh) a `~/alten-proyecto-07/despliegue/`.

El script descarga la imagen de `app` con `docker compose pull` y compara su identificador con el de la imagen que usa el contenedor en marcha. Si son iguales no hace nada. Si son distintos recrea solo `app` con `docker compose up -d --no-deps app`, borra la imagen vieja y escribe la versión nueva. Comparo identificadores y no etiquetas porque la etiqueta `main` es la misma en cada publicación y lo que cambia es la imagen a la que apunta.

Lo lanzo a mano la primera vez:

```bash
bash despliegue/actualizar.sh
# Tiene que decir "Imagen nueva" y acabar con "app actualizada a la versión" y siete caracteres
bash despliegue/actualizar.sh
# Ahora tiene que decir "Sin cambios": la imagen de ghcr.io ya es la del contenedor
```

La primera vez siempre hay cambio porque `app` corría con la imagen que construí en la VM en el [PASO 3](03-crear-aplicacion.md). Los siete caracteres tienen que ser los primeros del último commit de `main`, los mismos que salen en la etiqueta `sha-` del paquete y en la página de https://inventario.lab, donde la versión ya no es `local`.

## El servicio y el timer

Para que el script se lance solo uso un **timer de systemd**, una unidad que arranca un servicio cada cierto tiempo. Es el equivalente de systemd a `cron`, pero sus ejecuciones quedan en el diario del sistema y puedo ver con `systemctl` cuándo toca la siguiente.

Copio [inventario-actualizar.service](../despliegue/inventario-actualizar.service) e [inventario-actualizar.timer](../despliegue/inventario-actualizar.timer) a `~/alten-proyecto-07/despliegue/`.

El servicio es de tipo `oneshot` porque lanza el script, espera a que acabe y termina. Corre con mi usuario `ciaoyaniz` y no como root, porque solo necesita hablar con Docker y para eso le basta el grupo `docker`. El timer lo lanza a los dos minutos de arrancar la VM y después cada dos minutos desde la última ejecución.

Instalo las dos unidades y activo el timer:

```bash
sudo cp despliegue/inventario-actualizar.service despliegue/inventario-actualizar.timer /etc/systemd/system/
# systemd busca en esa carpeta las unidades del administrador
sudo systemctl daemon-reload
# systemd vuelve a leer sus unidades y encuentra las dos nuevas
sudo systemctl enable --now inventario-actualizar.timer
# Activa el timer ahora y en cada arranque; el servicio no se activa porque lo lanza el timer
systemctl list-timers inventario-actualizar.timer
# Tiene que salir la próxima ejecución en NEXT y el servicio que lanza en ACTIVATES
```

Lanzo el servicio una vez a mano y miro su registro:

```bash
sudo systemctl start inventario-actualizar.service
# Lanza el script como lo haría el timer y espera a que termine
journalctl -u inventario-actualizar.service -n 5 --no-pager
# Tiene que salir "Sin cambios" y que el servicio ha terminado bien
```

Cada vez que el timer lo lance quedará una entrada igual en el diario, y cuando haya una imagen nueva saldrá la línea con la versión desplegada. Es el registro que uso en el [PASO 9](09-probar-flujo.md) para ver cuándo se ha desplegado un cambio.

## El corte al recrear app

Mientras Docker recrea `app` pasan unos segundos sin contenedor detrás de Nginx, y si alguien entra justo entonces recibe un `502`. Cuando el contenedor nuevo arranca, Nginx lo encuentra solo por el `resolver` del [PASO 4](04-configurar-proxy.md). Para no tener ese corte haría falta tener dos contenedores de la aplicación y cambiarlos de uno en uno, y para un servidor de laboratorio con un despliegue cada varios minutos no lo necesito.

Si una versión publicada sale mal, vuelvo a la anterior sin tocar GitHub. Cambio en el `.env` la etiqueta `main` de `APP_IMAGE` por la etiqueta `sha-` de la versión buena y lanzo el servicio. Así el timer se queda vigilando esa versión fija hasta que vuelva a poner `main`.

Siguiente: [PASO 9: Probar el flujo](09-probar-flujo.md)
