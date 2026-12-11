# Da de alta vm-ubu-web en Zabbix 7.4 con su API: grupo, host, items y triggers.
# Solo crea lo que falta; no modifica otros hosts. El dashboard lo crea crear-dashboards.ps1 del proyecto 2.
param([pscredential]$Credencial, [string]$Url = 'http://192.168.60.62:8080/api_jsonrpc.php')

$ErrorActionPreference = 'Stop'
$script:token = $null
function Invoke-Zbx($metodo, $params) {
    $cuerpo = @{ jsonrpc = '2.0'; method = $metodo; params = $params; id = 1 } | ConvertTo-Json -Depth 30 -Compress
    $cab = @{}
    if ($script:token) { $cab['Authorization'] = "Bearer $($script:token)" }
    $r = Invoke-WebRequest -UseBasicParsing -Uri $Url -Method Post -ContentType 'application/json-rpc' -Headers $cab -Body ([Text.Encoding]::UTF8.GetBytes($cuerpo)) -TimeoutSec 60
    $j = [Text.Encoding]::UTF8.GetString($r.RawContentStream.ToArray()) | ConvertFrom-Json
    if ($j.error) { throw "$metodo : $($j.error.message) $($j.error.data)" }
    , $j.result
}

if (-not $Credencial) {
    $u = Read-Host 'Usuario de Zabbix (Intro = Admin)'
    if (-not $u) { $u = 'Admin' }
    $Credencial = New-Object pscredential($u, (Read-Host 'Clave de Zabbix (no se ve al escribir)' -AsSecureString))
}
$script:token = Invoke-Zbx 'user.login' @{ username = $Credencial.UserName; password = $Credencial.GetNetworkCredential().Password }

