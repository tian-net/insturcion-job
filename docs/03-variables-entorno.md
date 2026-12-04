# 3 · Variables de entorno — estilo `.env` + `script.ps1`

El proyecto usa un archivo **`.env` en la raíz del repo de jobs** y el script
`script.ps1` que lo carga en la sesión de PowerShell (igual que en clase).

## 3.1 Crear/editar el `.env`

Archivo: `vg-jobs-inteligenciadeportiva\.env`

```dotenv
# Oracle XE (Docker)
DB_URL=jdbc:oracle:thin:@//localhost:1521/XEPDB1
DB_USER=SYSTEM
DB_PASSWORD=Oracle2026*

# Opcional — publicación a S3 desde los jobs
S3_UPLOAD_ENABLED=false
S3_BUCKET=
S3_PREFIX=

# Opcional — AWS (solo si S3_UPLOAD_ENABLED=true)
AWS_REGION=
AWS_ACCESS_KEY_ID=
AWS_SECRET_ACCESS_KEY=
AWS_SESSION_TOKEN=
```

> `.env` contiene credenciales: **nunca** se commitea con valores reales.
> El repo trae `.env.example` como plantilla; el `.env` real está en `.gitignore`.
>
> ⚠️ Toda línea no comentada debe ser `NOMBRE=valor`. Una línea decorativa con `=`
> sin nombre hace que `script.ps1` falle con "La longitud de la cadena no puede ser cero".

## 3.2 Cargarlo en la sesión (el script del profe)

```powershell
cd C:\ruta\a\vg-jobs-inteligenciadeportiva
.\script.ps1
```

`script.ps1` recorre el `.env` y define cada variable en el proceso actual.
Los scripts `run-*.ps1` y `start.ps1` también lo invocan automáticamente.

## 3.3 Variables para el frontend

Archivo: `vg-web-inteligenciadeportiva\.env` (cópialo de `.env.example`)

```dotenv
VITE_API_BASE_URL=http://localhost:8080
VITE_PROXY_TARGET=http://localhost:8080
VITE_SWAGGER_URL=http://localhost:8080/swagger-ui.html
```

| Variable | Uso |
|---|---|
| `VITE_API_BASE_URL` | URL base del backend. **Sin ella la web usa datos simulados** |
| `VITE_PROXY_TARGET` | Proxy de Vite para `/api/` en desarrollo |
| `VITE_SWAGGER_URL` | Enlace a Swagger en la barra lateral |

## 3.4 Tabla resumen

| Variable | Requerida | Dónde |
|---|---|---|
| `DB_URL` | Sí | carga/lectura Oracle, backend |
| `DB_USER` | Sí | ídem |
| `DB_PASSWORD` | Sí | ídem |
| `SPARK_LOCAL_IP` | Recomendada | jobs (evita cuelgues) |
| `RUN_ID` | Opcional | jobs (nombre de la corrida) |
| `S3_*` / `AWS_*` | Opcional | jobs (publicación S3) |
| `VITE_API_BASE_URL` | Sí (web) | frontend |
| `VITE_PROXY_TARGET` | Recomendada | frontend (dev) |
| `VITE_SWAGGER_URL` | Opcional | frontend (enlace docs) |
