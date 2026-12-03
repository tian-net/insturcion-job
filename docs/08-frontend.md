# 8 · Frontend (React + Vite)

## 8.1 Configurar `.env`

En `vg-web-inteligenciadeportiva\.env` (copiar de `.env.example`):

```dotenv
VITE_API_BASE_URL=http://localhost:8080
VITE_PROXY_TARGET=http://localhost:8080
VITE_SWAGGER_URL=http://localhost:8080/swagger-ui.html
```

## 8.2 Arrancar (script del profe)

```powershell
cd C:\ruta\a\vg-web-inteligenciadeportiva
.\start-frontend.ps1        # banner + npm run dev
# o
.\start.ps1                 # equivalente
```

Abre `http://localhost:5173`.

## 8.3 Pantallas y de dónde sale su dato

| Pantalla (sidebar) | Endpoint | Tabla Oracle | Estado |
|---|---|---|---|
| **Participación** | `/api/participacion` | `SP_PARTICIPACION` | ✅ Funciona (US5) |
| **Competencias** | `/api/competencias` | `CC_DASHBOARD` | ✅ Funciona |
| **Atletas** | `/api/atletas` | `ATHLETE_SUMMARY` | ⚠️ Pendiente (ver estado del equipo) |
| **Disciplinas** | `/api/disciplinas` | `DISCIPLINAS_RESUMEN` | ⚠️ Pendiente (ver estado del equipo) |
| Dashboard / Resultados / Reportes | `/api/dashboard/*` o datos locales | varias | Mixto |
| Jobs Spark / Trabajos / Ejecuciones / Calidad | `/api/jobs`, `/api/executions`, ... | `runtime/jobs` | ✅ Funciona |
| Agente IA | datos locales + backend | — | ✅ Funciona |

## 8.4 Prueba visual (Participación)

1. Sidebar → **Participación** (entre Competencias y Resultados).
2. KPI **"Participaciones total"** debe mostrar el número real (p. ej. 35.432).
3. Tabla con deportista, disciplina, competencia, periodo, país, posición, puntaje y condición.
4. Filtros (disciplina/periodo/condición/búsqueda) y gráficos funcionando.

> Si ves pocas filas con nombres de ejemplo, la web está usando el **mock**:
> falta el `.env` con `VITE_API_BASE_URL` o el backend no está corriendo.

## 8.5 Comandos de desarrollo

```powershell
npm run dev       # servidor de desarrollo
npm run build     # build de producción
npm run test      # pruebas unitarias
npm run test:e2e  # pruebas de navegador (Playwright)
```
