# 7 · Backend (API Spring Boot)

## 7.1 Arrancar (script del profe)

```powershell
cd C:\ruta\a\vg-jobs-inteligenciadeportiva
.\scripts\start-backend.ps1
```

El script define `DB_URL`, `DB_USER`, `DB_PASSWORD` y ejecuta
`java -jar backend-api\target\backend-api-2.0.0.jar`.

- API: `http://localhost:8080`
- Swagger: `http://localhost:8080/swagger-ui.html`

> Si tu contraseña de Oracle es distinta, edita las 3 líneas de variables al inicio de `scripts\start-backend.ps1` o expórtalas antes con `script.ps1`.

## 7.2 Endpoints

| Endpoint | Lee de | Pantalla |
|---|---|---|
| `GET /api/jobs` | catálogo de jobs | Trabajos / Jobs Spark |
| `GET /api/datasets` | carpetas de `data/` | Trabajos / Jobs Spark |
| `GET /api/executions` | `runtime/jobs` | Ejecuciones |
| `GET /api/executions/{id}` | una corrida | Detalle de ejecución |
| `POST /api/executions` | lanza un job | Jobs Spark |
| `GET /api/atletas` | `ATHLETE_SUMMARY` | Atletas |
| `GET /api/disciplinas` | `DISCIPLINAS_RESUMEN` | Disciplinas |
| `GET /api/competencias` | `CC_DASHBOARD` | Competencias |
| `GET /api/participacion` | `SP_PARTICIPACION` | Participación |
| `GET /api/dashboard/*` | varias | Dashboard |
| `GET /api/executions/{id}/quality` | `quality.json` | Calidad de datos |
| `GET /api/executions/{id}/rejected` | cuarentena | Calidad de datos |

## 7.3 Probar rápido

```powershell
Invoke-RestMethod http://localhost:8080/api/participacion | Measure-Object
Invoke-RestMethod http://localhost:8080/api/competencias | Measure-Object
```

> `/api/participacion` devuelve ~35.000 filas (~10 MB): no lo abras en el
> "Try it out" de Swagger (el navegador se congela). Usa `Invoke-RestMethod` o el navegador normal.

## 7.4 Nota sobre los endpoints de compañeros

`/api/atletas` y `/api/disciplinas` existen, pero hoy apuntan a tablas que la
carga no crea (`ATHLETE_SUMMARY`, `DISCIPLINAS_RESUMEN`). Ver
[estado del equipo](12-estado-equipo.md) para el detalle y los fixes.
