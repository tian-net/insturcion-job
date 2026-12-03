# 1 · Prerrequisitos

| Herramienta | Versión mínima | Verificación |
|---|---|---|
| Java (JDK) | 17 | `java -version` |
| Maven | wrapper incluido (`mvnw`) | `.\mvnw -v` |
| Docker Desktop | 4.x | `docker --version` |
| Node.js | 18 (recomendado 20+) | `node -v`, `npm -v` |
| Git | cualquiera | `git --version` |

## Verificación rápida

```powershell
java -version
docker --version
node -v
npm -v
git --version
```

## Estructura de carpetas esperada

```
C:\...\vg-jobs-inteligenciadeportiva\      <- jobs Spark + backend
C:\...\vg-web-inteligenciadeportiva\       <- frontend React
```

## Clonar los repos (si aún no los tienes)

```powershell
git clone https://gitlab.com/vallegrande/ase242s5_bgd3/vg-jobs-inteligenciadeportiva.git
git clone https://gitlab.com/vallegrande/ase242s5_bgd3/vg-web-inteligenciadeportiva.git
```

## Ramas

Trabaja sobre `develop` (o sobre tu rama feature y luego merge):

```powershell
git checkout develop
git pull origin develop
```
