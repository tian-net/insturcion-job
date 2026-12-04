# 14 · Job de carga y job de lectura a Oracle — cómo funcionan

Documento para explicar (y defender) los dos criterios:

1. **Implementar un job de lectura a base de datos en Oracle.**
2. **Implementar un job de carga de datos a la base de datos en Oracle.**

Ambos viven en el repo de jobs (`vg-jobs-inteligenciadeportiva`), dentro de `spark-worker/`:

| Módulo | Clase principal | JAR |
|---|---|---|
| `job-carga-oracle` | `pe.edu.vallegrande.bigdata.job.carga.CargaOracleJob` | `spark-worker/job-carga-oracle/target/job-carga-oracle.jar` |
| `job-lectura-oracle` | `pe.edu.vallegrande.bigdata.job.lectura.LecturaOracleJob` | `spark-worker/job-lectura-oracle/target/job-lectura-oracle.jar` |

---

## 14.1 Job de CARGA (`job-carga-oracle`)

### ¿Qué hace?
Toma la salida Gold (Parquet) de **cualquier** job de análisis del proyecto y la escribe
en **Oracle 21 XE** con sentencias `MERGE INTO` (inserta o actualiza, nunca duplica).

### Flujo paso a paso

```
java -jar job-carga-oracle.jar <carpeta-de-la-ejecución> <carpeta-de-salida>
        │
        ├─1─ Lee result.json de la corrida → detecta el jobType
        │      (p. ej. PARTICIPACION_DEPORTIVA)
        ├─2─ TABLES_BY_JOB.get(jobType) → List<TargetTable>
        │      cada TargetTable = (nombre tabla Oracle, archivo Parquet, columnas, MERGE SQL)
        ├─3─ ensureCargas()  → CREATE TABLE CARGAS si no existe (auditoría)
        ├─4─ por cada tabla:
        │      ensureTable()            → crea la tabla si no existe (DDL automático)
        │      spark.read().parquet(...) → lee el Gold
        │      Transformer.prepare()    → castea columnas + agrega EJECUCION_ID
        │      foreachPartition(MergeWriter) → MERGE por lotes (500 filas)
        │      LoadAudit.register()     → cuenta insertadas/actualizadas → fila en CARGAS
        └─5─ Escribe result.json con totalRows / insertedRows / updatedRows / durationMs
```

### Piezas clave (para nombrarlas en la defensa)

| Clase | Responsabilidad |
|---|---|
| `CargaOracleJob` | Orquesta: detecta jobType, crea tablas, carga y audita |
| `Constants` | Mapa `jobType → tablas` + los `MERGE INTO` por tabla + tamaño de lote |
| `TargetTable` | Record: nombre de tabla, archivo Parquet, columnas (`nombre:tipo`), SQL de MERGE |
| `Transformer` | Castea cada columna al tipo Oracle y la pasa a MAYÚSCULAS; agrega `EJECUCION_ID` |
| `MergeWriter` | `ForeachPartitionFunction`: una conexión JDBC por partición, `addBatch`/`executeBatch` |
| `LoadAudit` | Inserta en `CARGAS` cuántas filas se insertaron y actualizaron |
| `OracleConnection` (spark-core) | Lee `DB_URL/DB_USER/DB_PASSWORD` del entorno y abre JDBC |

### ¿Por qué MERGE y no INSERT?
- **Idempotencia**: re-ejecutar la carga no duplica filas; actualiza las existentes.
- La **llave natural** (ej. `ATLETA_ID + COMPETENCIA_ID + PERIODO`) define qué fila es única.
- `FECHA_CREACION` se llena solo en INSERT y `FECHA_ACTUALIZACION` solo en UPDATE →
  así el job **cuenta** insertadas vs actualizadas después del MERGE.

### Tablas que crea (según jobType)

| JobType | Tablas |
|---|---|
| `PARTICIPACION_DEPORTIVA` | `SP_PARTICIPACION`, `SP_DISCIPLINAS_COMPARADAS`, `SP_PARTICIPACION_POR_PERIODO`, `SP_PARTICIPACION_POR_UBICACION`, `SP_CONDICION_ATLETAS` |
| `ANALISIS_DISCIPLINA` | `DA_PARTICIPACION`, `DA_DISCIPLINAS_RESUMEN`, `DA_ATLETAS_RESUMEN`, `DA_COMPETENCIAS_RESUMEN` |
| `RENDIMIENTO_ATLETA` | `AP_RENDIMIENTO`, `AP_ATLETAS_RESUMEN`, `AP_TOP_ATLETAS`, ... |
| `CLASIFICACION_COMPETENCIA` | `CC_RANKING_COMPETENCIA`, `CC_COMPETENCIAS_RESUMEN`, `CC_PODIO_COMPETENCIA`, `CC_DASHBOARD` |
| `COBERTURA_PROGRAMAS` | tablas de cobertura institucional |

