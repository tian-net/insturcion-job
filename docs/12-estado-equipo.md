# 12 · Estado del equipo (diciembre 2026)

Cadena completa por integrante: **job → gold → carga → tabla Oracle → endpoint → pantalla web**.

| Integrante | Job (JobType) | Tablas Oracle | Endpoint | Pantalla | Estado |
|---|---|---|---|---|---|
| Freddy (US5) | `job-sports-participation` (`PARTICIPACION_DEPORTIVA`) | `SP_*` (4) | `/api/participacion` | Participación | ✅ Completo y verificado (35.432 filas, idempotente) |
| Ciro (US3) | `job-competition-classification` (`CLASIFICACION_COMPETENCIA`) | `CC_*` (5) | `/api/competencias` | Competencias | ✅ Funciona |
| Tatiana (US4) | `job-discipline-analysis` (`ANALISIS_DISCIPLINA`) | `DA_*` (4) | `/api/disciplinas` | Disciplinas | ⚠️ Endpoint apunta a `DISCIPLINAS_RESUMEN` (ver fix) |
| Fabrizio (US4) | `job-athlete-performance` (`RENDIMIENTO_ATLETA`) | `AP_*` (6, hoy no se crean) | `/api/atletas` | Atletas | ⚠️ Mapeo de carga desactualizado (ver fix) |
| Nayeli (US6) | `job-cobertura-programas` (`COBERTURA_PROGRAMAS`) | — | — | Reportes (datos locales) | ⚪ Sin mapeo de carga Oracle |
| US2 | `job-procesamiento-datos` (`PROCESAMIENTO_DATOS`) | — | — | — | ⚪ Sin mapeo de carga Oracle |

## Detalle de los pendientes (para reenviar a cada integrante)

### Tatiana — Disciplinas

- **Problema 1:** `SqlQueries.DISCIPLINAS_LIST` hace `FROM DISCIPLINAS_RESUMEN`,
  pero la carga crea `DA_DISCIPLINAS_RESUMEN`.
- **Problema 2:** la query selecciona 16 columnas, pero el mapa de carga solo
  crea 5 (`DISCIPLINA_ID, DISCIPLINA, TOTAL_ATLETAS, TOTAL_COMPETENCIAS, PUNTAJE_PROMEDIO`).
- **Fix:** apuntar el endpoint a `DA_DISCIPLINAS_RESUMEN` y ampliar la `TargetTable`
  del job de carga con todas las columnas que su Gold publica y el endpoint necesita.

### Fabrizio — Atletas

- **Problema 1:** la carga busca archivos en español (`rendimiento.parquet`,
  `atletas_resumen.parquet`, ...) pero su job publica `performance.parquet`,
  `athlete_summary.parquet`, `discipline_summary.parquet`, `priority_followup.parquet`.
  Resultado: no se crea ninguna tabla `AP_*`.
- **Problema 2:** su endpoint lee `ATHLETE_SUMMARY`, tabla que nada crea.
- **Fix:** actualizar `TABLES_ATHLETE_PERFORMANCE` (archivos y columnas reales) y
  crear `ATHLETE_SUMMARY` con las columnas que usa el endpoint.

### Nayeli — Cobertura

- `COBERTURA_PROGRAMAS` no está en `TABLES_BY_JOB` del job de carga.
- Si su pantalla necesita Oracle, debe agregar su sección de `TargetTable` + registro
  en el mapa y alinear su endpoint. Su vista de Reportes usa datos locales, así que
  no es bloqueante para la web.

## Regla de oro de la cadena

```
El job publica:   gold/<archivo>.parquet  con columnas X
La carga debe:    TargetTable(<archivo real>, columnas X)   ← nombre y columnas EXACTAS
El MERGE debe:    usar las columnas X en MAYÚSCULAS (las crea ensureTable)
El endpoint debe: SELECT ... FROM <tabla que esa carga crea>
```

Un solo eslabón descuadrado = pantalla vacía aunque todo compile.
