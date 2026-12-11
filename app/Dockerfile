FROM python:3.13-slim

ARG APP_VERSION=local
ENV PYTHONUNBUFFERED=1 \
    PYTHONDONTWRITEBYTECODE=1 \
    APP_VERSION=${APP_VERSION}

WORKDIR /app

COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt

COPY app.py .

RUN useradd --system --uid 10001 --no-create-home appuser
USER 10001

EXPOSE 8000

CMD ["gunicorn", "--bind", "0.0.0.0:8000", "--workers", "2", "--access-logfile", "-", "app:app"]

# Opciones configuradas:
# ----------------------
# python:3.13-slim -> imagen base pequeña con Python
# ARG APP_VERSION -> la CI pasa el commit y queda guardado en la imagen como variable de entorno
# PYTHONUNBUFFERED=1 -> los logs salen al momento en docker logs
# PYTHONDONTWRITEBYTECODE=1 -> no intenta escribir .pyc en un sistema de archivos de solo lectura
# requirements antes que el código -> la capa de pip se reutiliza si solo cambia app.py
# COPY app.py -> solo entra la aplicación; las pruebas se quedan fuera
# useradd --uid 10001 y USER 10001 -> gunicorn no corre como root; el UID numérico se comprueba sin leer /etc/passwd
# 0.0.0.0:8000 -> escucha en todas las interfaces del contenedor; el puerto no se publica en la VM
# --access-logfile - -> cada petición sale en docker logs
