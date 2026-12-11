# PASO 1: Preparar el servidor

Este paso lo hago en VMware Workstation, en el PC y en `vm-ubu-web`. Toda la práctica va en una sola VM porque Nginx, la aplicación y PostgreSQL son tres contenedores de Docker en el mismo servidor.

## Crear la VM

Uso la VMnet1 que preparé en el proyecto 01, así que la red `192.168.60.0/24` ya está lista. A la VM le doy la `192.168.60.72` porque es la siguiente libre del rango de proyectos después de `vm-ubu-k8s` del proyecto 06.

Creo la VM en VMware Workstation con **Archivo > Nueva máquina virtual > Típica** y elijo **Instalaré el sistema operativo más tarde**. Con la instalación fácil (**Easy Install**) no veo la pantalla de red y VMware crea su propio usuario, y yo necesito poner la IP en el instalador. En el asistente pongo Linux y Ubuntu de 64 bits, el nombre `vm-ubu-web` y un disco de 25 GB. Después abro **Personalizar hardware** y dejo estos valores:

| Campo | Valor |
|---|---|
| **Memoria** | `2048` MB |
| **Procesadores** | `2` |
| **Adaptador de red** | **NAT** (VMnet8) |
| **Agregar > Adaptador de red** | **Sólo host** (VMnet1) |
| **CD/DVD > Usar archivo de imagen ISO** | la ISO de Ubuntu Server 24.04 en `E:\Sistemas Operativos` |

Con 2 GB hay de sobra porque las imágenes se construyen en GitHub y la VM solo ejecuta los tres contenedores. Los adaptadores van siempre en este orden porque el sistema los numera así: el primero sale como `ens33` (Internet) y el segundo como `ens34` (la red del laboratorio).

Arranco la VM y sigo el instalador. Dejo el idioma y el teclado en `Español` y en la pantalla de red hago esto:

| Pantalla | Campo | Valor |
|---|---|---|
| Red | `ens33` | se queda en **DHCPv4** porque es la salida a Internet |
| Red | `ens34` > **Edit IPv4** | **IPv4 Method**: **Manual** |
| Red | `ens34` > **Edit IPv4** | **Subnet**: `192.168.60.0/24` |
| Red | `ens34` > **Edit IPv4** | **Address**: `192.168.60.72` |
| Configuración del perfil | **Su nombre**, **Nombre del servidor**, **Nombre de usuario** | `ciaoyaniz`, `vm-ubu-web` y `ciaoyaniz` |
| SSH | **Instalar servidor OpenSSH** | marcado |

La IP la pongo yo porque la red solo anfitrión no tiene DHCP y mi PC entra a la aplicación por esa IP. No pongo puerta de enlace ni DNS en `ens34` porque esa red no tiene salida y la ruta a Internet es la de `ens33`. En la pantalla de snaps no marco ninguno, y tampoco el de Docker, porque Docker lo instalo desde su repositorio oficial.

> [!note] Si el PC no llega a la VM
> La causa típica es una de tres: el Adaptador 2 no está en **Sólo host**, VMnet1 tiene otra subred o **Conectado** está desmarcado en el adaptador.

Cuando termina la instalación reinicio, retiro la ISO y entro por la consola de VMware. Es lo único que hago ahí:

```bash
id
# Tiene que salir ciaoyaniz con su UID
ip -br address show ens34
# Tiene que salir UP con 192.168.60.72/24
ss -tln sport = :22
# Tiene que salir una línea LISTEN: el servidor SSH escucha
```

### Dónde guarda Ubuntu la IP

> [!info] Cómo configura la red Ubuntu Server
> **Netplan** es el programa que configura la red en Ubuntu Server. Lee sus archivos YAML de `/etc/netplan/` y se los pasa al servicio de red del sistema. El instalador escribe lo que puse en la pantalla de red en `/etc/netplan/50-cloud-init.yaml` porque en una instalación de servidor **cloud-init** genera la red en el primer arranque. Por eso no escribo ningún archivo de Netplan a mano: ya lo hizo el instalador y solo compruebo que esté como quiero.

Veo el archivo con `sudo cat /etc/netplan/50-cloud-init.yaml` porque solo root puede leerlo. Tiene que tener `ens33` con `dhcp4` en `true` y `ens34` con la `192.168.60.72/24`, igual que mi copia de referencia [50-cloud-init.yaml](../sistema/50-cloud-init.yaml).

## Actualizar el sistema

Actualizo la VM en la consola de VMware antes de instalar nada y reinicio con `sudo reboot` si se ha actualizado el núcleo:

```bash
sudo apt update && sudo apt full-upgrade -y
# full-upgrade también cambia dependencias y hace falta tras una instalación nueva
```

## Conectar VS Code

Este apartado es en el PC. Uso la clave `pc-windows` del proyecto 01 y no la vuelvo a crear, porque si la regenerara dejarían de entrar todas las VM que ya tengo montadas. Envío la clave pública a la VM desde PowerShell:

```powershell
type $env:USERPROFILE\.ssh\pc-windows.pub | ssh ciaoyaniz@192.168.60.72 "mkdir -p ~/.ssh && chmod 700 ~/.ssh && tr -d '\r' >> ~/.ssh/authorized_keys && chmod 600 ~/.ssh/authorized_keys"
# Envía la clave pública a vm-ubu-web y pide la contraseña de ciaoyaniz por última vez
```

Copio [config](../sistema/config) a la carpeta `C:\Users\ciaoyaniz\.ssh\` del PC. Como ya tengo ese archivo de los proyectos anteriores no lo sustituyo y añado su bloque `Host vm-ubu-web` al final del que existe.

> [!note] Si la huella de la VM cambia
> Si recreo la VM con la misma IP SSH se niega a conectar porque la huella ya no coincide. Lo arreglo en el PC con `ssh-keygen -R 192.168.60.72` y `ssh-keygen -R vm-ubu-web`.

En VS Code uso **Remote-SSH: Connect to Host...** con `vm-ubu-web`. Desde aquí todos los comandos los escribo en la terminal de VS Code conectada a la VM.

## Carpeta del proyecto

Creo `~/alten-proyecto-07` con las carpetas `app`, `db`, `nginx`, `scripts` y `despliegue` y la abro en VS Code con `code ~/alten-proyecto-07`. Ahí copio los archivos de `solucion/` a medida que hacen falta y todos los comandos los lanzo desde esa carpeta.

Esta carpeta no es un clon del repositorio. El repositorio lo tengo en el PC y desde ahí trabajo con las ramas y las Pull Requests del [PASO 6](06-subir-repositorio.md) en adelante. En el servidor solo pongo lo que necesita para ejecutar los contenedores, y a partir del [PASO 8](08-automatizar-despliegue.md) la aplicación ya no llega como archivos sino como imagen desde `ghcr.io`.

Siguiente: [PASO 2: Instalar Docker](02-instalar-docker.md)
