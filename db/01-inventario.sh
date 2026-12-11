psql -v ON_ERROR_STOP=1 --username "$POSTGRES_USER" --dbname "$POSTGRES_DB" -v app_password="$APP_DB_PASSWORD" <<'EOSQL'
CREATE ROLE inventario_app LOGIN PASSWORD :'app_password';

CREATE TABLE equipos (
    id serial PRIMARY KEY,
    nombre text NOT NULL UNIQUE,
    ip inet NOT NULL,
    sistema text NOT NULL,
    funcion text NOT NULL
);

INSERT INTO equipos (nombre, ip, sistema, funcion) VALUES
    ('pc-windows', '192.168.60.1', 'Windows', 'PC anfitrión con VMware Workstation'),
    ('vm-ubu-web', '192.168.60.72', 'Ubuntu Server 24.04', 'Docker con Nginx, la aplicación y PostgreSQL');

GRANT CONNECT ON DATABASE inventario TO inventario_app;
GRANT SELECT ON equipos TO inventario_app;
EOSQL

# Opciones configuradas:
# ----------------------
# sin shebang ni set -> la imagen de postgres carga el .sh con source si no es ejecutable
# ON_ERROR_STOP=1 -> si falla una sentencia para y el contenedor no arranca a medias
# -v app_password y :'app_password' -> psql mete la contraseña entre comillas; no está escrita en el archivo
# <<'EOSQL' con comillas -> bash no toca el SQL; la variable la sustituye psql
# inventario_app -> usuario de la aplicación, distinto del administrador POSTGRES_USER
# GRANT SELECT -> la aplicación solo lee la tabla; no puede insertar ni borrar
