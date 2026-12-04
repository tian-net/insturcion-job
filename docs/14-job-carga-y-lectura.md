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
| `PARTICIPACION_DEPORTIVA` | `SP_PARTICIPACION`, `SP_DISCIPLINAS_COMPARADAS`, `SP_PARTICIPACION_POR_PERIODO`, `SP_PARTICIPACION_POR_UBICACION` |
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
   └─ JdbcTemplate ──SELECT──▶ Oracle (mismas tablas)
        └─ REST /api/participacion  ──JSON──▶ Frontend (React 5173)
```

Puntos que el evaluador suele valorar:
- **Separación de responsabilidades**: el análisis no sabe de Oracle; la carga no calcula; la lectura no procesa.
- **Idempotencia** de la carga (MERGE + llave natural + auditoría).
- **Configuración por entorno** (sin credenciales en el código).
- **Evidencia**: `result.json` de cada job + tabla `CARGAS` + comparación de conteos.
- **Oracle 21 XE** en Docker (puerto 1521, PDB `XEPDB1`) o VPS con el mismo JDBC.
