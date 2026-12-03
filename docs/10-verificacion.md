# 10 · Verificación completa

## 10.1 Oracle

```powershell
docker ps --filter "name=oracle-xe"
docker exec oracle-xe bash -c 'echo "SELECT 1 FROM DUAL;" | sqlplus system/"Oracle2026*"@//localhost:1521/XEPDB1'
```

## 10.2 Conteos por capa (misma cadena = mismo número)

```powershell
# Gold del job (result.json)
Get-Content runtime\jobs\<runId>\result.json

# Oracle
docker exec oracle-xe bash -c 'echo "SELECT COUNT(*) FROM SP_PARTICIPACION;" | sqlplus system/"Oracle2026*"@//localhost:1521/XEPDB1'

# Backend
(Invoke-RestMethod http://localhost:8080/api/participacion).Count

# Web: KPI "Participaciones total" en la pantalla Participación
```

Los cuatro valores deben coincidir (referencia del dataset actual: **35.432**).

## 10.3 Checklist

| # | Verificación | Comando / acción | Esperado |
|---|---|---|---|
| 1 | Oracle arriba | `docker ps` | contenedor `healthy` |
| 2 | Conexión PDB | `sqlplus ... @//localhost:1521/XEPDB1` | responde `1` |
| 3 | Job ejecuta | `.\scripts\run-participacion.ps1 -RunId us5-demo-001` | exit 0, `result.json` con `published: true` |
| 4 | Carga ejecuta | `java -jar ...carga... runtime\jobs\us5-demo-001 runtime\carga` | `N insertadas` |
| 5 | Tabla creada | `SELECT COUNT(*) FROM SP_PARTICIPACION` | 35.432 |
| 6 | Auditoría | `SELECT * FROM CARGAS` | una fila por tabla cargada |
| 7 | Idempotencia | repetir carga | `0 insertadas, N actualizadas` |
| 8 | Backend arriba | `Invoke-RestMethod http://localhost:8080/api/jobs` | lista de jobs |
| 9 | Endpoint participación | `(Invoke-RestMethod http://localhost:8080/api/participacion).Count` | igual al COUNT de Oracle |
| 10 | Swagger | `http://localhost:8080/swagger-ui.html` | tag "Participación" |
| 11 | Web arriba | `http://localhost:5173` | carga el dashboard |
| 12 | Pantalla Participación | sidebar → Participación | KPIs reales + tabla + filtros |

## 10.4 Verificación rápida automatizada

```powershell
# desde la raíz del repo de jobs (copia scripts\verify.ps1)
.\scripts\verify.ps1 -Container oracle-xe -DbPassword "Oracle2026*"
```

Comprueba: contenedor, conteos de las tablas del proyecto y los endpoints del backend.

## 10.5 Referencias del dataset actual

| Tabla | Filas |
|---|---|
| `SP_PARTICIPACION` | 35.432 |
| `DA_PARTICIPACION` | 11.804 |
| `CC_DASHBOARD` | 176 |
| `SP_DISCIPLINAS_COMPARADAS` | 83 |
| `SP_PARTICIPACION_POR_PERIODO` | 460 |
| `SP_PARTICIPACION_POR_UBICACION` | 2.161 |

Los números pueden variar si cambian los CSV de entrada.
