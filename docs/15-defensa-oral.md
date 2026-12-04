# 15 · Guía de defensa — carga, lectura, mi job y conexión back↔front

Material para explicar al evaluador **cómo funciona cada criterio** y responder preguntas.
Acompaña a [`14-job-carga-y-lectura.md`](14-job-carga-y-lectura.md).

---

## A · Guion de demostración (5 minutos)

1. **Mostrar el job de análisis** (el mío: participación):
   ```powershell
   .\scripts\run-participacion.ps1 -RunId "demo-final"
   ```
   Explicar: 7 etapas, 35.432 participaciones, 452 rechazos (0,79 %), salida en `runtime\jobs\demo-final\gold`.

2. **Mostrar el job de carga**:
   ```powershell
   .\script.ps1
   java -jar spark-worker\job-carga-oracle\target\job-carga-oracle.jar runtime\jobs\demo-final runtime\carga
   ```
   Explicar: detección de jobType, tablas creadas solas, MERGE idempotente, auditoría `CARGAS`.
   Mostrar el conteo en Oracle y re-ejecutar para demostrar `0 insertadas / N actualizadas`.

3. **Mostrar el job de lectura**:
   ```powershell
   java -jar spark-worker/job-lectura-oracle/target/job-lectura-oracle.jar PARTICIPACION_DEPORTIVA runtime\lectura
   ```
   Explicar: lee de Oracle con Spark JDBC y exporta CSV + Parquet (verificación).

4. **Mostrar backend + frontend**:
   ```powershell
   .\scripts\start-backend.ps1        # 8080
   # otra terminal, repo web:
   .\start-frontend.ps1               # 5173
   ```
   Abrir **Participación** y mostrar KPIs/tabla reales. Mostrar el endpoint en Swagger.

---

## B · Criterio: job de carga a Oracle

**Explicación de 30 segundos:**
> "El job de carga toma la carpeta de una corrida ya publicada (`runtime/jobs/<runId>`),
> lee su `result.json` para saber qué tipo de job es, y escribe sus tablas Gold en Oracle
> con `MERGE INTO`. Las tablas se crean automáticamente, cada fila lleva el `EJECUCION_ID`
> de la corrida y la tabla `CARGAS` audita cuántas filas se insertaron o actualizaron.
> Es idempotente: si vuelvo a cargar la misma corrida no duplica nada."

**Preguntas probables y respuestas:**

| Pregunta | Respuesta |
|---|---|
| ¿Qué pasa si la tabla no existe? | `ensureTable` la crea con DDL derivado de la definición del `TargetTable` (columna en mayúsculas + tipo Oracle). |
| ¿Cómo evitas duplicados? | `MERGE INTO` con llave natural (`ATLETA_ID+COMPETENCIA_ID+PERIODO`); re-ejecutar actualiza, no inserta. |
| ¿Cómo sabes cuántas insertaste vs actualizaste? | `FECHA_CREACION` solo se llena en INSERT y `FECHA_ACTUALIZACION` en UPDATE; `LoadAudit` cuenta por esas columnas y registra en `CARGAS`. |
| ¿Por qué Parquet como fuente? | Ya viene tipado y Spark lo lee en paralelo; evita castear strings. |
| ¿Cómo escribes sin colgar Oracle? | `foreachPartition` → una conexión por partición, `addBatch`/`executeBatch` cada 500 filas, `commit` por partición. |
| ¿Qué pasa si una tabla falla? | El job aborta con error y no marca la corrida como cargada; como el MERGE es idempotente, se puede reintentar. |
| ¿De dónde salen las credenciales? | Variables de entorno `DB_URL/DB_USER/DB_PASSWORD` (`.env` + `script.ps1`). Nada hardcodeado. |
| ¿Qué Oracle usas? | Oracle 21 XE (Docker, puerto 1521, PDB `XEPDB1`) o el VPS con el mismo JDBC. |
| ¿Qué pasa si el jobType no está mapeado? | Falla con `JobType no soportado para carga Oracle` (el mapa está en `Constants.TABLES_BY_JOB`). |
| ¿Cómo verificas la carga? | Consola (`N insertadas`), `runtime\carga\result.json`, `SELECT COUNT(*)` y tabla `CARGAS`. |

---

## C · Criterio: job de lectura desde Oracle