try {
    $h = 'vm-ubu-web'
    $g = Invoke-Zbx 'hostgroup.get' @{ output = @('groupid'); filter = @{ name = @('Despliegue continuo') } }
    if ($g.Count) { $gid = $g[0].groupid } else { $gid = (Invoke-Zbx 'hostgroup.create' @{ name = 'Despliegue continuo' }).groupids[0]; Write-Output 'CREADO  grupo Despliegue continuo' }

    $x = Invoke-Zbx 'host.get' @{ output = @('hostid'); filter = @{ host = @($h) } }
    if ($x.Count) { $hid = $x[0].hostid; Write-Output "YA EXISTE  host $h" }
    else {
        $t = Invoke-Zbx 'template.get' @{ output = @('templateid'); filter = @{ host = @('Linux by Zabbix agent') } }
        if (-not $t.Count) { throw 'No encuentro la plantilla Linux by Zabbix agent' }
        $hid = (Invoke-Zbx 'host.create' @{
                host = $h; groups = @(@{ groupid = $gid }); templates = @(@{ templateid = $t[0].templateid })
                interfaces = @(@{ type = 1; main = 1; useip = 1; ip = '192.168.60.72'; dns = ''; port = '10050' })
            }).hostids[0]
        Write-Output "CREADO  host $h ($hid)"
    }
    $iid = (Invoke-Zbx 'hostinterface.get' @{ output = @('interfaceid'); hostids = @($hid) })[0].interfaceid

    $mapas = @{}
    foreach ($m in @(
            @('Responde', @(@('0', 'No responde'), @('1', 'Responde'))),
            @('Contenedor', @(@('0', 'Caído'), @('1', 'En marcha'))))) {
        $vm = Invoke-Zbx 'valuemap.get' @{ output = @('valuemapid'); hostids = @($hid); filter = @{ name = @($m[0]) } }
        if ($vm.Count) { $mapas[$m[0]] = $vm[0].valuemapid }
        else {
            $lista = @($m[1] | ForEach-Object { @{ value = $_[0]; newvalue = $_[1] } })
            $mapas[$m[0]] = (Invoke-Zbx 'valuemap.create' @{ hostid = $hid; name = $m[0]; mappings = $lista }).valuemapids[0]
        }
    }

    $items = @{}
    foreach ($i in (Invoke-Zbx 'item.get' @{ output = @('itemid', 'key_'); hostids = @($hid) })) { $items[$i.key_] = $i.itemid }
    function Add-Item2($def) {
        if ($items[$def.key_]) { return }
        $def.hostid = $hid
        $items[$def.key_] = (Invoke-Zbx 'item.create' $def).itemids[0]
        Write-Output "CREADO  item $($def.name)"
    }
    $maestro = 'vfs.file.contents[/var/lib/lab-web/estado.json]'
    Add-Item2 @{ name = 'Inventario: estado en JSON'; key_ = $maestro; type = 0; value_type = 4; delay = '1m'; history = '1d'; interfaceid = $iid }
    $dep = @(
        @('Inventario: hora del estado', 'web.epoch', 'epoch', 3, 'unixtime', $null),
        @('Contenedor proxy', 'web.proxy.ok', 'proxy_ok', 3, '', $mapas['Contenedor']),
        @('Contenedor app', 'web.app.ok', 'app_ok', 3, '', $mapas['Contenedor']),
        @('Contenedor db', 'web.db.ok', 'db_ok', 3, '', $mapas['Contenedor']),
        @('Contenedor app: estado', 'web.app.estado', 'app', 1, '', $null),
        @('Contenedor db: estado', 'web.db.estado', 'db', 1, '', $null),
        @('Inventario: versión de la aplicación', 'web.version', 'version', 1, '', $null),
        @('Inventario: última ejecución del actualizador', 'web.actualizador', 'actualizador', 1, '', $null)
    )
    foreach ($d in $dep) {
        $def = @{ name = $d[0]; key_ = $d[1]; type = 18; value_type = $d[3]; master_itemid = $items[$maestro]
            preprocessing = @(@{ type = 12; params = "`$.$($d[2])"; error_handler = 0; error_handler_params = '' }) }
        if ($d[4]) { $def.units = $d[4] }
        if ($d[5]) { $def.valuemapid = $d[5] }
        Add-Item2 $def
    }
    Add-Item2 @{ name = 'HTTPS: responde en el 443'; key_ = 'net.tcp.service[https,{HOST.CONN},443]'; type = 3; value_type = 3; delay = '1m'; interfaceid = $iid; valuemapid = $mapas['Responde'] }
    Add-Item2 @{ name = 'HTTPS: tiempo de respuesta'; key_ = 'net.tcp.service.perf[https,{HOST.CONN},443]'; type = 3; value_type = 0; delay = '1m'; units = 's'; interfaceid = $iid }
    Add-Item2 @{ name = 'Inventario: /salud'; key_ = 'web.salud'; type = 19; value_type = 1; delay = '1m'; interfaceid = $iid
        url = 'https://{HOST.CONN}/salud'; status_codes = '200,503'; verify_peer = 0; verify_host = 0; timeout = '10s'
        preprocessing = @(@{ type = 12; params = '$.estado'; error_handler = 0; error_handler_params = '' }) }

    $ya = @{}
    foreach ($t in (Invoke-Zbx 'trigger.get' @{ output = @('description'); hostids = @($hid) })) { $ya[$t.description] = 1 }
    $trig = @(
        @('Inventario: la web no responde en {HOST.NAME}', 'max(/vm-ubu-web/net.tcp.service[https,{HOST.CONN},443],3m)=0', 4),
        @('Inventario: /salud no da ok en {HOST.NAME}', 'last(/vm-ubu-web/web.salud)<>"ok" or nodata(/vm-ubu-web/web.salud,3m)=1', 4),
        @('Inventario: el contenedor proxy está caído en {HOST.NAME}', 'max(/vm-ubu-web/web.proxy.ok,3m)=0', 4),
        @('Inventario: el contenedor app no está sano en {HOST.NAME}', 'max(/vm-ubu-web/web.app.ok,3m)=0', 4),
        @('Inventario: el contenedor db no está sano en {HOST.NAME}', 'max(/vm-ubu-web/web.db.ok,3m)=0', 4),
        @('Inventario: ha fallado el actualizador en {HOST.NAME}', 'last(/vm-ubu-web/web.actualizador)<>"success"', 3),
        @('Inventario: la aplicación ha cambiado a la versión {ITEM.LASTVALUE}', 'change(/vm-ubu-web/web.version)=1', 1),
        @('Inventario: el estado no se actualiza en {HOST.NAME}', 'now()-last(/vm-ubu-web/web.epoch)>300', 2)
    )
    foreach ($t in $trig) {
        if ($ya[$t[0]]) { continue }
        $def = @{ description = $t[0]; expression = $t[1]; priority = $t[2] }
        if ($t[2] -eq 1) { $def.manual_close = 1 }
        [void](Invoke-Zbx 'trigger.create' $def)
        Write-Output "CREADO  trigger $($t[0])"
    }
    Write-Output 'ALTA TERMINADA'
}
finally { try { [void](Invoke-Zbx 'user.logout' @()) } catch {} }

# Opciones configuradas:
# ----------------------
# Read-Host -AsSecureString -> la contraseña no se ve ni se guarda
# user.logout en finally -> cierra la sesión de la API aunque algo falle
# type 18 con JSONPath -> los items salen de un solo archivo leído una vez por minuto
# type 19 a https://{HOST.CONN}/salud -> la petición la hace el servidor de Zabbix, como la haría el PC
# verify_peer y verify_host a 0 -> el certificado de inventario.lab es autofirmado
# status_codes 200,503 -> con la base caída /salud da 503 y el item lee igual el estado
# change(web.version)=1 en Information -> deja constancia de cada despliegue sin mandar correo
