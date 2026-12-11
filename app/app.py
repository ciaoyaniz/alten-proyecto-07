import logging
import os

import psycopg
from flask import Flask, jsonify, render_template_string

app = Flask(__name__)
app.json.ensure_ascii = False

logging.basicConfig(level=logging.INFO, format="%(asctime)s %(levelname)s %(message)s")
log = logging.getLogger("inventario")

PAGINA = """<!doctype html>
<html lang="es">
<head>
<meta charset="utf-8">
<title>Inventario · {{ entorno }}</title>
<style>
body { font-family: sans-serif; margin: 2rem; color: #222; }
table { border-collapse: collapse; }
th, td { border: 1px solid #ccc; padding: .4rem .8rem; text-align: left; }
th { background: #f2f2f2; }
</style>
</head>
<body>
<h1>Inventario de equipos</h1>
<p>Entorno: <strong>{{ entorno }}</strong> · Versión: <code>{{ version }}</code></p>
{% if error %}
<p>{{ error }}</p>
{% else %}
<table>
<tr><th>Nombre</th><th>IP</th><th>Sistema</th><th>Función</th></tr>
{% for e in equipos %}
<tr><td>{{ e.nombre }}</td><td>{{ e.ip }}</td><td>{{ e.sistema }}</td><td>{{ e.funcion }}</td></tr>
{% endfor %}
</table>
{% endif %}
</body>
</html>
"""


def conectar():
    return psycopg.connect(
        host=os.environ["DB_HOST"],
        port=os.environ.get("DB_PORT", "5432"),
        dbname=os.environ["DB_NAME"],
        user=os.environ["DB_USER"],
        password=os.environ["DB_PASSWORD"],
        connect_timeout=5,
    )


def leer_equipos():
    with conectar() as conn:
        with conn.cursor() as cur:
            cur.execute("SELECT nombre, host(ip), sistema, funcion FROM equipos ORDER BY id")
            filas = cur.fetchall()
    return [
        {"nombre": n, "ip": ip, "sistema": s, "funcion": f}
        for n, ip, s, f in filas
    ]


@app.get("/")
def inicio():
    datos = {
        "entorno": os.environ.get("APP_ENTORNO", "sin definir"),
        "version": os.environ.get("APP_VERSION", "local")[:7],
    }
    try:
        return render_template_string(PAGINA, equipos=leer_equipos(), error=None, **datos)
    except Exception as error:
        log.error("SELECT fallido: %s", error)
        return render_template_string(PAGINA, equipos=[], error="No se pudo consultar la base de datos", **datos), 503


@app.get("/salud")
def salud():
    try:
        with conectar() as conn:
            conn.execute("SELECT 1")
    except Exception as error:
        log.error("Comprobación de salud fallida: %s", error)
        return jsonify(estado="degradado", base_de_datos="sin conexión"), 503
    return jsonify(estado="ok", base_de_datos="ok")


# Opciones configuradas:
# ----------------------
# APP_ENTORNO -> la variable de entorno que pide la consigna; sale en la página
# APP_VERSION[:7] -> los 7 primeros caracteres del commit con el que se construyó la imagen
# render_template_string -> Jinja escapa los valores y una fila con HTML no rompe la página
# os.environ[...] en conectar() -> si falta una variable de la base falla la petición y no el arranque
# connect_timeout=5 -> sin respuesta de PostgreSQL corta a los 5 segundos
# host(ip) -> la IP como texto sin la máscara; ip::text la daría como 192.168.60.72/32
# 503 en / y /salud -> Nginx y el healthcheck ven que la base no responde
# ensure_ascii = False -> los acentos salen tal cual en el JSON
