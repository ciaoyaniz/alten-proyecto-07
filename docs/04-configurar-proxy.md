# PASO 4: Configurar el proxy

Este paso lo hago en `vm-ubu-web`, desde `~/alten-proyecto-07`, y al final en el PC para probar desde el navegador.

Un **proxy inverso** es un servidor que recibe las peticiones de los clientes y las reenvía a la aplicación que está detrás, así que el cliente solo habla con el proxy. Aquí ese papel lo hace Nginx: es el único contenedor con puertos publicados en la VM y el único que se ve desde fuera. La consigna pide los puertos web estándar, así que Nginx escucha en el `80` (HTTP) y en el `443` (HTTPS), y el `80` solo sirve para redirigir al `443`.

## El certificado

Para el `443` necesito un certificado. El laboratorio no tiene un dominio público y Let's Encrypt no puede validar un nombre como `inventario.lab`, así que uso un **certificado autofirmado**: lo firma su propia clave y no una autoridad, y por eso el navegador avisa la primera vez. El cifrado es el mismo que con un certificado de una autoridad, y lo que cambia es que el navegador no puede comprobar quién lo ha emitido.

Copio [crear-certificado.sh](../scripts/crear-certificado.sh) a `~/alten-proyecto-07/scripts/` y lo lanzo:

```bash
bash scripts/crear-certificado.sh
# Crea certs/inventario.key y certs/inventario.crt y tiene que acabar con "Certificado creado"
ls -l certs/
# La clave tiene que salir con -rw------- y el certificado con -rw-r--r--
```

El script pone en el certificado el nombre `inventario.lab` y la IP `192.168.60.72` como **subjectAltName**, porque los navegadores ya no miran el campo CN y solo aceptan el nombre si está en esa lista. La clave privada se queda en la VM con permiso `600` y no va al repositorio, porque la carpeta `certs/` está en el [.gitignore](../.gitignore).

## La configuración de Nginx

> [!info] Cómo encuentra Nginx a la aplicación
> En una red de Docker definida en el Compose, cada contenedor llega a los demás por el nombre de su servicio gracias al DNS interno de Docker. Ese DNS contesta en `127.0.0.11`. Nginx resuelve los nombres de `proxy_pass` una sola vez al arrancar y se queda con esa IP. Cuando el actualizador del [PASO 8](08-automatizar-despliegue.md) recree el contenedor `app`, el contenedor nuevo puede tener otra IP y Nginx seguiría mandando las peticiones a la vieja con un error 502. Por eso le digo que use el DNS de Docker con `resolver 127.0.0.11 valid=10s` y pongo el destino en una variable, porque con una variable Nginx vuelve a preguntar el nombre cuando caduca.

Copio [inventario.conf](../nginx/inventario.conf) a `~/alten-proyecto-07/nginx/`.

Tiene dos bloques `server`. El del `80` devuelve un `301` hacia la misma ruta en HTTPS. El del `443` carga el certificado, solo acepta TLS 1.2 y 1.3, oculta la versión de Nginx y reenvía todo a `app:8000` con las cabeceras `X-Forwarded-*`, para que la aplicación sepa la IP del cliente y que la petición llegó por HTTPS. No le pongo la cabecera `Strict-Transport-Security` porque con un certificado autofirmado el navegador dejaría de permitirme aceptar el aviso.

El Compose monta este archivo como `default.conf` de Nginx, así que sustituye a la página de bienvenida de la imagen.

## Arrancar el proxy

Ahora arranco los tres servicios:

```bash
docker compose up -d
# Crea el contenedor proxy; app y db siguen como estaban
docker compose exec proxy nginx -t
# Tiene que responder syntax is ok y test is successful
docker compose ps
# proxy tiene que salir con 0.0.0.0:80->80/tcp y 0.0.0.0:443->443/tcp, y app y db sin puertos
```

Pruebo desde la propia VM con `curl`. Uso `--resolve` para que `curl` mande el nombre `inventario.lab` a `127.0.0.1` sin tocar el archivo `hosts` de la VM:

