# 5 · Ejecutar los jobs (scripts del profe)

Todos los scripts se ejecutan **desde la raíz del repo de jobs**, cargan el
`.env` automáticamente (vía `script.ps1`) y fijan `SPARK_LOCAL_IP=127.0.0.1`.

## 5.1 Tabla de scripts disponibles

| Script | Job | Entrada por defecto | Salida |
|---|---|---|---|
| `.\scripts\run-participacion.ps1` | Participación (US5) | `data/participacion-deportiva` | `runtime/jobs/<RunId>` |
| `.\scripts\run-rendimiento.ps1` | Rendimiento atleta (US4) | `data/limpio` | `runtime/jobs/nayeli-us4-001` |
| `.\scripts\run-cobertura.ps1` | Cobertura programas (US6) | `data/cobertura-programas` | `runtime/jobs` |
| `.\scripts\run-procesamiento.ps1` | Procesamiento datos (US2) | `data/limpio` | `runtime/jobs/us2-<fecha>` |
| `.\start.ps1` | TODO el flujo de disciplina (US4) + carga + backend | `data/analisis-disciplina` | `runtime/jobs/discipline-<fecha>` |

> En clones nuevos no existe `data/limpio`: usa `data/analisis-disciplina` como entrada
> (contiene los 5 CSV canónicos). Ej.: `.\scripts\run-rendimiento.ps1 -InputPath data/analisis-disciplina`

## 5.2 Comandos (estilo clase)

```powershell
cd C:\ruta\a\vg-jobs-inteligenciadeportiva
.\script.ps1      # carga .env

# Participación (mi job) — RunId propio
.\scripts\run-participacion.ps1 -RunId "us5-demo-001"

# Rendimiento atleta
.\scripts\run-rendimiento.ps1 -InputPath "data/analisis-disciplina"

# Cobertura programas
.\scripts\run-cobertura.ps1 -InputPath "data/cobertura-programas"

# Procesamiento datos
.\scripts\run-procesamiento.ps1 -InputPath "data/analisis-disciplina"

# Flujo completo de disciplina + carga + backend (script del profe)
.\start.ps1
```

## 5.3 Parámetros comunes de los `run-*.ps1`

| Parámetro | Descripción | Ejemplo |
|---|---|---|
| `-InputPath` | Carpeta de datos de entrada | `data/participacion-deportiva` |
| `-OutputPath` | Carpeta de salida de corridas | `runtime/jobs` |
| `-RunId` | Nombre único de la corrida (no se sobrescribe) | `us5-demo-001` |
| `-Threshold` | Tolerancia de rechazo (0 a 1) | `0.05` |
| `-LocalOnly` | (solo participación) fuerza modo local sin S3 | `-LocalOnly` |

## 5.4 Resultado de una corrida

Cada corrida crea `runtime/jobs/<runId>/` con:

```
run.json            metadatos de la corrida
events.jsonl        una línea por etapa (BRONZE ... EXPORT)
result.json         published, received, rejected, goldRows
quality.json        decisión de la puerta de calidad
quarantine/         filas rechazadas con motivo
silver/             tablas tipadas (CSV + Parquet)
gold/               tablas Gold (CSV + Parquet + resumen.json)
```

**Códigos de salida:** `0` publicó · `1` error · `2` bloqueado por calidad.

## 5.5 Directo con `java -jar` (si prefieres el comando manual)

```powershell
java -jar spark-worker\job-sports-participation\target\job-sports-participation.jar `
     .\data\participacion-deportiva .\runtime\jobs 0.05
```

Los scripts `run-*.ps1` hacen lo mismo agregando las opciones JVM de Spark del
`pom.xml` (`spark.jvm.options`), que es la forma recomendada.
