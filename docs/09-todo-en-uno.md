# 9 · Todo en uno

## 9.1 El `start.ps1` del profe (un pipeline completo)

Desde la raíz del repo de jobs:

```powershell
.\start.ps1
```

Hace, en orden: compila si falta el JAR → ejecuta el job de **disciplina** →
carga a Oracle → arranca el **backend**. Es el flujo de referencia de clase.

Si tu Oracle usa otro usuario/clave, edita las variables al inicio del script
(`DB_URL`, `DB_USER`, `DB_PASSWORD`).

## 9.2 Script incluido en esta guía: `scripts\run-all.ps1`

Ejecuta **los 4 pipelines que alimentan la web** y los carga a Oracle:

```powershell
# desde la raíz del repo de jobs (copia run-all.ps1 y verify.ps1 a scripts\)
.\scripts\run-all.ps1

# saltar compilación si ya compilaste:
.\scripts\run-all.ps1 -SkipBuild
```

Qué hace:

1. Carga el `.env` con `script.ps1`.
2. Compila (una vez): disciplina, rendimiento, competencia, participación, carga y backend.
3. Ejecuta en orden:
   - `ANALISIS_DISCIPLINA` → `data/analisis-disciplina`
   - `RENDIMIENTO_ATLETA` (vía `scripts/run-rendimiento.ps1`) → `data/analisis-disciplina`
   - `CLASIFICACION_COMPETENCIA` → `data/clasificacion-competencia`
   - `PARTICIPACION_DEPORTIVA` (vía `scripts/run-participacion.ps1`) → `data/participacion-deportiva`
4. Carga cada corrida a Oracle con `job-carga-oracle`.
5. Imprime los pasos para levantar backend y web.

> Si un job falla (código ≠ 0), se omite su carga y el script continúa con el siguiente.

## 9.3 Después del script

```powershell
# Terminal 1 — backend
.\scripts\start-backend.ps1

# Terminal 2 — web
cd C:\ruta\a\vg-web-inteligenciadeportiva
.\start-frontend.ps1
```

## 9.4 Flujo manual equivalente (paso a paso)

```powershell
cd C:\ruta\a\vg-jobs-inteligenciadeportiva
.\script.ps1

# 1) Disciplina
$env:RUN_ID = "discipline-$(Get-Date -Format 'yyyyMMdd-HHmmss')"
java -jar spark-worker\job-discipline-analysis\target\job-discipline-analysis.jar data\analisis-disciplina runtime\jobs 0.05
java -jar spark-worker\job-carga-oracle\target\job-carga-oracle.jar "runtime\jobs\$env:RUN_ID" runtime\carga

# 2) Rendimiento
.\scripts\run-rendimiento.ps1 -InputPath data/analisis-disciplina
java -jar spark-worker\job-carga-oracle\target\job-carga-oracle.jar runtime\jobs\nayeli-us4-001\<runId> runtime\carga

# 3) Competencia
$env:RUN_ID = "classification-$(Get-Date -Format 'yyyyMMdd-HHmmss')"
java -jar spark-worker\job-competition-classification\target\job-competition-classification.jar data\clasificacion-competencia runtime\jobs 0.05
java -jar spark-worker\job-carga-oracle\target\job-carga-oracle.jar "runtime\jobs\$env:RUN_ID" runtime\carga

# 4) Participación
.\scripts\run-participacion.ps1 -RunId "us5-demo-001"
java -jar spark-worker\job-carga-oracle\target\job-carga-oracle.jar runtime\jobs\us5-demo-001 runtime\carga
```
