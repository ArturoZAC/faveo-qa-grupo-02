# Grupo 02 — Pruebas de Software (UTP) — Faveo Helpdesk

Repositorio de evidencias del informe final PC3. Contiene los planes, colecciones y resultados de las pruebas de rendimiento y de API REST ejecutadas sobre **Faveo Helpdesk Community v1.11.1**.

> El código fuente de Faveo **no** se copia en este repositorio. El sistema bajo prueba es el proyecto oficial: <https://github.com/ladybirdweb/faveo-helpdesk>.

## Integrantes

- Araujo Cunya, Arturo Zacarias — U21216834
- Loayza Rodriguez, Lady Luz — U22221489
- Roca Arrieta, Elvis — U23257699
- Tejada Morales, Rodrigo Alonso — U21200480
- Miranda Vigo, Jorge Luis — U19300800

## Contenido

| Ruta | Descripción | Responsable |
|---|---|---|
| `jmeter/CP-010-plan.jmx` | Plan de pruebas CP-010 (rendimiento) | Arturo Araujo |
| `jmeter/run-scenarios.ps1` | Ejecuta los 4 escenarios en modo no GUI | Arturo Araujo |
| `jmeter/results/` | `.jtl` y reportes HTML por escenario | Arturo Araujo |
| `postman/CP-008-faveo-api.postman_collection.json` | Colección CP-008 (API REST, 6 tests) | Arturo Araujo |
| `selenium/`, `sikulix/`, `appium/` | Evidencias de UI y móvil | Rodrigo Tejada |

## Entorno de pruebas

| Componente | Versión |
|---|---|
| Apache | 2.4.58 |
| PHP | 7.4.33 |
| MariaDB | 10.4.32 |
| Faveo Helpdesk | 1.11.1 (Laravel 5.6.39) |
| Apache JMeter | 5.6.3 |
| Newman | 6.2.3 |

El sistema se publica en `http://localhost:8080/faveo/public`. Si se usa el puerto 80, ajustar los comandos.

## CP-010 — Pruebas de rendimiento

### 1. Prueba previa (1 usuario)

```powershell
C:\apache-jmeter-5.6.3\bin\jmeter.bat -n -t jmeter\CP-010-plan.jmx -l jmeter\results\00-smoke.jtl -e -o jmeter\results\html-00-smoke -Jthreads=1 -Jramp=1 -Jloops=1 -Jhost=localhost -Jport=8080 -JloginPath=/faveo/public/auth/login -JticketPath=/faveo/public/create-ticket
```

Criterio de humo: **0 % de error** y que la respuesta sea la página esperada (el plan falla si llega un código distinto de 200 o una página de error de Laravel).

### 2. Escenarios

```powershell
cd jmeter
.\run-scenarios.ps1 -Port 8080
```

| Escenario | Usuarios | Ramp-up | Iteraciones | Muestras esperadas |
|---|---|---|---|---|
| 01-25u | 25 | 5 s | 2 | 100 |
| 02-50u | 50 | 10 s | 2 | 200 |
| 03-100u | 100 | 10 s | 2 | 400 |
| 04-200u | 200 | 15 s | 2 | 600 |

Cada iteración ejecuta 2 peticiones GET (`/auth/login` y `/create-ticket`).

### 3. Criterio de aprobación

Solo se evalúa el escenario de **100 usuarios**:

- Tiempo medio de respuesta < 2000 ms
- Throughput > 25 req/s
- Tasa de error < 2 %

Los escenarios de 25, 50 y 200 usuarios son análisis de capacidad, no criterios de aprobación.

## CP-008 — Contrato de API REST

La colección contiene la petición `GET {{base_url}}/api/v1/tickets` con 6 aserciones: status 200, Content-Type JSON, arreglo `data`, campos del ticket, tiempo < 2000 ms y metadatos de paginación (`total` y `current_page`).

```powershell
newman run postman\CP-008-faveo-api.postman_collection.json `
  --env-var "base_url=http://localhost:8080/faveo/public" `
  --env-var "auth_token=<TOKEN>" `
  --reporters cli,json --reporter-json-export postman\cp-008-newman.json
```

El token se genera con el usuario de prueba y **no se versiona**.

## Resultados

Ejecución real del 26/11/2026 sobre `http://localhost:8080/faveo/public`, 2 iteraciones por usuario, 2 peticiones GET por iteración.

| Escenario | Usuarios | Ramp-up | Muestras | Tiempo medio (ms) | P95 (ms) | Throughput (req/s) | Error (%) |
|---|---|---|---|---|---|---|---|
| 01 Carga Base | 25 | 5 s | 100 | 230.06 | 234.00 | 16.85 | 0.00 |
| 02 Carga Media | 50 | 10 s | 200 | 321.83 | 1007.15 | 10.41 | 0.50 |
| 03 Carga Alta | 100 | 10 s | 400 | 1247.90 | 7260.05 | 19.16 | 1.75 |
| 04 Estrés Pico | 200 | 15 s | 800 | 3448.21 | 17569.30 | 15.81 | 1.38 |

**CP-010 (criterio evaluado solo con 100 usuarios):** tiempo medio 1247.90 ms ✓ (< 2000), error 1.75 % ✓ (< 2 %), throughput 19.16 req/s ✗ (< 25). **Resultado: no cumple por throughput.**

CP-008 con Newman: **5 de 6 aserciones aprobadas**. Falla la aserción 4 porque el ticket no expone `subject`, `priority` ni `department` (devuelve `priority_id` y `dept_id`). La paginación sí existe: `total` y `current_page` están en la raíz de la respuesta.

## Hallazgos de la ejecución

- La ruta del informe `GET /api/v1/tickets` **no existe** (404). La ruta real es `GET /api/v1/helpdesk/tickets`.
- El token JWT se envía como `?token=`, no como header `Authorization: Bearer` (con Bearer responde 401 `Token not provided`).
- La respuesta sí trae metadatos de paginación de Laravel (`current_page`, `total`, `per_page`, `last_page`), al contrario de lo que indica el informe.
- XAMPP en Windows usa `mod_php`, **no PHP-FPM**: no hay proceso `php-fpm` en el sistema.
- Con el log general de MariaDB se midieron **~38 consultas por petición**, de las cuales **18 son la misma consulta a `social_media`** (`select * from social_media where provider = ? and key = ? limit 1`). Es el principal costo por petición.

## Ajustes aplicados al entorno (no al repositorio)

- XAMPP portable 7.4.33 en `C:\xampp74`, Apache en 8080 y MariaDB en 3306. El XAMPP original (`C:\xampp`) no se modificó.
- MariaDB: `back_log=500`, `max_connections=300`, `thread_pool_size=64`, `bind-address=127.0.0.1`.
- Dos correcciones mínimas en Faveo para que arranque en PHP 7.4:
  - `config/app.php`: `Unisharp\Laravelfilemanager` → `UniSharp\LaravelFilemanager` (el paquete declara el namespace con S mayúscula).
  - `app/Console/Commands/SetupTestEnv.php`: paréntesis en el ternario anidado (deprecado en PHP 7.4).
- `JWT_SECRET` agregado al `.env` local (no se versiona).


## Exclusiones

No se versionan: `.env`, `vendor/`, `node_modules/`, volcados de base de datos, contraseñas ni tokens.
