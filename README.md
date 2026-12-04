# Instrucciones — Jobs Spark + Oracle XE + Backend + Web

Guía con los **mismos scripts y estilo del profe**:

```
.env  ->  script.ps1  ->  scripts\run-*.ps1  ->  job-carga-oracle  ->  Oracle XE
      ->  scripts\start-backend.ps1  ->  start-frontend.ps1  ->  web
```

## Repositorios

| Repo | Contenido |
|---|---|
| `vg-jobs-inteligenciadeportiva` (GitLab) | Jobs Spark + job de carga/lectura + backend |
| `vg-web-inteligenciadeportiva` (GitLab) | Frontend React + Vite |

> Este repo (`insturcion-job`) contiene **solo documentación y scripts**.

## Inicio rápido (estilo profe)

```powershell
# 1) Oracle corriendo (ver docs/02)
docker ps --filter "name=oracle-xe"

# 2) Configura el .env en la raíz del repo de jobs (una sola vez)
#    DB_URL, DB_USER, DB_PASSWORD (+ opcional S3_*)
cd C:\ruta\a\vg-jobs-inteligenciadeportiva
.\script.ps1                              # carga el .env en la sesión

# 3) Corre el job y carga a Oracle
.\scripts\run-participacion.ps1 -RunId "us5-demo-001"
java -jar spark-worker\job-carga-oracle\target\job-carga-oracle.jar runtime\jobs\us5-demo-001 runtime\carga

# 4) Backend
.\scripts\start-backend.ps1               # http://localhost:8080

# 5) Web (otra terminal)
cd C:\ruta\a\vg-web-inteligenciadeportiva
.\start-frontend.ps1                      # http://localhost:5173
```

## Índice

1. [Prerrequisitos](docs/01-prerrequisitos.md)
2. [Oracle XE en Docker](docs/02-oracle-docker.md)
3. [Variables de entorno (.env)](docs/03-variables-entorno.md)
4. [Compilar](docs/04-compilar.md)
5. [Ejecutar los jobs](docs/05-ejecutar-jobs.md)
6. [Carga y lectura de Oracle](docs/06-carga-y-lectura.md)
7. [Backend](docs/07-backend.md)
8. [Frontend](docs/08-frontend.md)
9. [Todo en uno](docs/09-todo-en-uno.md)
10. [Verificación](docs/10-verificacion.md)
11. [Solución de problemas](docs/11-troubleshooting.md)
12. [Estado del equipo](docs/12-estado-equipo.md)
13. [Configuración final del .env (con AWS temporal)](docs/13-env-final.md)
14. [Job de carga y lectura a Oracle (cómo funciona)](docs/14-job-carga-y-lectura.md)
15. [Guía de defensa: carga, lectura, mi job y back↔front](docs/15-defensa-oral.md)

## Plantillas de entorno

En la carpeta [`env/`](env/) están los archivos listos para copiar:

| Plantilla | Copiar como |
|---|---|
| `env/vg-jobs.env.example` | `vg-jobs-inteligenciadeportiva\.env` |
| `env/vg-web.env.example` | `vg-web-inteligenciadeportiva\.env` |

