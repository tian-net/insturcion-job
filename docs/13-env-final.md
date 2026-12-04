# 13 · Configuración final del `.env` (Oracle remoto + AWS temporal)

Hay **dos** archivos `.env` (uno por proyecto). Las plantillas están en la carpeta [`env/`](../env).

---

## 13.1 Repo de jobs — `vg-jobs-inteligenciadeportiva\.env`

Configuración final (el curso trabaja ahora contra el **Oracle remoto**):

```dotenv
# Oracle remoto del curso
DB_URL=jdbc:oracle:thin:@//169.58.212.179:1521/XEPDB1
DB_USER=ASE242S5_T03
DB_PASSWORD=<contraseña del curso>

# Publicación directa de los jobs a Oracle
ORACLE_JDBC_ENABLED=true
ORACLE_JDBC_URL=jdbc:oracle:thin:@//169.58.212.179:1521/XEPDB1
ORACLE_USER=ASE242S5_T03
ORACLE_PASSWORD=<contraseña del curso>

# Publicación a S3
S3_UPLOAD_ENABLED=true
S3_BUCKET=vg-bigdata-medallion-freddyqb-2026
S3_PREFIX=freddy
AWS_REGION=us-east-1
AWS_ACCESS_KEY_ID=<pegar>
AWS_SECRET_ACCESS_KEY=<pegar>
AWS_SESSION_TOKEN=<pegar>
```

### Qué es necesario y qué no

| Variable | ¿Necesaria? | Por qué |
|---|---|---|
| `DB_URL` / `DB_USER` / `DB_PASSWORD` | ✅ Sí | Backend y `job-carga-oracle` / `job-lectura-oracle` |
| `ORACLE_JDBC_ENABLED` | Opcional (recomendado `true`) | Publicación directa de los jobs a Oracle |
| `ORACLE_JDBC_URL` / `ORACLE_USER` / `ORACLE_PASSWORD` | Si `ORACLE_JDBC_ENABLED=true` | Conexión JDBC de los jobs |
| `ORACLE_TABLE_PREFIX` | ❌ No | Default: vacío |
| `ORACLE_BATCH_SIZE` | ❌ No | Default: 500 |
| `S3_UPLOAD_ENABLED` | Opcional | `false` si no quieres/publicas a S3 |
| `S3_BUCKET` | Si `S3_UPLOAD_ENABLED=true` | Bucket destino |
| `S3_PREFIX` | ❌ Opcional | Default: `vallegrande` |
| `AWS_REGION` | Si `S3_UPLOAD_ENABLED=true` | Región del bucket |
| `AWS_ACCESS_KEY_ID` / `AWS_SECRET_ACCESS_KEY` / `AWS_SESSION_TOKEN` | Si `S3_UPLOAD_ENABLED=true` | Credenciales temporales |

### Al clonar el proyecto por primera vez

1. El `.env` **ya no se versiona**: `develop` lo eliminó del repo y lo agregó a `.gitignore`.
   Cópialo de [`env/vg-jobs.env.example`](../env/vg-jobs.env.example) (o de `.env.example`)
   y completa los valores.
2. Pega tus credenciales AWS (temporales) y, si quieres, tu bucket y prefijo.
3. Como el archivo está ignorado por git, tus credenciales quedan **solo en tu copia local**;
   ya no necesitas `git update-index --skip-worktree`.

> ⚠️ Toda línea del `.env` que no sea un comentario debe tener la forma `NOMBRE=valor`.
> Si una línea decorativa contiene `=` sin nombre (p. ej. ` ==========`), `script.ps1`
> falla con **"La longitud de la cadena no puede ser cero"**. Coméntala con `#`.

4. Carga las variables y verifica:

```powershell
.\script.ps1
echo $env:DB_URL
echo $env:S3_BUCKET
```

---

## 13.2 Repo web — `vg-web-inteligenciadeportiva\.env`

```dotenv
VITE_API_BASE_URL=http://localhost:8080
VITE_PROXY_TARGET=http://localhost:8080
VITE_SWAGGER_URL=http://localhost:8080/swagger-ui.html
```

> **Sin `VITE_API_BASE_URL` la web usa datos simulados.** Reinicia `npm run dev` tras cambiar el archivo.

---

## 13.3 AWS con cuenta personal (credenciales temporales)

Las credenciales temporales incluyen `AWS_SESSION_TOKEN` y **caducan**. Al caducar,
la publicación S3 falla con `ExpiredToken` o `The security token included in the request is invalid`.

### Obtenerlas

| Método | Cómo |
|---|---|
| AWS CloudShell | `aws configure export-credentials --format env` |
| IAM Identity Center (SSO) | `aws sso login` + `aws configure export-credentials --profile <perfil> --format env` |
| AWS Academy / Vocareum | **AWS Details → Show** → copiar las 3 líneas |
| STS | `aws sts get-session-token --duration-seconds 3600` |

### Si caducaron y no quieres renovarlas ya

```dotenv
S3_UPLOAD_ENABLED=false
```

o por corrida:

```powershell
.\scripts\run-participacion.ps1 -LocalOnly
```

La cadena web **no depende de S3**: los jobs publican en `runtime/jobs` y la carga
escribe en Oracle. S3 es evidencia adicional.

---

## 13.4 Seguridad (criterio de secretos)

- El `.env` del repo de jobs está **ignorado** por git (`.gitignore`) y ya no se versiona.
- El `.env` del repo web también está en `.gitignore`.
- Nunca ejecutes `git add -f .env` con valores reales.
- Usa credenciales AWS temporales y rótalas; no compartas tu `.env`.

---

## 13.5 Checklist final

| # | Comprobación | Comando |
|---|---|---|
| 1 | Oracle remoto accesible | `docker` no aplica; prueba el backend o `sqlplus` al host remoto |
| 2 | Variables cargadas | `.\script.ps1` y `echo $env:DB_URL` |
| 3 | Backend responde | `Invoke-RestMethod http://localhost:8080/api/jobs` |
| 4 | Endpoint de la pantalla | `(Invoke-RestMethod http://localhost:8080/api/participacion).Count` |
| 5 | Web con datos reales | `http://localhost:5173` → Participación |
| 6 | S3 (si aplica) | `echo $env:S3_UPLOAD_ENABLED` + revisar `result.json` de la corrida |
