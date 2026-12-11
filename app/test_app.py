import pytest

import app as aplicacion


@pytest.fixture
def cliente(monkeypatch):
    monkeypatch.setenv("APP_ENTORNO", "pruebas")
    monkeypatch.setenv("APP_VERSION", "0123456789abcdef")
    return aplicacion.app.test_client()


def test_inicio_muestra_equipos_y_entorno(cliente, monkeypatch):
    equipo = {"nombre": "vm-ubu-web", "ip": "192.168.60.72", "sistema": "Ubuntu Server 24.04", "funcion": "Docker"}
    monkeypatch.setattr(aplicacion, "leer_equipos", lambda: [equipo])
    respuesta = cliente.get("/")
    assert respuesta.status_code == 200
    assert "vm-ubu-web" in respuesta.text
    assert "<strong>pruebas</strong>" in respuesta.text
    assert "<code>0123456</code>" in respuesta.text


def test_inicio_escapa_el_html(cliente, monkeypatch):
    equipo = {"nombre": "<script>", "ip": "192.168.60.72", "sistema": "x", "funcion": "x"}
    monkeypatch.setattr(aplicacion, "leer_equipos", lambda: [equipo])
    respuesta = cliente.get("/")
    assert "<script>" not in respuesta.text
    assert "&lt;script&gt;" in respuesta.text


def test_salud_sin_base_de_datos(cliente, monkeypatch):
    def sin_base():
        raise OSError("sin base")

    monkeypatch.setattr(aplicacion, "conectar", sin_base)
    respuesta = cliente.get("/salud")
    assert respuesta.status_code == 503
    assert respuesta.json["base_de_datos"] == "sin conexión"


# Opciones configuradas:
# ----------------------
# monkeypatch.setenv -> cada prueba pone sus variables y las quita al acabar
# monkeypatch.setattr de leer_equipos y conectar -> las pruebas no necesitan PostgreSQL
# <code>0123456</code> -> la página corta la versión a 7 caracteres
# test_inicio_escapa_el_html -> un nombre con HTML sale escapado y no se ejecuta
