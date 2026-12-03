# =============================================================
# run-all.ps1 — Compila, ejecuta los 4 pipelines y carga a Oracle
# Uso (desde la raíz del repo de jobs):
#   .\scripts\run-all.ps1
#   .\scripts\run-all.ps1 -SkipBuild
# Estilo del profe: carga el .env con script.ps1 y usa los run-*.ps1
# =============================================================

param(
    [string]$RepoRoot = 'C:\Users\sebas\OneDrive\Desktop\vg-jobs-inteligenciadeportiva',
    [string]$InputDiscipline    = 'data\analisis-disciplina',
    [string]$InputPerformance   = 'data\analisis-disciplina',
    [string]$InputCompetition   = 'data\clasificacion-competencia',
    [string]$InputParticipation = 'data\participacion-deportiva',
    [ValidateRange(0, 1)][double]$Threshold = 0.05,
    [switch]$SkipBuild
)

$ErrorActionPreference = 'Stop'
Set-Location $RepoRoot

# 1) Variables de entorno (.env del repo, como script.ps1 del profe)
if (Test-Path -LiteralPath '.\script.ps1') {
    Write-Host 'Cargando variables desde .env (script.ps1)...' -ForegroundColor DarkGray
    & '.\script.ps1'
}
$env:SPARK_LOCAL_IP = '127.0.0.1'

# 2) Compilación
if (-not $SkipBuild) {
    Write-Host "`n[1/5] Compilando jobs y backend..." -ForegroundColor Yellow
    $modules = @(
        'spark-worker/job-discipline-analysis',
        'spark-worker/job-athlete-performance',
        'spark-worker/job-competition-classification',
        'spark-worker/job-sports-participation',
        'spark-worker/job-carga-oracle',
        'backend-api'
    ) -join ','
    & '.\mvnw.cmd' -q -pl $modules -am package -DskipTests --no-transfer-progress
    if ($LASTEXITCODE -ne 0) { throw 'La compilación falló.' }
} else {
    Write-Host "`n[1/5] Compilación omitida (-SkipBuild)." -ForegroundColor DarkGray
}

# 3) Utilidades
function Get-LatestRun([datetime]$since) {
    $result = Get-ChildItem 'runtime\jobs' -Recurse -File -Filter 'result.json' -ErrorAction SilentlyContinue |
        Where-Object { $_.LastWriteTime -ge $since } |
        Sort-Object LastWriteTime -Descending |
        Select-Object -First 1
    if (-not $result) { return $null }
    return $result.Directory.FullName
}

function Send-ToOracle([string]$runPath) {
    Write-Host "  -> Cargando a Oracle: $runPath" -ForegroundColor Cyan
    & java -jar 'spark-worker\job-carga-oracle\target\job-carga-oracle.jar' $runPath 'runtime\carga'
}

$thresholdText = $Threshold.ToString([Globalization.CultureInfo]::InvariantCulture)
$stamp = Get-Date -Format 'yyyyMMdd-HHmmss'

# 4) Pipeline 1 — Disciplina
Write-Host "`n[2/5] Job ANALISIS_DISCIPLINA" -ForegroundColor Yellow
$since = Get-Date
$env:RUN_ID = "discipline-$stamp"
& java -jar 'spark-worker\job-discipline-analysis\target\job-discipline-analysis.jar' $InputDiscipline 'runtime\jobs' $thresholdText
if ($LASTEXITCODE -eq 0) {
    $run = Get-LatestRun $since
    if ($run) { Send-ToOracle $run }
} else { Write-Warning "Disciplina terminó con código $LASTEXITCODE; se omite su carga." }

# 5) Pipeline 2 — Rendimiento (script del profe)
Write-Host "`n[3/5] Job RENDIMIENTO_ATLETA" -ForegroundColor Yellow
$since = Get-Date
try {
    & '.\scripts\run-rendimiento.ps1' -InputPath $InputPerformance -Threshold $Threshold
    $run = Get-LatestRun $since
    if ($run) { Send-ToOracle $run }
} catch { Write-Warning "Rendimiento falló: $($_.Exception.Message)" }

# 6) Pipeline 3 — Competencia
Write-Host "`n[4/5] Job CLASIFICACION_COMPETENCIA" -ForegroundColor Yellow
$since = Get-Date
$env:RUN_ID = "classification-$stamp"
& java -jar 'spark-worker\job-competition-classification\target\job-competition-classification.jar' $InputCompetition 'runtime\jobs' $thresholdText
if ($LASTEXITCODE -eq 0) {
    $run = Get-LatestRun $since
    if ($run) { Send-ToOracle $run }
} else { Write-Warning "Competencia terminó con código $LASTEXITCODE; se omite su carga." }

# 7) Pipeline 4 — Participación (script del profe)
Write-Host "`n[5/5] Job PARTICIPACION_DEPORTIVA" -ForegroundColor Yellow
$since = Get-Date
try {
    & '.\scripts\run-participacion.ps1' -InputPath $InputParticipation -Threshold $Threshold -RunId "us5-$stamp"
    $run = Get-LatestRun $since
    if ($run) { Send-ToOracle $run }
} catch { Write-Warning "Participación falló: $($_.Exception.Message)" }

# 8) Siguientes pasos
Write-Host "`n============================================" -ForegroundColor Green
Write-Host '  Pipelines y carga terminados.' -ForegroundColor Green
Write-Host '  Siguiente:' -ForegroundColor Green
Write-Host '    .\scripts\start-backend.ps1' -ForegroundColor Green
Write-Host '    (en el repo web) .\start-frontend.ps1' -ForegroundColor Green
Write-Host '============================================' -ForegroundColor Green
