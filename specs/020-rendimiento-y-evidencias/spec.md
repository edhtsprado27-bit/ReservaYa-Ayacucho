# 020 · Rendimiento y evidencias técnicas

> **Estado:** implementado (iteración 17) · **Fecha:** 09/12/2026 · **Historias:** — (mejora técnica)  
> **Decisiones:** ADR-019 (región), ADR-020 (crecimiento de la base) · **Escenario de calidad:** EQ-01 · **Constitución:** reglas 3, 5 y 7

## 1. Por qué

El sistema ya cumple sus funciones, pero faltaban tres cosas para poder afirmar que está bien hecho por dentro:

1. **Las funciones y la base estaban en continentes distintos.** El 08/12/2026 el panel de Supabase mostró que la base está en us-east-1 (Virginia del Norte), mientras las funciones de Vercel corrían en São Paulo. Cada consulta a la base cruzaba de Brasil a EE. UU. (≈ 430 ms).
2. **Nadie había probado la base con muchos datos.** En producción hay pocas filas y «todo es rápido» no demuestra que siga rápido dentro de un año. Tampoco se sabía cuánto falta para el límite de 500 MB del plan gratuito de Supabase.
3. **La API no tenía pruebas que cualquiera pudiera ejecutar.** Las pruebas de Jest y E2E necesitan el proyecto instalado. Una colección de Postman permite que un evaluador pruebe la API publicada con dos clics.

## 2. Requisitos

| Código | Requisito |
|---|---|
| RT-1 | Las funciones de Vercel corren en la misma región que la base (`iad1`). Se mide antes y después con `GET /api/salud` |
| RT-2 | Scripts para llenar la base **local** con un año de uso (≈ 500 mil reservas) y medir cada pantalla como la cuenta que la usa. El script de datos se niega a correr fuera de la base local de pruebas |
| RT-3 | Ninguna pantalla pasa de **50 ms** en la base con un año de datos (el umbral de ADR-013 para volver a evaluar Redis) |
| RT-4 | Lo que se cambie en la base da **exactamente el mismo resultado** que antes, comprobado en PostgreSQL con casos borde, y corre en GitHub Actions |
| RT-5 | Medir el espacio que ocupa la base con un año de datos frente a los 500 MB del plan gratuito y dejar decidido qué hacer antes de llegar |
| RT-6 | Colección de Postman sin contraseñas ni claves: rutas públicas, cabeceras de caché y rutas privadas que rechazan sin sesión. No puede cambiar ningún dato aunque se ejecute contra producción |
| RT-7 | Reporte de cobertura de Jest como imagen para el informe |

## 3. Plan técnico

| Archivo | Cambio |
|---|---|
| `apps/web/vercel.json` | `"regions": ["iad1"]` (ADR-019; subido el 09/12/2026 en el commit `8779ae0`) |
| `database/analisis/datos-de-volumen.sql` | 84 locales, 205 canchas, 3 037 usuarios, 498 339 reservas y 377 635 pagos en ≈ 26 s, con semilla fija (siempre los mismos datos). Solo corre en `reservaya_e2e` |
| `database/analisis/medir-volumen.sql` | 8 pantallas medidas 15 veces cada una (mediana y p95) con la sesión de su cuenta; las reservas de prueba se deshacen |
| `database/migrations/015_rendimiento.sql` | Índice parcial `ix_bookings_por_atender` y `fn_reservas_futuras_cancha` sin la función que PostgreSQL llamaba fila por fila (ADR-020) |
| `database/pruebas/015_rendimiento.sql` | Compara la función nueva con la anterior en todas las canchas y en 7 casos borde; comprueba que sigue cerrada a las cuentas y que el índice existe. Corre en GitHub Actions |
| `database/analisis/analisis-bd.sql` | Secciones 8 (índice nuevo y su plan), 9 (espacio frente a 500 MB) y 10 (tamaño y uso de cada índice) |
| `database/analisis/resultados/` | Salidas de las mediciones: pocos datos, un año antes y después de 015, planes y espacio |
| `postman/` | Colección (33 pedidos, 110 comprobaciones; 111 contra producción) y entorno para la computadora local |
| `img/evidencias/cobertura-jest.png` | Reporte de cobertura de Jest |
| `.github/workflows/ci.yml` | El paso de pruebas de PostgreSQL también ejecuta `015_rendimiento.sql` |

## 4. Criterios de aceptación

