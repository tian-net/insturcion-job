# 6 · Carga y lectura de Oracle

## 6.1 Cargar una corrida (MERGE idempotente)

El job `job-carga-oracle` detecta el tipo de job desde `result.json` y hace
`MERGE INTO` (inserta o actualiza; nunca duplica). Las tablas se crean solas
la primera vez.

```powershell
cd C:\ruta\a\vg-jobs-inteligenciadeportiva
.\script.ps1      # carga DB_URL / DB_USER / DB_PASSWORD del .env

java -jar spark-worker\job-carga-oracle\target\job-carga-oracle.jar `
     runtime\jobs\<runId> runtime\carga
```

Como el `start.ps1` del profe, se puede encadenar tras el job del punto 5.

## 6.2 JobTypes soportados por la carga

| JobType | Tablas que crea |
|---|---|
| `ANALISIS_DISCIPLINA` | `DA_PARTICIPACION`, `DA_DISCIPLINAS_RESUMEN`, `DA_ATLETAS_RESUMEN`, `DA_COMPETENCIAS_RESUMEN` |
| `RENDIMIENTO_ATLETA` | `AP_RENDIMIENTO`, `AP_ATLETAS_RESUMEN`, `AP_TOP_ATLETAS`, `AP_SEGUIMIENTO_PRIORITARIO`, `AP_DISCIPLINAS_RESUMEN`, `AP_DISTRIBUCION_PUNTAJE` |
| `CLASIFICACION_COMPETENCIA` | `CC_RANKING_COMPETENCIA`, `CC_COMPETENCIAS_RESUMEN`, `CC_PODIO_COMPETENCIA`, `CC_DISCIPLINAS_RESUMEN`, `CC_DASHBOARD` |
| `PARTICIPACION_DEPORTIVA` | `SP_PARTICIPACION`, `SP_DISCIPLINAS_COMPARADAS`, `SP_PARTICIPACION_POR_PERIODO`, `SP_PARTICIPACION_POR_UBICACION` |

Además se crea la tabla de auditoría `CARGAS` con filas insertadas/actualizadas por corrida.

> `COBERTURA_PROGRAMAS` y `PROCESAMIENTO_DATOS` **no tienen mapeo de carga**:
> el comando responde "JobType no soportado". Sus pantallas no dependen de Oracle.

## 6.3 Verificar en Oracle (con el contenedor corriendo)

```powershell
docker exec oracle-xe bash -c 'echo "SELECT COUNT(*) FROM SP_PARTICIPACION;" | sqlplus system/"Oracle2026*"@//localhost:1521/XEPDB1'
docker exec oracle-xe bash -c 'echo "SELECT TABLA, FILAS_INSERTADAS, FILAS_ACTUALIZADAS FROM CARGAS;" | sqlplus system/"Oracle2026*"@//localhost:1521/XEPDB1'
```

> Ojo: sin `@//localhost:1521/XEPDB1` el `sqlplus` entra al contenedor raíz (CDB)
> y "no verás" las tablas del proyecto.

## 6.4 Idempotencia

Re-ejecuta la misma carga:

```powershell
java -jar spark-worker\job-carga-oracle\target\job-carga-oracle.jar runtime\jobs\<runId> runtime\carga
```

Resultado esperado: `0 insertadas, N actualizadas` (el MERGE no duplica).

## 6.5 Leer desde Oracle (exportar a CSV + Parquet)

```powershell
java -jar spark-worker\job-lectura-oracle\target\job-lectura-oracle.jar `
     PARTICIPACION_DEPORTIVA runtime\lectura
```

JobTypes soportados: `PARTICIPACION_DEPORTIVA`, `ANALISIS_DISCIPLINA`,
`RENDIMIENTO_ATLETA`, `CLASIFICACION_COMPETENCIA`.
