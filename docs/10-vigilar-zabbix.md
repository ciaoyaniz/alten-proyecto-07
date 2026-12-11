# PASO 10: Vigilar con Zabbix

Este paso lo hago en `vm-ubu-web` y en el PC. La consigna no pide Zabbix, pero todas las máquinas del laboratorio están en el Zabbix del proyecto 2 y así veo desde fuera si se cae un contenedor, si la web deja de responder o si falla un despliegue. El servidor es `vm-ubu-zbx` con Zabbix 7.4.16 y el agente tiene que ser de la misma rama.

> [!info] Cómo lee Zabbix los contenedores
> Para leer Docker el usuario `zabbix` tendría que entrar en el grupo `docker`, y ese grupo equivale a ser root. En su lugar, un temporizador de systemd lanza cada minuto un script con mi usuario porque ya está en ese grupo. El script guarda en `/var/lib/lab-web/estado.json` el estado de `proxy`, `app` y `db`, la versión de la aplicación y el resultado del último despliegue. Zabbix Agent 2 solo lee ese archivo.

## Instalar el agente

Copio [estado-web.sh](../zabbix/estado-web.sh) e [instalar-agente.sh](../zabbix/instalar-agente.sh) a `~/alten-proyecto-07/zabbix/`. El segundo instala Zabbix Agent 2 y crea el temporizador. También abre el `10050` en el cortafuegos, pero solo para `192.168.60.62`. El resto de reglas del [PASO 5](05-configurar-cortafuegos.md) no cambia:

```bash
sudo bash zabbix/instalar-agente.sh
# Tiene que enseñar el agente y el temporizador en active, el JSON del inventario y "INSTALACION TERMINADA"
systemctl list-timers lab-web.timer
# Tiene que salir la próxima ejecución en menos de un minuto
jq . /var/lib/lab-web/estado.json
# Tienen que salir proxy en running, app y db en healthy y actualizador en success
sudo ufw status numbered
# Tiene que salir la regla nueva del 10050 solo desde 192.168.60.62
```

## Dar de alta el host

En el PC y desde la carpeta `proyectos` lanzo [alta-zabbix.ps1](../zabbix/alta-zabbix.ps1). Pide el usuario y la contraseña de Zabbix. Crea el grupo `Despliegue continuo` y el host `vm-ubu-web` con la plantilla `Linux by Zabbix agent`, y después sus items y sus triggers. Luego lanzo el script de los dashboards del proyecto 2 con `-Actualizar`. Crea `LAB P7 · Despliegue continuo` y pone la VM en `LAB Resumen`:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\alten-proyecto-07\solucion\zabbix\alta-zabbix.ps1
# Tiene que acabar con ALTA TERMINADA
powershell -NoProfile -ExecutionPolicy Bypass -File .\alten-proyecto-02\solucion\scripts\crear-dashboards.ps1 -Actualizar
# Tiene que salir CREADO en LAB P7 · Despliegue continuo y acabar con TERMINADO
```

El item `Inventario: /salud` es de tipo **HTTP agent**: la petición a https://192.168.60.72/salud la hace el servidor de Zabbix como la haría el PC. No comprueba el certificado porque es autofirmado.

| Trigger | Severidad | Qué detecta |
|---|---|---|
| `Inventario: la web no responde en {HOST.NAME}` | High | El `443` no contesta durante 3 minutos |
| `Inventario: /salud no da ok en {HOST.NAME}` | High | La aplicación no llega a la base o no contesta |
| `Inventario: el contenedor proxy está caído en {HOST.NAME}` | High | `proxy` no está en marcha durante 3 minutos |
| `Inventario: el contenedor app no está sano en {HOST.NAME}` | High | `app` no está `healthy` durante 3 minutos |
| `Inventario: el contenedor db no está sano en {HOST.NAME}` | High | `db` no está `healthy` durante 3 minutos |
| `Inventario: ha fallado el actualizador en {HOST.NAME}` | Average | La última ejecución de [inventario-actualizar.service](../despliegue/inventario-actualizar.service) no acabó bien |
| `Inventario: la aplicación ha cambiado a la versión {ITEM.LASTVALUE}` | Information | Cada despliegue nuevo, para tenerlo en el historial |
| `Inventario: el estado no se actualiza en {HOST.NAME}` | Warning | El archivo lleva más de 5 minutos sin cambiar |

Los de severidad `Average` o mayor los recoge la acción `Aviso por email` del proyecto 2. En el dashboard `LAB P7 · Despliegue continuo` tienen que salir en verde el agente, el HTTPS y los tres contenedores, `/salud` en `ok`, la versión que enseña la página y el actualizador en `success`.

Para ver que Zabbix lo detecta, paro la base con `docker compose stop db`. En unos minutos salen en **Monitoring > Problems** el problema de `db` y el de `/salud`, y me llega el correo. La arranco otra vez con `docker compose start db` y los dos problemas se cierran solos. Con el siguiente despliegue que llegue a `main`, el dashboard cambia de versión y sale el aviso `Information` del cambio.

Siguiente: [PASO 11: Comprobar el proyecto](11-comprobar-proyecto.md)
