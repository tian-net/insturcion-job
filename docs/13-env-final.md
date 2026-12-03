# 13 · Configuración final del `.env` (incluye AWS temporal)

Hay **dos** archivos `.env` (uno por proyecto). Las plantillas están en la carpeta [`env/`](../env) de este repo.

---

## 13.1 Repo de jobs — `vg-jobs-inteligenciadeportiva\.env`

```powershell
Copy-Item env\vg-jobs.env.example C:\...\vg-jobs-inteligenciadeportiva\.env
notepad C:\...\vg-jobs-inteligenciadeportiva\.env
```

Contenido recomendado para el final **sin S3** (rápido y sin depender de AWS):

```dotenv
DB_URL=jdbc:oracle:thin:@//localhost:1521/XEPDB1
DB_USER=SYSTEM
DB_PASSWORD=Oracle2026*
S3_UPLOAD_ENABLED=false
S3_BUCKET=
S3_PREFIX=
AWS_REGION=us-east-1
AWS_ACCESS_KEY_ID=
AWS_SECRET_ACCESS_KEY=
AWS_SESSION_TOKEN=
```

Cargar en la sesión (script del profe):

```powershell
cd C:\...\vg-jobs-inteligenciadeportiva
.\script.ps1
```

> `run-*.ps1`, `start.ps1` y `start-backend.ps1` leen estas variables (o definen las suyas: mantén las dos fuentes iguales).

---

## 13.2 Repo web — `vg-web-inteligenciadeportiva\.env`

```powershell
Copy-Item env\vg-web.env.example C:\...\vg-web-inteligenciadeportiva\.env
```

```dotenv
VITE_API_BASE_URL=http://localhost:8080
VITE_PROXY_TARGET=http://localhost:8080
VITE_SWAGGER_URL=http://localhost:8080/swagger-ui.html
```

> **Sin `VITE_API_BASE_URL` la web muestra datos simulados.** Reinicia `npm run dev` tras cambiar el archivo.

---

## 13.3 AWS con cuenta personal (credenciales temporales)

En cuentas personales lo normal es usar **credenciales temporales**: incluyen
`AWS_SESSION_TOKEN` y **caducan** (minutos u horas). Al caducar, los jobs fallan
en la etapa EXPORT con `ExpiredToken` o `The security token included in the request is invalid`.

### Opción A — sin S3 (recomendada para el final)

```dotenv
S3_UPLOAD_ENABLED=false
```

Los jobs publican solo en `runtime/jobs/<runId>/`. La web lee de Oracle, así que
**no necesitas AWS** para demostrar la cadena completa.

También puedes forzarlo por corrida:

```powershell
.\scripts\run-participacion.ps1 -LocalOnly
```

### Opción B — con S3 y credenciales temporales

1. Obtén las credenciales temporales (según tu método):

   | Método | Cómo obtenerlas |
   |---|---|
   | AWS CloudShell | `aws configure export-credentials --format env` → imprime `AWS_ACCESS_KEY_ID`, `AWS_SECRET_ACCESS_KEY`, `AWS_SESSION_TOKEN` |
   | IAM Identity Center (SSO) | `aws sso login` y luego `aws configure export-credentials --profile <perfil> --format env` |
   | AWS Academy / Vocareum Learner Lab | Botón **AWS Details → Show** → copia las 3 líneas |
   | STS manual | `aws sts get-session-token --duration-seconds 3600` (con MFA si aplica) |

2. Pégalas en el `.env`:

   ```dotenv
   S3_UPLOAD_ENABLED=true
   S3_BUCKET=tu-bucket
   S3_PREFIX=tu-prefijo
   AWS_REGION=us-east-1
   AWS_ACCESS_KEY_ID=ASIA...
   AWS_SECRET_ACCESS_KEY=...
   AWS_SESSION_TOKEN=...
   ```

3. Vuelve a ejecutar `.\script.ps1` y corre el job.

⚠️ Cuando caduquen, repite el paso 1 y actualiza el `.env`. **No las commitees nunca.**

---

## 13.4 Seguridad (criterio de secretos)

- El `.env` del repo de jobs está **versionado como plantilla vacía** (el revisor ve valores en blanco ✔).
- Tus credenciales reales viven **solo en tu copia local**. En este equipo está protegido con `skip-worktree`.
- El `.env` del repo web está en `.gitignore`.
- Nunca ejecutes `git add .env` con valores reales.

---

## 13.5 Checklist final

| # | Comprobación | Comando |
|---|---|---|
| 1 | Contenedor Oracle arriba | `docker ps --filter "name=oracle-xe"` |
| 2 | Variables cargadas | `.\script.ps1` y luego `echo $env:DB_URL` |
| 3 | Backend responde | `Invoke-RestMethod http://localhost:8080/api/jobs` |
| 4 | Endpoint de tu pantalla | `(Invoke-RestMethod http://localhost:8080/api/participacion).Count` |
| 5 | Web con datos reales | `http://localhost:5173` → Participación |
| 6 | S3 (si aplica) | `echo $env:S3_UPLOAD_ENABLED` y revisar `result.json` de la corrida |