**Explicación de 30 segundos:**
> "El job de lectura hace lo inverso: recibe el jobType y la carpeta de salida, lee esas
> tablas desde Oracle con `spark.read().jdbc` (lectura distribuida), limpia columnas de
> auditoría y tipos (`Decimal` → `long`/`double`), y las publica como CSV + Parquet.
> Sirve para verificar la carga y consumir datos sin re-ejecutar el pipeline."

**Preguntas probables y respuestas:**

| Pregunta | Respuesta |
|---|---|
| ¿Para qué sirve si los datos ya están en Oracle? | Verificación de la carga y exportación para otros consumidores (frontend/reportes) sin re-ejecutar Spark completo. |
| ¿Cómo lees de Oracle? | `spark.read().jdbc(url, tabla, propiedades)` con el driver `ojdbc11` y credenciales por entorno. |
| ¿Cómo manejas los tipos? | `Transformer.toFileFormat`: quita `FECHA_CREACION/FECHA_ACTUALIZACION/EJECUCION_ID`, convierte `DecimalType` a `long`/`double` y pasa nombres a minúsculas. |
| ¿Qué tablas puede leer? | Las mapeadas por jobType: `PARTICIPACION_DEPORTIVA`, `ANALISIS_DISCIPLINA`, `RENDIMIENTO_ATLETA`, `CLASIFICACION_COMPETENCIA`. |
| ¿Cómo compruebas que coincide? | `COUNT(*)` en Oracle vs filas leídas (`rowsByTable` en el `result.json` del job de lectura). |

---

## D · Criterio: mi job (caso del proyecto — participación deportiva)

**Explicación de 30 segundos:**
> "Mi job implementa US5: consolidar la participación de deportistas por disciplina,
> ubicación y periodo. Lee seis fuentes reales (RENADE clubes, ligas, DECAN, PAD y eventos
> internacionales), las normaliza al esquema canónico y ejecuta las siete etapas Medallion.
> Produce seis tablas Gold, con control de calidad (452 rechazos, 0,79 %), aislamiento por
> `runId` y publicación local, en S3 y en Oracle."

**Datos para citar:** 35.432 participaciones · 8.056 atletas · 83 disciplinas · 5.315 competencias · 460 filas periodo·disciplina · 2.161 ubicación·disciplina.

| Pregunta | Respuesta |
|---|---|
| ¿Qué etapas tiene? | Bronze (lectura real), Validation (tipos/reglas/duplicados), Quarantine (rechazos con motivo), Silver (tipado), Quality Gate (tolerancia), Gold (indicadores), Export (CSV/Parquet/S3/Oracle). |
| ¿Qué indicadores calcula? | `registered_athletes`, `active_athletes`, `activity_ratio`, `classification_rate`, condición (ELITE/REGULAR/EN_RIESGO/PENDIENTE), `average_score`, `median/max/min`, ranking por disciplina, y resumen global. |
| ¿Cómo controlas la calidad? | Tolerancia 0,05 por tabla; si se supera, el gate bloquea y no publica Gold; las filas inválidas quedan en cuarentena con tabla, fila, clave y motivo. |
| ¿Casos límite? | Dataset vacío sin NaN/infinito (`try_divide` + `coalesce`), atleta sin participaciones = `PENDIENTE`, duplicados deduplicados, nulos filtrados antes de cruzar. |
| ¿Cómo aíslas cada corrida? | `RunIsolation`: `output/<runId>` exclusivo; si el runId existe, falla (no sobrescribe). |
| ¿Qué reutilizas? | De `spark-core`: pipeline, `QuarantineStep`, `SilverStep`, `QualityGateStep`, `GoldStep`, `ExportStep`, publishers. De `spark-sports`: validadores por tabla, `ValidationStep`, `SportsSteps`. |
| ¿Qué es propio del job? | El adaptador Bronze de las fuentes reales (`RealSourcesBronzeStep`, `CanonicalMapper`, `RenadeSources`) y la analítica Gold (`SportParticipationAnalytics` y builders). |
| ¿Cómo lo pruebas? | 3 tests Gold (datos controlados, dataset vacío, nulos/duplicados) + integración + aislamiento. |

---

## E · Conexión backend ↔ frontend (lo que más preguntan)