```bash
curl -s -o /dev/null -w '%{http_code} %{redirect_url}\n' --resolve inventario.lab:80:127.0.0.1 http://inventario.lab/
# Tiene que responder 301 https://inventario.lab/
curl -sk --resolve inventario.lab:443:127.0.0.1 https://inventario.lab/ | grep Entorno
# Tiene que salir la línea con el entorno produccion y la versión local
curl -sk -o /dev/null -w '%{http_code}\n' --resolve inventario.lab:443:127.0.0.1 https://inventario.lab/salud
# Tiene que responder 200
```

La `-k` le dice a `curl` que acepte el certificado autofirmado.

## El nombre en el PC

Este apartado es en el PC. Para que mi navegador encuentre `inventario.lab` lo añado al archivo `hosts` de Windows, porque el laboratorio no tiene DNS propio. Abro PowerShell como administrador, porque ese archivo solo lo puede cambiar un administrador:

```powershell
Add-Content -Path C:\Windows\System32\drivers\etc\hosts -Value "`r`n192.168.60.72 inventario.lab"
# Añade la línea al final del archivo hosts; el salto delante evita pegarla a la última línea
Resolve-DnsName inventario.lab
# Tiene que salir 192.168.60.72: Windows lee el archivo hosts antes que el DNS
```

## Probar desde el PC

En PowerShell del PC pruebo con `curl.exe` porque viene con Windows. Escribo `curl.exe` y no `curl` porque en Windows PowerShell 5.1 `curl` es un alias de `Invoke-WebRequest`:

```powershell
curl.exe -s -o NUL -w "%{http_code} %{redirect_url}" http://inventario.lab/
# Tiene que responder 301 https://inventario.lab/
curl.exe -k -s -o NUL -w "%{http_code}" https://inventario.lab/
# Tiene que responder 200
```

Después abro https://inventario.lab en el navegador. La primera vez sale el aviso de que la conexión no es privada porque el certificado es autofirmado, y lo acepto en las opciones avanzadas del aviso. Tiene que salir la página **Inventario de equipos** con el entorno `produccion`, la versión `local` y la tabla con `pc-windows`, `vm-ubu-web` y `prueba-volumen`. Si escribo http://inventario.lab el navegador acaba igualmente en la versión HTTPS.

Aunque acepte el aviso, la barra de direcciones sigue marcando la página como **No seguro**. No quiere decir que la conexión vaya sin cifrar: el tráfico va cifrado con TLS igual que con cualquier certificado. El navegador lo marca así porque ninguna autoridad en la que confía Windows ha firmado el certificado.

## Confiar en el certificado

Para que el navegador enseñe el candado le digo a Windows que se fíe de mi certificado. Este apartado es en el PC. Primero traigo el certificado de la VM a mi carpeta de descargas con `scp`. Llega a la VM con el bloque `Host vm-ubu-web` de mi [config](../sistema/config) de SSH:

```powershell
scp vm-ubu-web:alten-proyecto-07/certs/inventario.crt $env:USERPROFILE\Downloads
# Copia solo el certificado público; la clave privada no sale de la VM
```

Después abro PowerShell como administrador y lo añado a las entidades de certificación raíz de confianza del equipo:

```powershell
Import-Certificate -FilePath "$env:USERPROFILE\Downloads\inventario.crt" -CertStoreLocation Cert:\LocalMachine\Root
# Tiene que salir el certificado con Subject CN=inventario.lab
```

Cierro todas las ventanas del navegador y lo vuelvo a abrir, porque Edge y Chrome leen el almacén de Windows al arrancar. Al abrir https://inventario.lab ya no sale el aviso y la barra enseña el candado. Firefox tiene su propio almacén de certificados, así que en Firefox el aviso puede seguir saliendo.

> [!warning] El certificado de confianza es un permiso
> Windows se fía ahora de todo lo que firme la clave privada de `inventario.lab`, y esa clave está en `vm-ubu-web`. Por eso la clave se queda con permiso `600` y no sale de la VM. Cuando termine el laboratorio, o si vuelvo a crear el certificado, quito el viejo desde PowerShell como administrador con `Get-ChildItem Cert:\LocalMachine\Root | Where-Object Subject -eq 'CN=inventario.lab' | Remove-Item`.

Siguiente: [PASO 5: Configurar el cortafuegos](05-configurar-cortafuegos.md)
