# 4 · Compilar

Todos los comandos desde la raíz del repo de jobs (igual que en los scripts del profe).

## 4.1 Lo mínimo para la web (4 pipelines + carga + backend)

```powershell
cd C:\ruta\a\vg-jobs-inteligenciadeportiva

.\mvnw.cmd -pl `
  spark-worker/job-discipline-analysis,`
  spark-worker/job-athlete-performance,`
  spark-worker/job-competition-classification,`
  spark-worker/job-sports-participation,`
  spark-worker/job-carga-oracle,`
  spark-worker/job-lectura-oracle,`
  backend-api `
  -am package -DskipTests --no-transfer-progress
```

## 4.2 Compilar un solo job (como los `run-*.ps1`)

```powershell
# Participación (US5)
.\mvnw.cmd -pl spark-worker/job-sports-participation -am verify --no-transfer-progress
```

> Los scripts `run-*.ps1` **no compilan**: si el jar no existe, piden compilar primero.

## 4.3 Compilar cobertura y procesamiento (opcional)

```powershell
.\mvnw.cmd -pl spark-worker/job-cobertura-programas -am package -DskipTests --no-transfer-progress
.\mvnw.cmd -pl spark-worker/job-procesamiento-datos -am package -DskipTests --no-transfer-progress
```

## 4.4 Frontend

```powershell
cd C:\ruta\a\vg-web-inteligenciadeportiva
npm install          # o npm ci
npm run build        # verifica que compila
npm run test         # pruebas unitarias (sin navegador)
```

## 4.5 Ubicación de los JAR

| Módulo | JAR |
|---|---|
| job-discipline-analysis | `spark-worker\job-discipline-analysis\target\job-discipline-analysis.jar` |
| job-athlete-performance | `spark-worker\job-athlete-performance\target\job-athlete-performance.jar` |
| job-competition-classification | `spark-worker\job-competition-classification\target\job-competition-classification.jar` |
| job-sports-participation | `spark-worker\job-sports-participation\target\job-sports-participation.jar` |
| job-procesamiento-datos | `spark-worker\job-procesamiento-datos\target\job-procesamiento-datos.jar` |
| job-carga-oracle | `spark-worker\job-carga-oracle\target\job-carga-oracle.jar` |
| job-lectura-oracle | `spark-worker\job-lectura-oracle\target\job-lectura-oracle.jar` |
| backend-api | `backend-api\target\backend-api-2.0.0.jar` |