| # | Caso | Resultado esperado | Resultado |
|---|---|---|---|
| 1 | `/api/salud` después de mover las funciones | `region: iad1` y la consulta a la base claramente menor que 430 ms | ✔ Mediana ≈ 66 ms (de 423–430 ms); login ≈ 53 ms (de 417–449 ms) |
| 2 | Las 8 pantallas con un año de datos, antes de 015 | Medir y encontrar lo que pase de 50 ms | Una pasó: «Locales publicados» del admin, **203 ms** |
| 3 | Las 8 pantallas con un año de datos, con 015 | Todas ≤ 50 ms | ✔ La más lenta, 7,7 ms (el admin); el catálogo 6,6 ms y el resto ≤ 3,1 ms |
| 4 | `fn_reservas_futuras_cancha` nueva frente a la anterior | Mismo número en todas las canchas y en los casos borde | ✔ `database/pruebas/015_rendimiento.sql` con pocos datos y con un año de datos |
| 5 | Una cuenta llama a `fn_reservas_futuras_cancha` | Sin permiso (solo la usan otras funciones) | ✔ SQL |
| 6 | Plan de ejecución del conteo de una cancha | `Index Only Scan using ix_bookings_por_atender`, `Heap Fetches: 0` | ✔ 0,07 ms |
| 7 | Espacio con un año de datos | Medido y con decisión | ✔ 404 MB (80,8 % de 500 MB); archivo o plan Pro al pasar de ~350 MB (ADR-020) |
| 8 | `datos-de-volumen.sql` en una base que no es la local | Se detiene sin tocar nada | ✔ Mensaje «Este script es solo para la base local de pruebas» |
| 9 | Colección de Postman contra la app local | 0 fallas | ✔ 33 pedidos, 110 comprobaciones, 0 fallas |
| 10 | Colección de Postman contra producción | 0 fallas y ningún dato cambiado | ✔ 111 de 111 (09/12/2026, 21:58). La primera corrida, 3 minutos antes, dio 110 de 111: `/api/salud` tardó 5,2 s por el arranque en frío de la función |
| 11 | k6 `sin-cdn` con las funciones en `iad1` | p95 igual o menor que en el Sprint 2 (171 ms catálogo, 494 ms grilla) | Parcial (09/12/2026): grilla ✔ 494 → 343 ms; catálogo ✘ 171 → 300 ms, porque sin CDN sale de la memoria del servidor y la función quedó más lejos de Ayacucho. Las dos muy por debajo de 1,5 s (EQ-01 cumple) y en el uso normal el catálogo sale de la CDN. Intercambio aceptado en ADR-019 |

### Cómo se probó (09/12/2026)

- **PostgreSQL 16** con el esquema real y las migraciones 004 a 015: `015_rendimiento.sql` y `014_directorio.sql` pasan con pocos datos y con un año de datos. La migración 015 se ejecutó dos veces seguidas sin errores.
- **Mediciones:** `database/analisis/resultados/` (tabla completa en `docs/06-pruebas-y-calidad/02-pruebas-de-carga-y-analisis-bd.md`, sección 6.2).
- **Postman (newman 6.2.3)** contra la app compilada con la base de pruebas: 33 de 33 pedidos, 110 de 110 comprobaciones.
- **Postman contra producción**, desde Ayacucho: 111 de 111, con 398 ms de promedio por pedido (`img/evidencias/postman-produccion.png`). La primera corrida encontró el arranque en frío de la función de Vercel (`img/evidencias/postman-arranque-en-frio.png`).
- **E2E (Playwright):** 28 de 28 desde una base nueva con las migraciones 004 a 015, en 1,8 minutos.
- **Jest:** 420 de 420 y la misma cobertura (99,35 % de líneas); ESLint y TypeScript sin errores.

## 5. Tareas

- [x] ADR-019 y `vercel.json` (subido antes, commit `8779ae0`)
- [x] Medición de `/api/salud` antes y después; ADR-019 con los números
- [x] Scripts de volumen y medición; resultados guardados
- [x] Migración 015, sus pruebas en PostgreSQL y el paso de GitHub Actions
- [x] ADR-020 y secciones 8 a 10 de `analisis-bd.sql`
- [x] Colección de Postman probada con newman
- [x] Imagen de la cobertura de Jest
- [x] Documentos: análisis de la base, API, modelo de datos, pruebas, integración, despliegue, plan, README y constitución
- [ ] Ejecutar `015_rendimiento.sql` en Supabase antes del push (usuario)
- [x] Ejecutar la colección de Postman contra producción y guardar las capturas en `img/evidencias/` (usuario, 09/12)
- [x] Repetir k6 `sin-cdn` con `iad1` y anotar el resultado (usuario, 09/12; `pruebas-carga/resultados/eq01-sin-cdn-iad1.json`)

### Mejoras futuras

- Archivar las reservas y pagos de más de 12 meses cuando la base pase de ~350 MB (ADR-020)
- Revisar en producción si `payments_booking_id_idx` se usa (sección 10 de `analisis-bd.sql`); si no, quitarlo libera ≈ 16 MB por año
- Ejecutar la colección de Postman en GitHub Actions contra cada despliegue de Vercel
- Medir cuánto tarda la primera visita después de un rato sin uso (arranque en frío, ≈ 5 s el 09/12) y, si los usuarios lo notan, evaluar las opciones de Vercel para mantener la función activa
