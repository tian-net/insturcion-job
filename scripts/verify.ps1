# =============================================================
# verify.ps1 — Verifica Oracle, tablas del proyecto y endpoints
# Uso:
#   .\scripts\verify.ps1
#   .\scripts\verify.ps1 -Container oracle-xe -DbPassword "Oracle2026*"
# =============================================================

param(
    [string]$Container  = 'oracle-xe',
    [string]$DbUser     = 'SYSTEM',
    [string]$DbPassword = 'Oracle2026*',
    [string]$BackendUrl = 'http://localhost:8080'
)

function Invoke-OracleSql([string]$Sql) {
    $tmp = Join-Path $env:TEMP ("verify-" + [guid]::NewGuid().ToString('N') + ".sql")
    Set-Content -LiteralPath $tmp -Value $Sql -Encoding ASCII
    docker cp $tmp "${Container}:/tmp/verify.sql" | Out-Null
    $logon = '{0}/"{1}"@//localhost:1521/XEPDB1' -f $DbUser, $DbPassword
    docker exec $Container sqlplus $logon "@/tmp/verify.sql"
    Remove-Item -LiteralPath $tmp -Force -ErrorAction SilentlyContinue
}

Write-Host "`n== 1) Contenedor Oracle ==" -ForegroundColor Cyan
$running = docker ps --filter "name=^/$Container$" --format '{{.Names}}'
if ($running) { Write-Host "OK: $Container está corriendo." -ForegroundColor Green }
else { Write-Warning "El contenedor '$Container' no está corriendo (docker start $Container)." }

Write-Host "`n== 2) Tablas y conteos ==" -ForegroundColor Cyan
$sql = @"
SET FEEDBACK OFF
SET HEADING ON
PROMPT == PARTICIPACION (US5) ==
SELECT COUNT(*) AS SP_PARTICIPACION FROM SP_PARTICIPACION;
SELECT COUNT(*) AS SP_DISCIPLINAS_COMPARADAS FROM SP_DISCIPLINAS_COMPARADAS;
SELECT COUNT(*) AS SP_POR_PERIODO FROM SP_PARTICIPACION_POR_PERIODO;
SELECT COUNT(*) AS SP_POR_UBICACION FROM SP_PARTICIPACION_POR_UBICACION;
PROMPT == DISCIPLINA (US4-Tatiana) ==
SELECT COUNT(*) AS DA_PARTICIPACION FROM DA_PARTICIPACION;
PROMPT == COMPETENCIA (US3-Ciro) ==
SELECT COUNT(*) AS CC_DASHBOARD FROM CC_DASHBOARD;
PROMPT == RENDIMIENTO (US4-Fabrizio, puede no existir) ==
SELECT COUNT(*) AS AP_RENDIMIENTO FROM AP_RENDIMIENTO;
PROMPT == AUDITORIA DE CARGAS ==
SELECT TABLA, FILAS_INSERTADAS, FILAS_ACTUALIZADAS FROM CARGAS ORDER BY FECHA_CARGA DESC FETCH FIRST 10 ROWS ONLY;
EXIT;
"@
Invoke-OracleSql $sql

Write-Host "`n== 3) Backend ($BackendUrl) ==" -ForegroundColor Cyan
try {
    $jobs = Invoke-RestMethod "$BackendUrl/api/jobs" -TimeoutSec 5
    Write-Host ("OK: /api/jobs devuelve {0} jobs." -f @($jobs).Count) -ForegroundColor Green
} catch {
    Write-Warning "El backend no responde en $BackendUrl (.\scripts\start-backend.ps1)."
}

foreach ($endpoint in @('/api/participacion', '/api/competencias')) {
    try {
        $data = Invoke-RestMethod "$BackendUrl$endpoint" -TimeoutSec 30
        Write-Host ("OK: {0} -> {1} filas" -f $endpoint, @($data).Count) -ForegroundColor Green
    } catch {
        Write-Warning "$endpoint no responde: $($_.Exception.Message)"
    }
}

Write-Host "`nVerificación completada.`n" -ForegroundColor Green