Además crea la tabla de auditoría **`CARGAS`**.

### Configuración
Variables de entorno (`.env` del repo + `.\script.ps1`):
`DB_URL`, `DB_USER`, `DB_PASSWORD` → apuntan a Oracle 21 XE (Docker local o VPS/remoto).

### Comando y verificación
```powershell
.\script.ps1
java -jar spark-worker\job-carga-oracle\target\job-carga-oracle.jar runtime\jobs\<runId> runtime\carga
```
Evidencia:
- Consola: `SP_PARTICIPACION: 35432 insertadas, 0 actualizadas, 35432 total`
- `runtime\carga\result.json` con `totalRows`, `insertedRows`, `updatedRows`
- En Oracle: `SELECT COUNT(*) FROM SP_PARTICIPACION;` y `SELECT * FROM CARGAS;`
- Re-ejecutar → `0 insertadas, 35432 actualizadas` (prueba de idempotencia)

---

## 14.2 Job de LECTURA (`job-lectura-oracle`)

### ¿Qué hace?
Lee las tablas que están en **Oracle** y las exporta como **CSV + Parquet** en una carpeta.
Sirve para verificar que la carga fue correcta y para consumir datos históricos sin
re-ejecutar el pipeline Spark completo.

### Flujo paso a paso

```
java -jar job-lectura-oracle.jar <JOB_TYPE> <carpeta-de-salida>
        │
        ├─1─ TABLES_BY_JOB.get(JOB_TYPE) → lista de tablas Oracle a leer
        ├─2─ por cada tabla:
        │      spark.read().jdbc(url, tabla, propiedades)   ← lectura distribuida
        │      Transformer.toFileFormat()                    ← limpia tipos y nombres
        │      TablePublisher.csvAndParquet(output)          ← escribe CSV + Parquet
        └─3─ result.json con rowsByTable / totalRows / durationMs
```

### Piezas clave

| Clase | Responsabilidad |
|---|---|
| `LecturaOracleJob` | Orquesta la lectura y publicación |
| `Constants` | Mapa `jobType → tablas` y columnas de auditoría a excluir |
| `Transformer` | Elimina `FECHA_CREACION`, `FECHA_ACTUALIZACION`, `EJECUCION_ID`; convierte `DecimalType` a `long`/`double`; pasa nombres a minúsculas |
| `OracleConnection` | Credenciales y `sparkProperties()` (driver ojdbc11) |
| `TablePublisher` | Publica cada tabla como CSV y Parquet |

### ¿Por qué se lee con `spark.read().jdbc` y no con JDBC plano?
- Lectura **distribuida** y paralelizable por Spark.
- Devuelve un `Dataset<Row>` listo para transformar/publicar.
- Mismos tipos y motor que el resto del pipeline.

### Comando y verificación
```powershell
.\script.ps1
java -jar spark-worker/job-lectura-oracle/target/job-lectura-oracle.jar PARTICIPACION_DEPORTIVA runtime\lectura
```
Evidencia: `runtime\lectura\result.json`, `runtime\lectura\gold\participacion.csv/.parquet`,
y el conteo coincide con el de Oracle.

---

## 14.3 Cómo se conectan con el resto del proyecto

```
Job de análisis (Spark)
   └─ Gold (Parquet)
        └─ job-carga-oracle ──MERGE──▶ Oracle 21 XE (tablas SP_/DA_/AP_/CC_)
                                          └─ job-lectura-oracle ──▶ CSV + Parquet (verificación)
Backend (Spring Boot 8080)
   ├─ GET /api/participacion/resumen  → GROUP BY en Oracle → KPIs y gráficos (KB)
   ├─ GET /api/participacion/pagina   → OFFSET/FETCH → 25 filas + total
   └─ GET /api/participacion          → lista completa (compatibilidad)
        └─ JSON ──▶ Frontend (React 5173)
```

Puntos que el evaluador suele valorar:
- **Separación de responsabilidades**: el análisis no sabe de Oracle; la carga no calcula; la lectura no procesa.
- **Idempotencia** de la carga (MERGE + llave natural + auditoría).
- **Configuración por entorno** (sin credenciales en el código).
- **Evidencia**: `result.json` de cada job + tabla `CARGAS` + comparación de conteos.
- **Oracle 21 XE** en Docker (puerto 1521, PDB `XEPDB1`) o VPS con el mismo JDBC.

---

## 14.4 Del backend a la web: resumen + paginación (rendimiento)

### El problema

