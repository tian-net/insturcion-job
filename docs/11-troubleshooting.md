# 11 · Solución de problemas

| Síntoma | Causa probable | Solución |
|---|---|---|
| `ORA-12505` | URL con SID (`:XE`) en vez de service name | Usa `jdbc:oracle:thin:@//localhost:1521/XEPDB1` |
| `Connection refused` | Contenedor aún arrancando o sin puerto publicado | Espera "DATABASE IS READY TO USE!" / recrea con `-p 1521:1521` |
| `ORA-01017` (usuario/clave) | Credenciales distintas a las del contenedor | Ajusta `DB_USER`/`DB_PASSWORD` en `.env` o en el script |
| `ORA-00942` (tabla no existe) | La tabla no se ha cargado | Ejecuta el job y luego `job-carga-oracle` |
| `ORA-00904` (columna inválida) | Tabla creada con una versión anterior del mapeo | `DROP TABLE <TABLA> PURGE;` y volver a cargar (se recrea) |
| "no ves" las tablas con sqlplus | `sqlplus` entró al CDB raíz | Añade `@//localhost:1521/XEPDB1` |
| Spark se queda colgado al iniciar | Host del driver no resuelto | `$env:SPARK_LOCAL_IP='127.0.0.1'` (los scripts ya lo hacen) |
| Job bloqueado (exit 2) | Rechazos > tolerancia | Sube `-Threshold` (ej. `0.30`) o revisa `quarantine/` |
| `JobType no soportado para carga Oracle` | `COBERTURA_PROGRAMAS` o `PROCESAMIENTO_DATOS` | No tienen mapeo de carga; sus pantallas no usan Oracle |
| `Puerto 8080 ocupado` | Otro backend corriendo | `netstat -ano | findstr 8080` y cierra el proceso |
| `Puerto 5173 ocupado` | Otra instancia de Vite | Cierra la anterior o `npm run dev -- --port 5174` |
| Web muestra datos de ejemplo | Falta `.env` / backend apagado | Crea `.env` con `VITE_API_BASE_URL` y arranca el backend |
| Swagger "se congela" con participación | El listado completo devuelve ~10 MB | Usa `/api/participacion/pagina?page=0&size=25` o la web; evita "Try it out" con el listado completo |
| `script.ps1` falla con "La longitud de la cadena no puede ser cero" | Línea del `.env` con `=` y sin nombre (decorativa) | Coméntala con `#` o bórrala; toda línea no comentada debe ser `NOMBRE=valor` |
| Participación tarda minutos / `Connection is not available` | Se pedía el listado completo (35k filas) y las cancelaciones rompían el pool | La web usa `/resumen` y `/pagina`; verifica `defaultRowPrefetch=1000`, `ReadTimeout` y `keepalive-time` |
| `no main manifest attribute` al ejecutar un jar | Ese módulo no define `job.main-class` | Usa el script del módulo o `java -cp` con la clase principal |
| Los scripts `run-*.ps1` piden compilar | JAR ausente | `.\\mvnw.cmd -pl <módulo> -am verify` |
| `.env` aparece en `git status` | Alguien lo trackeó por error | `git rm --cached .env`; debe quedar en `.gitignore` |
| `docker cp` falla con ruta | Espacio en la ruta | Usa comillas: `"$env:TEMP\\archivo.sql"` |
| Script bloqueado por ExecutionPolicy | Política de PowerShell | `powershell -ExecutionPolicy Bypass -File .\\scripts\\run-all.ps1` |

## Comandos de diagnóstico útiles

```powershell
docker ps
docker logs --tail 30 oracle-xe
netstat -ano | findstr "8080 5173"
java -version
Get-Content runtime\jobs\<runId>\result.json
Get-Content runtime\jobs\<runId>\quality.json
```
