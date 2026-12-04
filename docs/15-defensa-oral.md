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
   .\script.ps1
   java -jar backend-api\target\backend-api-2.0.0.jar   # 8080, dejar abierto
   # otra terminal, repo web:
   .\start-frontend.ps1                                 # 5173
   ```
   > `scripts\start-backend.ps1` ahora llama a `start.ps1 -SkipBuild`, así que
   > **re-ejecuta todos los jobs** antes de arrancar el backend. Para la demo usa
   > el `java -jar` directo si ya cargaste los datos.
   Abrir **Participación** y mostrar:
   - KPIs y gráficos reales (vienen de `/api/participacion/resumen`).
   - La tabla con **"Mostrando 25 de 35.432"** y **"Página 1 de 1418"**.
   - Cambiar de página y filtrar por disciplina (`ATLETISMO` → 2.993).
   - En Swagger: `/api/participacion/resumen` y `/api/participacion/pagina`.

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
> "El frontend nunca habla con Oracle. Llama al backend por HTTP. Para los KPIs y gráficos
> usa `GET /api/participacion/resumen`: Oracle hace el `GROUP BY` y devuelve kilobytes.
> Para la tabla usa `GET /api/participacion/pagina`: el backend filtra y pagina en Oracle
> con `OFFSET/FETCH` y devuelve 25 filas más el total. El endpoint antiguo
> `GET /api/participacion` sigue existiendo por compatibilidad, pero la web ya no descarga
> las 35.000 filas."

**Cadena completa:**
```
Oracle (SP_PARTICIPACION)
   ▲ JdbcTemplate + SQL (SqlQueries)