`SP_PARTICIPACION` es una tabla de **detalle**: una fila por atleta · competencia · periodo.
En la corrida real son **35.432 filas** (~10 MB serializadas a JSON).

Cargar todo en cada visita tenía dos consecuencias:

1. **Lentitud extrema contra el Oracle cloud**: el driver JDBC trae 10 filas por defecto
   (`defaultRowPrefetch=10`), así que 35.432 filas = **3.543 viajes de red**. La petición
   tardaba minutos.
2. **Conexiones rotas**: si el navegador cancelaba la petición (refresh, cambio de pantalla),
   Reactor interrumpía la lectura del socket (`Socket read interrupted`), Hikari marcaba la
   conexión como rota y, con varias cancelaciones, el pool quedaba agotado
   (`Connection is not available`). Eso tumbaba también las demás pantallas.

### Solución en dos capas

**Capa 1 — configuración JDBC/Hikari** (`backend-api/src/main/resources/application.yaml`):

```yaml
spring:
  datasource:
    hikari:
      maximum-pool-size: 5
      minimum-idle: 1
      keepalive-time: 60000        # mantiene viva una conexión ociosa
      max-lifetime: 1800000        # recicla conexiones viejas
      validation-timeout: 5000
      data-source-properties:
        oracle.jdbc.defaultRowPrefetch: 1000   # 3.543 viajes → ~36
        oracle.jdbc.ReadTimeout: 120000        # corta lecturas colgadas
        oracle.net.CONNECT_TIMEOUT: 10000
```

Además, cada consulta de detalle fija `statement.setFetchSize(1000)`.

**Capa 2 — API con resumen y páginas** (sin romper el endpoint anterior):

| Endpoint | Qué hace | Tamaño de respuesta |
|---|---|---|
| `GET /api/participacion/resumen` | `COUNT`, `AVG`, `COUNT DISTINCT` y `GROUP BY` por disciplina/periodo **en Oracle** | KB |
| `GET /api/participacion/pagina?page=&size=&disciplina=&periodo=&condicion=&q=` | `WHERE` con parámetros + `OFFSET ? ROWS FETCH NEXT ? ROWS ONLY` | 25 filas |
| `GET /api/participacion` | Lista completa (compatibilidad con Swagger/evaluador) | ~10 MB |

Respuesta de `/resumen` (ejemplo real):

```json
{
  "total": 35432,
  "avgScore": 71.12,
  "countries": 806,
  "elite": 33187,
  "regular": 1593,
  "inRisk": 652,
  "byDiscipline": [{ "disciplina": "ATLETISMO", "total": 2993 }],
  "byPeriod":     [{ "periodo": "2024", "total": 4426 }]
}
```

Respuesta de `/pagina`:

```json
{ "items": [ ... 25 filas ... ], "total": 35432, "page": 0, "size": 25, "totalPages": 1418 }
```

Detalles de implementación:

- **Filtros con binds** (nunca concatenando valores): `UPPER(DISCIPLINE) = ?`, `PERIOD = ?`,
  `CONDITION = ?`, y `LOWER(NVL(GIVEN_NAMES,'') || ' ' || NVL(SURNAMES,'')) LIKE ?`.
- El **total** se calcula con un `COUNT(*)` con los mismos filtros, para que la paginación
  sepa cuántas páginas hay.
- `page` empieza en 0; `size` se limita entre 1 y 200 (default 25).
- Si la tabla todavía no existe, el repositorio devuelve ceros/lista vacía (la vista no rompe).

### La web

`useParticipation` pide el **resumen una sola vez** y una **página** cada vez que cambian
los filtros o la página. La búsqueda tiene un *debounce* de 350 ms para no lanzar una
petición por tecla. `ParticipationTable` muestra 25 filas y usa el componente compartido
`Pagination` ("Página 1 de 1418").

### Resultados medidos (Oracle cloud, datos reales)

| Prueba | Antes | Ahora |
|---|---|---|
| `GET /api/participacion` (completo) | > 5 min / timeout | **13 s** |
| `GET /api/participacion/resumen` | — | **6 s** (primera llamada) |
| `GET /api/participacion/pagina` | — | **1 s** |
| Primera carga de la pantalla | quedaba vacía | **~7 s** |
| Cambiar filtro o página | — | **~1 s** |
| Filtro `ATLETISMO` | — | **2.993** filas |
| Búsqueda `diego` | — | **719** filas |
| `ELITE` + periodo `2024` | — | **4.426** filas |

### Respuesta corta para la defensa

> "No mando 35.000 filas al navegador. Oracle calcula los agregados con `GROUP BY` y el
> backend devuelve solo 25 filas por página con `OFFSET/FETCH`. El endpoint completo sigue
> existiendo por compatibilidad, pero la web ya no lo usa."
