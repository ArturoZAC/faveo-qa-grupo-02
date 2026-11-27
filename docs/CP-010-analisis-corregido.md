# CP-010 — Resultados reales y texto corregido

Ejecución: 26/11/2026, Faveo Helpdesk v1.11.1 (Laravel 5.6.39) sobre XAMPP 7.4.33, Apache 2.4.54, MariaDB 10.4.27, Windows. JMeter 5.6.3, modo no GUI (`-n`), 2 iteraciones por usuario, 2 peticiones GET por iteración (`/auth/login` y `/create-ticket`).

Rutas verificadas con petición real: ambas responden HTTP 200.

## Tabla 7 actualizada

| Escenario de carga | Usuarios virtuales | Ramp-up | Muestras | Tiempo medio (ms) | P95 (ms) | Throughput (req/s) | Error (%) |
|---|---|---|---|---|---|---|---|
| Escenario 1: Carga Base | 25 | 5 s | 100 | 230.06 | 234.00 | 16.85 | 0.00 |
| Escenario 2: Carga Media | 50 | 10 s | 200 | 321.83 | 1007.15 | 10.41 | 0.50 |
| Escenario 3: Carga Alta | 100 | 10 s | 400 | 1247.90 | 7260.05 | 19.16 | 1.75 |
| Escenario 4: Estrés Pico | 200 | 15 s | 800 | 3448.21 | 17569.30 | 15.81 | 1.38 |

Fuente: `jmeter/results/0X-*.jtl` y `jmeter/results/html-0X-*/index.html`. Prueba previa de 1 usuario: 2 muestras, 0 % de error, HTTP 200 (`00-smoke.jtl`).

## Veredicto de CP-010

El criterio se evalúa **solo con 100 usuarios**:

| Criterio | Umbral | Medido | Resultado |
|---|---|---|---|
| Tiempo medio | < 2000 ms | 1248 ms | Cumple |
| Throughput | > 25 req/s | 19.1 req/s | No cumple |
| Tasa de error | < 2 % | 1.75 % | Cumple |

**CP-010: no cumple, únicamente por throughput.** Los escenarios de 25, 50 y 200 usuarios son análisis de capacidad y no forman parte del criterio.

## Texto corregido para la sección 10.4

> La Tabla 7 consolida los cuatro escenarios ejecutados con Apache JMeter 5.6.3 en modo no GUI sobre el entorno local. La prueba previa de un usuario confirmó 0 % de error y HTTP 200 en las rutas `/auth/login` y `/create-ticket`, por lo que la carga se ejecutó sobre el sistema operativo.
>
> El sistema sostiene 25 usuarios con un tiempo medio de 230 ms (P95 de 234 ms) y cero errores. Con 50 usuarios el tiempo medio sube a 322 ms y aparece un 0.5 % de error. Con 100 usuarios —escenario que define el criterio de aceptación— el tiempo medio es de 1248 ms, por debajo del umbral de 2000 ms, y el error es de 1.75 %, por debajo del 2 %; sin embargo, el throughput medido es de 19.1 req/s, inferior a los 25 req/s exigidos, por lo que el caso no cumple el criterio. Con 200 usuarios el tiempo medio llega a 3448 ms y el P95 a 17.4 s, lo que confirma la degradación progresiva.
>
> El análisis de causa raíz **no atribuye el comportamiento a PHP-FPM**: XAMPP sobre Windows ejecuta PHP como módulo de Apache (`mod_php`) y no hay procesos `php-fpm` en el sistema; además, el valor `pm.max_children` no existe en esta configuración. Tampoco se alcanzó el límite de conexiones de MariaDB: el máximo observado fue de 62 conexiones simultáneas frente al centenar y medio disponible. La evidencia apunta al costo por petición: el registro general de MariaDB muestra alrededor de 38 consultas por petición, de las cuales 18 corresponden a la misma consulta sobre `social_media` (`select * from social_media where provider = ? and key = ? limit 1`), repetida para cada proveedor. A ello se suma que cada petición abre una conexión nueva, sin reutilización.
>
> Como recomendación se propone almacenar en caché la configuración de redes sociales y de ajustes del sistema, reducir el número de consultas por petición, habilitar conexiones persistentes y, ya en infraestructura, migrar a un servidor con PHP-FPM y un pool de workers dimensionado. No se recomienda aumentar `max_connections` como medida principal, porque ese límite no fue el que se agotó.

## Correcciones al informe

1. **Figura 8**: la captura actual muestra 100 % de error y no corresponde a la Tabla 7. Debe reemplazarse por el dashboard del escenario de 100 usuarios (`jmeter/results/html-03-100u/index.html`).
2. **RTM (Panel B)**: CP-010 figura como Fallido por los 200 usuarios. El criterio se evalúa con 100 usuarios; el veredicto correcto es "No cumple" por throughput (19.1 req/s < 25).
3. **CP-008**: la ruta `GET /api/v1/tickets` no existe (404). La ruta real es `GET /api/v1/helpdesk/tickets`, con el token en `?token=`. La respuesta sí incluye `total` y `current_page`; la aserción que falla es la de campos del ticket (`subject`, `priority` y `department` no están en el JSON).
4. **INC-004**: el texto lo usa para rendimiento y el Panel C para la paginación de la API. Debe quedar con un solo significado (coordinar con Jorge).
5. **Entorno**: el informe declara Apache 2.4.58, PHP 7.4.33 y MariaDB 10.4.32. Esa combinación no corresponde a un mismo XAMPP: 2.4.58 y 10.4.32 vienen del XAMPP con PHP 8.2; el XAMPP 7.4.33 trae Apache 2.4.54 y MariaDB 10.4.27.

## Capturas a tomar

1. `php -v` mostrando PHP 7.4.33 y `httpd -v` mostrando Apache 2.4.54.
2. `tasklist | findstr /i php-fpm` sin resultados, como evidencia de que no hay PHP-FPM.
3. `curl` a `/faveo/public/auth/login` y `/faveo/public/create-ticket` con HTTP 200.
4. Consola de la prueba de 1 usuario: 2 muestras, 0 % de error.
5. Dashboard HTML del escenario de 100 usuarios: tabla de métricas y gráfico de tiempos.
6. Dashboard HTML del escenario de 200 usuarios (análisis de capacidad).
7. Aggregate Report de 100 usuarios con la columna de percentiles.
8. Newman: resumen con 5/6 aserciones y el detalle del fallo del campo `subject`.
9. Postman/Newman: `GET /api/v1/tickets` con 404 frente a `GET /api/v1/helpdesk/tickets` con 200.
10. Log general de MariaDB con el conteo de consultas por petición (evidencia del cuello de botella).