OracleDashboardRepository  →  DashboardService (Mono)  →  ParticipacionRest (@RestController)
   ├─ GET /api/participacion/resumen  → GROUP BY en Oracle → KPIs y gráficos (KB)
   ├─ GET /api/participacion/pagina   → filtros + OFFSET/FETCH → 25 filas + total
   └─ GET /api/participacion          → lista completa (solo compatibilidad)
        │ HTTP JSON (http://localhost:8080)
React: fetch → hook useParticipation → ParticipationPage (KPIs + tabla + filtros + gráficos)
```

**Preguntas probables y respuestas:**

| Pregunta | Respuesta |
|---|---|
| ¿Qué endpoints usa tu pantalla? | `GET /api/participacion/resumen` (KPIs/gráficos) y `GET /api/participacion/pagina` (tabla). El `GET /api/participacion` completo queda para Swagger/compatibilidad. |
| ¿Por qué no devuelves todo de una vez? | `SP_PARTICIPACION` tiene 35.432 filas (~10 MB). Descargarlas tardaba minutos y saturaba el pool; ahora Oracle agrega y pagina, y el navegador recibe solo lo que muestra. |
| ¿Cómo paginas? | `COUNT(*)` con los filtros para el total + `OFFSET ? ROWS FETCH NEXT ? ROWS ONLY` para la página. `page` empieza en 0 y `size` por defecto es 25 (máximo 200). |
| ¿Cómo funcionan los filtros? | Se envían como query params (`disciplina`, `periodo`, `condicion`, `q`) y se aplican en el `WHERE` de Oracle con `PreparedStatement` (binds, sin concatenar SQL). |
| ¿Cómo buscas por nombre? | `LOWER(NVL(GIVEN_NAMES,'') || ' ' || NVL(SURNAMES,'')) LIKE ?` o por `COMPETITION_ID`; el frontend espera 350 ms antes de consultar (debounce). |
| ¿Qué devuelve `/resumen`? | `total, avgScore, countries, elite, regular, inRisk, byDiscipline, byPeriod`. Todo calculado con `COUNT/AVG/COUNT DISTINCT/GROUP BY` en Oracle. |
| ¿Qué devuelve `/pagina`? | `{ items: [25 filas], total, page, size, totalPages }` con claves en minúsculas (`atleta_id, atleta, competencia_id, disciplina, pais, periodo, posicion, puntaje, condicion`). |
| ¿Cómo se actualiza la vista? | El botón "Actualizar" recarga el resumen y la página actual; cambiar filtros o página dispara una nueva consulta paginada. |
| ¿Qué pasa si no hay datos o falta la tabla? | El repositorio devuelve ceros/lista vacía (`queryOrEmpty`); la vista muestra su estado vacío sin romperse. |
| ¿Cómo se configura la URL del backend? | `VITE_API_BASE_URL` en el `.env` del frontend (o el proxy de Vite `/api` → 8080). Sin ella, la web usa datos simulados. |
| ¿Por qué no lee la web directo de Oracle? | Seguridad: el navegador no debe tener credenciales de BD; además el backend centraliza reglas, CORS y formato. |
| ¿CORS? | Configurado en `CorsConfig` para `http://localhost:5173` y `http://127.0.0.1:5173`. |
| ¿Cómo pruebas la conexión? | `Invoke-RestMethod http://localhost:8080/api/participacion/pagina?page=0&size=5`, Swagger (`/swagger-ui.html`) y la pantalla en `http://localhost:5173`. |

---

## F · Preguntas transversales (pueden caer en cualquier criterio)

| Pregunta | Respuesta |
|---|---|
| ¿Dónde están las credenciales? | Solo en el `.env` local / variables de entorno; el repo versiona plantillas sin secretos. |
| ¿Qué pasa si Oracle está caído? | El backend responde vacío/error controlado (no rompe la app); los jobs fallan con mensaje claro. |
| ¿Cómo demuestras trazabilidad? | `run.json` (runId), `events.jsonl` (una línea por etapa), `result.json`, `quality.json`, `CARGAS`. |
| ¿Cómo replicas todo? | `.\scripts\run-participacion.ps1` → `job-carga-oracle` → `.\script.ps1` + `java -jar backend-api\target\backend-api-2.0.0.jar` → `.\start-frontend.ps1`. |
| ¿Por qué Oracle 21 XE en Docker? | Entorno reproducible, mismo motor que el VPS, puerto 1521, PDB `XEPDB1`. |
| ¿Qué mejorarías? | Ya están el resumen y la paginación. Siguiente: cachear/materializar el resumen (hoy tarda ~6 s la primera vez), ordenamiento en el servidor, pruebas e2e del flujo Oracle→UI y alertas de calidad. |

---

## G · Rendimiento: la historia de las 35.432 filas (si preguntan por lentitud)

**Síntoma:** la pantalla de Participación quedaba vacía y el backend registraba
`Socket read interrupted` y luego `Connection is not available`.

**Causa 1 — driver JDBC:** Oracle trae 10 filas por defecto (`defaultRowPrefetch=10`).
Para 35.432 filas son **3.543 viajes de red** al Oracle cloud → minutos de espera.

**Causa 2 — pool de conexiones:** si el navegador cancelaba la petición (refresh o cambio
de pantalla), Reactor interrumpía la lectura del socket, Hikari marcaba la conexión como
rota y el pool (5 conexiones) quedaba agotado. Por eso también fallaban Competencias y
Disciplinas.

**Fix aplicado:**

1. **JDBC/Hikari**: `defaultRowPrefetch=1000` + `fetchSize=1000` por consulta,
   `ReadTimeout=120s`, `CONNECT_TIMEOUT=10s`, `keepalive-time=60s`, `max-lifetime=30min`.
2. **API paginada**: `/resumen` (GROUP BY en Oracle) y `/pagina` (`OFFSET/FETCH`),
   con la web pidiendo 25 filas. El endpoint completo quedó por compatibilidad.

**Números para citar:**

| Prueba | Antes | Ahora |
|---|---|---|
| Lista completa | > 5 min / timeout | 13 s |
| Resumen (primera vez) | — | 6 s |
| Una página de 25 | — | 1 s |
| Primera carga de la pantalla | vacía | ~7 s |
| Cambiar página o filtro | — | ~1 s |

**Frase de cierre:**
> "El problema no era el volumen de datos, sino **dónde** se procesaban: ahora Oracle
> agrega y pagina, y el navegador solo recibe las 25 filas que muestra."

---

## H · Frases clave (por si piden un resumen)

- **Carga**: "Gold Parquet → detección de jobType → tablas automáticas → MERGE idempotente → auditoría CARGAS."
- **Lectura**: "Oracle → `spark.read().jdbc` → limpieza de tipos → CSV + Parquet para verificación."
- **Mi job**: "6 fuentes reales → 7 etapas → 6 tablas Gold → 35.432 participaciones con calidad medida."
- **Back↔Front**: "React pide `/resumen` para KPIs y `/pagina` para la tabla; Spring Boot consulta Oracle con JdbcTemplate y devuelve JSON. El navegador nunca toca la BD ni descarga las 35.000 filas."
