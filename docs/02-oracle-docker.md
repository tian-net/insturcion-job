# 2 · Oracle XE en Docker

## 2.1 Levantar el contenedor (imagen oficial 21xe)

```powershell
docker run -d --name oracle-xe `
  -p 1521:1521 -p 5500:5500 `
  -e ORACLE_PWD=Oracle2026* `
  container-registry.oracle.com/database/express:21.3.0-xe
```

> ⚠️ Sin `-p 1521:1521` los jobs y el backend **no podrán conectarse** desde tu máquina.

Alternativa rápida (imagen gvenzl):

```powershell
docker run -d --name oracle-xe `
  -p 1521:1521 `
  -e ORACLE_PASSWORD=Oracle2026* `
  -e APP_USER=bigdata -e APP_USER_PASSWORD=Oracle2026* `
  gvenzl/oracle-xe:21-slim
```

## 2.2 Esperar el arranque

La primera vez tarda entre **3 y 10 minutos**:

```powershell
docker logs -f oracle-xe
# espera el mensaje: DATABASE IS READY TO USE!
```

## 2.3 Prueba de humo

```powershell
# Conexión a la PDB (XEPDB1). OJO: "/XEPDB1" con barra, no ":XE"
docker exec oracle-xe bash -c 'echo "SELECT 1 FROM DUAL;" | sqlplus system/"Oracle2026*"@//localhost:1521/XEPDB1'
```

Debe responder con una fila `1`.

## 2.4 Comandos útiles

```powershell
docker ps                            # ¿está corriendo?
docker stop oracle-xe                # detener (conserva datos del contenedor)
docker start oracle-xe               # iniciar de nuevo
docker logs --tail 20 oracle-xe      # ver estado
docker rm -f oracle-xe               # eliminar (pierdes las tablas)
```

## 2.5 Notas

- La base de trabajo es el **PDB `XEPDB1`**: `jdbc:oracle:thin:@//localhost:1521/XEPDB1`.
- El usuario `SYSTEM` se usa en todos los scripts del curso.
- Las tablas del proyecto se crean **automáticamente** la primera vez que se ejecuta el job de carga (`ensureTable`). No necesitas un `setup.sql`.
- Para persistir datos entre recreaciones del contenedor, agrega `-v oracle-data:/opt/oracle/oradata`.