**Explicación de 30 segundos:**
> "El frontend nunca habla con Oracle. Llama al backend por HTTP: `GET /api/participacion`.
> El backend es Spring Boot (WebFlux); el controlador delega en un servicio que ejecuta
> en un hilo de bloqueo (`boundedElastic`) y este llama al repositorio con `JdbcTemplate`,
> que hace el `SELECT` en Oracle. El resultado se devuelve como JSON y el frontend lo
> pinta en la vista Participación."

**Cadena completa:**
```
Oracle (SP_PARTICIPACION)
   ▲ JdbcTemplate + SQL (SqlQueries.PARTICIPACION_LIST)
OracleDashboardRepository  →  DashboardService (Mono)  →  ParticipacionRest (@RestController)
   │ HTTP JSON (http://localhost:8080/api/participacion)
React: fetch → hook useParticipation → ParticipationPage (KPIs + tabla + filtros + gráficos)
```

**Preguntas probables y respuestas:**

| Pregunta | Respuesta |
|---|---|
| ¿Cómo se configura la URL del backend? | `VITE_API_BASE_URL` en el `.env` del frontend (o el proxy de Vite `/api` → 8080). Sin ella, la web usa datos simulados. |
| ¿Por qué no lee la web directo de Oracle? | Seguridad: el navegador no debe tener credenciales de BD; además el backend centraliza reglas, CORS y formato. |
| ¿Qué endpoint usa tu pantalla? | `GET /api/participacion` → `SELECT ... FROM SP_PARTICIPACION`. |
| ¿Qué devuelve? | JSON (lista) con claves en minúsculas: `atleta_id, atleta, competencia_id, disciplina, pais, periodo, posicion, puntaje, condicion`. |
| ¿Cómo maneja errores? | `request()` valida HTTP y content-type; los errores llegan al `AsyncView/Notice`; si el backend está caído, mensaje claro. |
| ¿Cómo se actualiza la vista? | El hook `useParticipation` carga con `useAsync` y expone KPIs/filtros; se puede refrescar con el botón "Actualizar". |
| ¿Cómo pruebas la conexión? | `Invoke-RestMethod http://localhost:8080/api/participacion`, Swagger (`/swagger-ui.html`) y la pantalla en `http://localhost:5173`. |
| ¿Qué pasa si no hay datos? | El endpoint devuelve `[]`; la vista muestra su estado vacío (y en Disciplinas hay un fallback CSV local, solo para esa pantalla). |
| ¿CORS? | Configurado en el backend (`CorsConfig`) para el origen de desarrollo. |

---

## F · Preguntas transversales (pueden caer en cualquier criterio)

| Pregunta | Respuesta |
|---|---|
| ¿Dónde están las credenciales? | Solo en el `.env` local / variables de entorno; el repo versiona plantillas sin secretos. |
| ¿Qué pasa si Oracle está caído? | El backend responde vacío/error controlado (no rompe la app); los jobs fallan con mensaje claro. |
| ¿Cómo demuestras trazabilidad? | `run.json` (runId), `events.jsonl` (una línea por etapa), `result.json`, `quality.json`, `CARGAS`. |
| ¿Cómo replicas todo? | `.\scripts\run-participacion.ps1` → `job-carga-oracle` → `.\scripts\start-backend.ps1` → `.\start-frontend.ps1`. |
| ¿Por qué Oracle 21 XE en Docker? | Entorno reproducible, mismo motor que el VPS, puerto 1521, PDB `XEPDB1`. |
| ¿Qué mejorarías? | Paginación del endpoint (hoy devuelve ~35k filas), pruebas e2e del flujo Oracle→UI, alertas de calidad. |

---

## G · Frases clave (por si piden un resumen)

- **Carga**: "Gold Parquet → detección de jobType → tablas automáticas → MERGE idempotente → auditoría CARGAS."
- **Lectura**: "Oracle → `spark.read().jdbc` → limpieza de tipos → CSV + Parquet para verificación."
- **Mi job**: "6 fuentes reales → 7 etapas → 6 tablas Gold → 35.432 participaciones con calidad medida."
- **Back↔Front**: "React llama a `/api/participacion`; Spring Boot consulta Oracle con JdbcTemplate y devuelve JSON; la vista lo pinta. El navegador nunca toca la BD."
