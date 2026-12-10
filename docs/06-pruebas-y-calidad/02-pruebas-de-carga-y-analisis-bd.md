# Pruebas de carga, de calidad y análisis de la base de datos

> **Proyecto:** ReservaYa Ayacucho · **Herramientas:** k6 v2.4.0, Supabase (PostgreSQL, `pg_stat_statements`), Vercel Firewall · **Versión:** 1.1  
> **Specs:** `specs/008-pruebas-de-calidad/spec.md` (Sprint 2) y `specs/020-rendimiento-y-evidencias/spec.md` (secciones 6.2 a 8) · **Scripts:** `pruebas-carga/` · **Consultas:** `database/analisis/`  
> **Fechas de ejecución:** 19/11/2026 (k6, contra la web publicada https://reservaya-ayacucho.vercel.app) y 08–09/12/2026 (región de las funciones y base con un año de datos)

---

## 1. Objetivo

Comprobar con pruebas, sobre el sistema publicado, si la arquitectura cumple los escenarios de calidad del documento `01-analisis-de-sistema/08-escenarios-atributos-calidad.md`, y analizar cómo se comportan la base de datos y la estrategia de caché (ADR-004) bajo carga.

## 2. Entorno de la prueba

| Elemento | Detalle |
|---|---|
| Sistema probado | Producción: Vercel (plan Hobby, funciones en São Paulo `gru1`) + Supabase (plan gratuito, **us-east-1, Virginia del Norte**). Corrección del 08/12/2026: los documentos decían que la base estaba en São Paulo; el panel de Supabase muestra us-east-1. En estas pruebas cada consulta a la base cruzaba de Brasil a EE. UU. (ver ADR-019) |
| Generador de carga | Una PC con Windows en Ayacucho, conexión doméstica, k6 v2.4.0 |
| Datos | 6 locales publicados (5 «Demo» + 1 de prueba) con sus canchas, horarios y tarifas |
| Comportamiento simulado | Cada usuario virtual abre el mapa (`GET /api/canchas`), mira 1–3 s, abre la grilla de un local y un día al azar de la semana (`GET /api/disponibilidad`) y mira 5–10 s antes de repetir |

---

## 3. EQ-01 · Rendimiento

**Medida:** el 95 % de las consultas responde en ≤ 1,5 s, con menos del 1 % de errores, con 100 usuarios simultáneos.

### 3.1 Resultados

| Perfil | Usuarios | Duración | Pedidos | Catálogo p95 | Grilla p95 | Errores | ¿Cumple? |
|---|---|---|---|---|---|---|---|
| `humo` | 5 | 35 s | 35 | 283 ms | 689 ms | 0 % | ✔ |
| `base` (con CDN) | 100 | 4 min | ≈ 4 390 (2 196 visitas) | ver `resultados/eq01-base.html` | ver `resultados/eq01-base.html` | 1 pedido (corte de red del cliente) | ✔ |
| `sin-cdn` | 100 | 4 min | 4 323 | **171 ms** | **494 ms** | **0,02 %** (1 de 4 323) | ✔ |
| `progresivo` | 100 → 2 000 | 12 min | 71 675 | 26,7 s | 24,5 s | 16,9 % | ✘ (ver 3.3) |

Detalle del perfil `sin-cdn` (el caso más exigente con 100 usuarios, porque cada pedido salta el CDN y llega al servidor):

| Métrica | Catálogo | Grilla |
|---|---|---|
| Promedio | 139 ms | 296 ms |
| Mediana | 122 ms | 278 ms |
| p90 | 148 ms | 331 ms |
| p95 | 171 ms | 494 ms |
| Pedidos / errores | 2 161 / 1 | 2 161 / 0 |

**Conclusión:** con 100 usuarios simultáneos **EQ-01 se cumple con amplio margen**, incluso sin CDN: el p95 más alto (494 ms) es la tercera parte del límite. El único error en cada prueba fue un corte de la conexión doméstica que generaba la carga (`wsarecv` en `192.168.1.4`), no una respuesta de error del sistema.

### 3.2 La caché medida en la base de datos

Antes de cada prueba se reiniciaron los contadores de PostgreSQL (`pg_stat_statements_reset()`) y al terminar se contaron las consultas que llegaron de verdad a la base (sección 7 de `analisis-bd.sql`):

| Prueba | Endpoint | Pedidos de k6 | Consultas en la base | Absorbido por la caché | Tiempo en la base (promedio) |
|---|---|---|---|---|---|
| `sin-cdn` (100 usuarios) | Catálogo | 2 161 | **29** | **98,7 %** (memoria 30 s) | 2,26 ms |
| `sin-cdn` (100 usuarios) | Grilla | 2 161 | 2 161 | 0 % (sin CDN, a propósito) | 2,11 ms |
| `progresivo` (2 000 usuarios) | Catálogo | 36 066 | **16** | **99,96 %** (CDN 60 s + memoria 30 s) | 14,29 ms |
| `progresivo` (2 000 usuarios) | Grilla | 35 608 | **3 672** | **89,7 %** (CDN 5 s) | 3,19 ms |

![Consultas a la base durante la prueba sin CDN](../../img/evidencias/k6-bd-consultas-sin-cdn.png)

![Consultas a la base durante la prueba de 2 000 usuarios](../../img/evidencias/k6-bd-consultas-2000-usuarios.png)

Lo que muestran estos números:

1. **Cada capa de caché hace su parte.** Sin CDN, la caché en memoria del servidor (`CatalogoEnCache`, patrón Decorator) evitó el 98,7 % de las consultas del catálogo. Con CDN, de 59 568 respuestas correctas 59 509 salieron de Vercel sin tocar el servidor (`X-Vercel-Cache`: 54 692 HIT y 4 817 STALE; solo 59 MISS).
2. **La carga de la base no depende de cuántos usuarios hay, sino de cuántas combinaciones distintas se piden y del tiempo de la caché.** La grilla tiene 42 combinaciones (6 locales × 7 días) y se renueva cada 5 s: con 2 000 usuarios llegaron 3 672 consultas en 12 minutos (≈ 5 por segundo), cuando k6 hizo 35 608 pedidos.
3. **La base de datos no es el cuello de botella:** respondió en 2–3 ms en promedio, con 100 y con 2 000 usuarios. Casi todo el tiempo que mide k6 es el viaje por internet (Ayacucho → Vercel → Supabase).
4. **El tiempo corto de la grilla (5 s) es intencional:** los horarios deben verse casi en vivo. Aunque la caché mostrara un horario ya tomado, la base impide la doble reserva (ver EQ-02).

### 3.3 Prueba progresiva hasta 2 000 usuarios

| Métrica | Valor |
|---|---|
| Pedidos | 71 675 (97 por segundo en promedio) |
| Respuestas correctas | 59 569: mediana **111 ms**, p90 198 ms, p95 **1,09 s** |
| Pedidos sin respuesta | 12 106 (16,9 %): tiempo agotado (60 s) o conexión cortada |
| Firewall de Vercel | Allowed 69,0 mil · **Challenged 12,5 mil por la regla «DDoS Mitigation»** |

![Firewall de Vercel durante la prueba](../../img/evidencias/vercel-firewall-ddos.png)

**Qué pasó:** al subir la carga desde **una sola IP**, la protección automática anti-DDoS de Vercel interpretó el tráfico como un ataque y empezó a exigir una verificación de navegador (*challenge*). k6 no es un navegador y no puede resolverla, por eso esos pedidos quedaron sin respuesta. El número de pedidos «Challenged» en Vercel (12,5 mil) coincide con los pedidos fallidos en k6 (12 106).

Evidencias de que **el sistema no se saturó**:

- Las respuestas que sí llegaron siguieron siendo rápidas (mediana 111 ms, p95 1,09 s, dentro del límite de EQ-01).
- La base de datos respondió en 3,2 ms en promedio durante toda la prueba.
- Mientras k6 recibía `403` desde la IP de la prueba, la web cargaba normal desde un celular con datos móviles: solo se frenaba a esa IP.
- Minutos después, desde la misma IP, el catálogo volvió a responder `200` y las pruebas EQ-02 y EQ-04 corrieron sin errores.

**Conclusión:** con 2 000 usuarios desde una sola IP no se puede medir el límite del sistema, porque antes actúa la protección de la plataforma. Eso también es un resultado de calidad: el sistema se defiende de una carga anómala sin caerse para los demás usuarios, lo que favorece la disponibilidad (EQ-03). Para medir el límite real haría falta repartir la carga entre muchas IP (por ejemplo, Grafana Cloud k6), lo que queda como trabajo futuro.

---

## 4. EQ-02 · Consistencia: reservas simultáneas

**Medida:** con 50 pedidos simultáneos por el mismo horario se crea exactamente una reserva y los demás reciben `409 Conflict`.

**Cómo se probó** (`eq02-concurrencia.js`): 5 cuentas de jugador de prueba (`k6.jugador1…5@reservaya.test`), 50 usuarios virtuales que esperan la misma hora exacta y envían `POST /api/reservas` por el mismo horario (dentro de ~25 días), cada uno con su propia clave de idempotencia. Al final, k6 revisa la grilla y cancela la reserva ganadora.

| Resultado | Esperado | Obtenido |
|---|---|---|
| Reservas creadas (`201`) | 1 | **1** ✔ |
| Rechazos `409 HORARIO_OCUPADO` | 49 | **49** ✔ |
| Otras respuestas o errores | 0 | **0** ✔ |
| Tiempo de respuesta | — | mediana 1,51 s, máximo 2,49 s |

**Conclusión: EQ-02 se cumple.** La garantía es la restricción `EXCLUDE USING gist (court_id WITH =, period WITH &&)` de `bookings` (ADR-011). Los tiempos de 1,5–2,5 s son esperables: `fn_reservar` toma un candado por persona (`pg_advisory_xact_lock`), así que los 10 pedidos de cada cuenta se atienden uno tras otro, y entre cuentas distintas compiten en el `EXCLUDE`. En el uso real una persona hace un solo pedido.

---

## 5. EQ-04 · Seguridad: operaciones protegidas

**Medida:** se rechaza el 100 % de los intentos no autorizados y ninguna respuesta expone datos sensibles.

| Intento | Sin sesión | Como jugador |
|---|---|---|
| Registrar una cancha | `401 SIN_SESION` | `403 SOLO_DUENOS` |
| Corregir una cancha publicada | `401 SIN_SESION` | `403 SOLO_DUENOS` |
| Quitar una cancha publicada | `401 SIN_SESION` | `403 SOLO_DUENOS` |
| Aprobar o rechazar un local | `401 SIN_SESION` | `403 SOLO_ADMIN` |
| Cambiar el Yape de un local ajeno | `401 SIN_SESION` | `403 LOCAL_AJENO` |
| Confirmar un pago ajeno | `401 SIN_SESION` | `404 PAGO_NO_ENCONTRADO` |
| Cancelar una reserva ajena | `401 SIN_SESION` | `404 RESERVA_NO_ENCONTRADA` |
| Pagar una reserva ajena | `401 SIN_SESION` | `404 RESERVA_NO_ENCONTRADA` |

| Verificación | Resultado |
|---|---|
| Intentos aceptados | **0 de 16** ✔ |
| Respuestas con datos sensibles (tokens, rutas de comprobantes, números de Yape) | **0** ✔ |
| «Mis reservas» sin sesión | Lista vacía ✔ |
| Catálogo antes / después | 6 / 6 canchas; el local atacado sigue publicado ✔ |

**Conclusión: EQ-04 se cumple.** Los rechazos vienen de la base de datos (funciones `SECURITY DEFINER` que validan `auth.uid()` y el rol, ADR-010), no solo de la web. Para pagos y reservas ajenos se responde `404` en lugar de `403`, así nadie puede averiguar si un identificador existe.

---

## 6. Análisis de la base de datos

### 6.1 Diseño y lo observado en el Sprint 2

| Aspecto | Diseño | Lo que se observó |
|---|---|---|
| Doble reserva | `EXCLUDE USING gist` (`bookings_no_overlap`) sobre `court_id` y `period`, solo para reservas activas | 50 pedidos simultáneos → 1 reserva (EQ-02) |
| Consulta más frecuente: «¿este horario está ocupado?» | Usa el mismo predicado que el `EXCLUDE` para aprovechar su índice GiST | Con pocas filas PostgreSQL lee la tabla completa (es más barato); con un año de datos elige el índice solo (sección 6.2) |
| Límite de 2 reservas por pagar | Índice `ix_bookings_jugador_estado (player_id, status, hold_expires_at)` | Se revisa en cada reserva sin leer toda la tabla |
| Tiempo de las funciones | `fn_catalogo_canchas` y `fn_disponibilidad_local` | 2–3 ms en promedio; 14 ms el catálogo con 2 000 usuarios |
| Acceso a datos | Tablas sensibles cerradas a la API (`REVOKE`, RLS); todo pasa por funciones `fn_*` | 0 datos expuestos (EQ-04) |
| Carga sobre la base | La caché en capas (ADR-004) separa la cantidad de usuarios de la cantidad de consultas | 71 675 pedidos → 3 688 consultas |

Las secciones 1 a 10 de `database/analisis/analisis-bd.sql` (restricciones, índices, tamaños, `EXPLAIN ANALYZE`, verificación de cruces, espacio usado) son de solo lectura y se pueden ejecutar en el SQL Editor de Supabase para ver el detalle.

### 6.2 La base con un año de datos (spec 020)

Hoy la base de producción tiene pocas filas, así que «todo es rápido» no prueba nada. Para saber cómo se comporta cuando crezca se llenó la base **local** de pruebas con datos de un año de uso y se midió cada pantalla como la cuenta que la usa.

**Cómo se hizo** (se puede repetir en cualquier computadora con PostgreSQL):

```
cd apps/web
npm run e2e:base
psql "$E2E_DATABASE_URL" -q -f ../../database/analisis/medir-volumen.sql
psql "$E2E_DATABASE_URL" -q -f ../../database/analisis/datos-de-volumen.sql
psql "$E2E_DATABASE_URL" -q -f ../../database/analisis/medir-volumen.sql
```

- `datos-de-volumen.sql` se niega a correr si la base no se llama `reservaya_e2e`: nunca toca Supabase.
- `medir-volumen.sql` repite cada consulta 15 veces con la sesión de la cuenta que la usa (sin sesión, jugador, dueño y administrador) e informa la mediana y el p95. Las reservas que hace para medir `fn_reservar` se deshacen al momento.
- Son tiempos de la base sola, sin la red: muestran si una consulta se vuelve lenta al crecer la tabla.

| Datos simulados | Cantidad |
|---|---|
| Locales | 84 (60 reciben reservas, 20 del directorio y 4 de las pruebas E2E) |
| Canchas | 205 (3 por local con reservas y 1 por local del directorio) |
| Usuarios | 3 037 (3 000 jugadores, 30 dueños y las cuentas de las pruebas E2E) |
| Reservas | 498 339 (365 días hacia atrás y 30 hacia adelante, de 8 a. m. a 11 p. m., con todos los estados) |
| Pagos | 377 635 (Yape, de las reservas web) |
| Tiempo de carga | ≈ 26 s |

**Resultados** (mediana / p95 en milisegundos, PostgreSQL 16 local):

| Pantalla | Cuenta | Pocos datos (hoy) | Un año, antes de 015 | Un año, con 015 |
|---|---|---|---|---|
| Mapa: catálogo (`GET /api/canchas`) | Sin sesión | 0,43 / 0,64 | 6,60 / 6,87 | 6,64 / 6,85 |
| Ficha del local | Sin sesión | 0,36 / 0,42 | 0,42 / 0,46 | 0,39 / 0,45 |
| Grilla de un día (`GET /api/disponibilidad`) | Sin sesión | 1,06 / 1,17 | 2,43 / 2,50 | 2,85 / 2,92 |
| Mis reservas | Jugador | 0,45 / 0,53 | 1,07 / 1,17 | 1,08 / 1,20 |
| Reservar (`fn_reservar` completo) | Jugador | 1,34 / 1,88 | 1,78 / 2,51 | 1,85 / 2,65 |
| Agenda del día | Dueño | 1,00 / 1,92 | 2,12 / 2,46 | 2,22 / 2,69 |
| Pagos por revisar | Dueño | 0,75 / 0,81 | 3,28 / 3,45 | 3,04 / 3,49 |
| Locales publicados (panel) | Administrador | 0,38 / 0,47 | **203,01 / 228,38** | **7,66 / 8,20** |

**Lo que se encontró y se corrigió:**

1. Siete de las ocho pantallas siguen en 7 ms o menos con medio millón de reservas (la más pesada es el catálogo, 6,6 ms, porque arma los 83 locales con sus precios y servicios): sus índices funcionan.
2. El panel del administrador pasó de 0,4 ms a **203 ms**. Para cada una de las 205 canchas contaba sus «reservas por atender» (las que todavía no se juegan y no están canceladas). La función `fn_reservas_futuras_cancha` revisaba el estado de cada reserva con otra función (`fn_estado_visible`) que PostgreSQL no puede integrar en la consulta, así que la llamaba una vez por fila y leía la tabla completa de reservas de cada cancha.
3. La **migración 015** (`database/migrations/015_rendimiento.sql`) agrega el índice parcial `ix_bookings_por_atender (court_id, ends_at) INCLUDE (status, hold_expires_at)`, solo para las reservas por pagar, en revisión o confirmadas, y escribe la condición dentro de la consulta. Resultado: **203 → 7,7 ms** en el panel, con el mismo resultado para todas las canchas (lo comprueba `database/pruebas/015_rendimiento.sql`, que compara la función nueva con la anterior en casos borde: reserva que ya terminó, en juego, apartado vencido, apartado vigente, en revisión, cancelada y completada).
4. El mismo conteo se usa en otras cuatro funciones: la configuración del local que ve el dueño, quitar una cancha, suspender un local y pasarlo al directorio (no se permite si quedan reservas por atender). Todas ganan la misma mejora sin cambiar su código.

**Evidencia en el plan de ejecución** (`database/analisis/resultados/4-volumen-indices-y-espacio.txt`):

| Consulta | Plan | Tiempo |
|---|---|---|
| Reservas por atender de una cancha (sección 8b) | `Index Only Scan using ix_bookings_por_atender`, `Heap Fetches: 0`: responde solo con el índice, sin leer la tabla | 0,07 ms (176 reservas contadas) |
| Las 205 canchas a la vez (sección 8c) | Una llamada por cancha | 4,4 ms |
| «¿Este horario está ocupado?» (sección 4c) | `Index Only Scan using bookings_no_overlap`, elegido por PostgreSQL sin forzarlo | 0,45 ms |

### 6.3 Espacio frente al plan gratuito de Supabase

El plan gratuito de Supabase permite **500 MB** de base de datos por proyecto. Con un año de datos (sección 9 de `analisis-bd.sql`):

| Tabla | Filas | Datos | Índices | Total |
|---|---|---|---|---|
| `bookings` | 498 339 | 91 MB | 193 MB | 284 MB |
| `payments` | 377 635 | 45 MB | 63 MB | 109 MB |
| Resto | — | — | — | ≈ 3 MB |
| **Base completa** | | | | **404 MB (80,8 % de 500 MB)** |

Lo que significa:

- Con **60 locales y unas 7 reservas por cancha al día**, el plan gratuito alcanza para **aproximadamente un año** de historial. En Supabase hay que sumar lo que ocupan sus propios esquemas (cuentas, archivos), así que el margen real es algo menor.
- Dos tercios del espacio de `bookings` son índices. El más grande es `bookings_no_overlap` (58 MB), que no se puede quitar porque es el que impide la doble reserva. El índice nuevo de la migración 015 ocupa solo 2,8 MB porque es parcial (guarda las reservas por atender, no el historial).
- `payments_booking_id_idx` (16 MB) no se usó en la medición: `ix_payments_reserva_estado` empieza por la misma columna y cubre sus consultas. Es candidato a quitarse más adelante, después de revisar las estadísticas de producción (sección 10) durante unas semanas.

**Qué hacer cuando la base pase de ~350 MB** (decisión registrada, no implementada todavía porque hoy la base es pequeña):

1. Archivar las reservas y pagos de más de 12 meses (pasarlos a un archivo o a otra tabla) y borrarlos de las tablas activas.
2. Si el sistema ya tiene ingresos, pasar al plan Pro de Supabase (US$25 al mes, 8 GB de disco por proyecto).

La sección 9 de `analisis-bd.sql` muestra el porcentaje usado; conviene revisarla una vez al mes.

---

## 7. Región de las funciones (ADR-019)

El 08/12/2026 el panel de Supabase mostró que la base está en **us-east-1 (Virginia del Norte, EE. UU.)**, mientras las funciones de Vercel corrían en `gru1` (São Paulo). Cada consulta a la base viajaba entre Brasil y EE. UU. Desde el 09/12 las funciones corren en `iad1` (Washington, D. C.), junto a la base (`apps/web/vercel.json`).

Medición con `GET /api/salud`, que hace una consulta a la base y otra al servicio de login y devuelve cuánto tardó cada una:

| Componente | Antes (`gru1`, 08/12) | Después (`iad1`, 09/12) |
|---|---|---|
| Base de datos, primera llamada (en frío) | 1 119 ms | 415 ms |
| Base de datos, llamadas siguientes | 430 y 423 ms | 45, 140, 116, 72, 56 y 61 ms (**mediana ≈ 66 ms**) |
| Login (Supabase Auth), primera llamada | 911 ms | 228 ms |
| Login, llamadas siguientes | 449 y 417 ms | 42, 77, 67, 54, 29 y 53 ms (**mediana ≈ 53 ms**) |

**Resultado en el servidor:** cada consulta del servidor a la base tarda unas **6 veces menos**.

**Resultado para el usuario (k6, perfil `sin-cdn`, 100 usuarios, 4 min, desde Ayacucho).** Se repitió la prueba del Sprint 2 con las funciones en `iad1` (`pruebas-carga/resultados/eq01-sin-cdn-iad1.json`). Cada pedido salta la CDN y llega a la función:

| Métrica | Catálogo, `gru1` (19/11) | Catálogo, `iad1` (09/12) | Grilla, `gru1` (19/11) | Grilla, `iad1` (09/12) |
|---|---|---|---|---|
| Mediana | 122 ms | 242 ms | 278 ms | 278 ms |
| p90 | 148 ms | 273 ms | 331 ms | 319 ms |
| p95 | **171 ms** | **300 ms** | **494 ms** | **343 ms** |
| Máximo (respuestas correctas) | — | — | 944 ms | 640 ms |
| Pedidos / errores | 2 161 / 1 | 2 089 / 2 | 2 161 / 0 | 2 089 / 0 |

Los 2 errores fueron cortes de la conexión de la casa que generaba la carga (`wsarecv` en `192.168.1.4`), igual que en el Sprint 2. **EQ-01 se sigue cumpliendo con amplio margen** (p95 ≤ 1,5 s y 0,04 % de errores).

**Lo que muestra la comparación** (es un intercambio, no una mejora en todo):

1. **El catálogo sin CDN empeoró ≈ 120 ms.** Sin CDN, el catálogo sale de la memoria del servidor (`CatalogoEnCache`) y casi nunca toca la base (sección 3.2): todo su tiempo es el viaje de ida y vuelta entre Ayacucho y la función, que ahora está en Washington en lugar de São Paulo.
2. **La grilla quedó igual en la mediana y mejoró en las colas** (p95 de 494 a 343 ms, máximo de 944 a 640 ms). Cada grilla hace una consulta a la base: lo que ahora tarda de más el viaje Ayacucho–Washington se compensa con lo que ya no tarda el viaje São Paulo–Virginia, y el enlace entre continentes, que era el que más variaba, ya no está en el camino.
3. **Lo que más gana son las operaciones con sesión**, que hacen varias llamadas a Supabase en un mismo pedido (revisar la sesión y después consultar o escribir): reservar, pagar, mis reservas, la agenda y los paneles. Cada llamada ahorra el viaje entre continentes (≈ 430 → ≈ 66 ms en `/api/salud`, que incluye abrir la conexión).
4. **En el uso normal el catálogo pasa por la CDN**, que responde desde el punto más cercano a Ayacucho sin llegar a la función. El aumento del punto 1 solo se nota cuando la CDN no tiene ninguna copia (`MISS`): cuando la renueva, cada minuto, sigue entregando la copia anterior mientras tanto (`stale-while-revalidate`).

Por eso se mantiene `iad1` (ADR-019): favorece lo que no se puede guardar en caché (lo que depende de cada persona) y deja lo público a cargo de la CDN.

---

## 8. Las capas de caché hoy

La tabla completa está en `docs/05-implementacion/02-api-rest.md`, sección 5. Lo que cambió desde las mediciones del Sprint 2:

| Cambio | Por qué |
|---|---|
| La ficha pública del local se guarda 1 min en la caché de Next.js (`"use cache"`) | Es la página que más se abre después del mapa y cambia poco |
| Al cambiar precios, horario, servicios, el estado del local o si recibe reservas, se renuevan al instante la ficha y la memoria del catálogo (`refrescarVistasPublicas`: `revalidateTag` + `CatalogoEnCache.invalidar`) | El dueño ve su cambio publicado enseguida y el mapa muestra si un local recibe reservas |
| El WhatsApp de ayuda se guarda por horas y se renueva al guardarlo en `/admin` | Aparece en todas las páginas |
| Las respuestas con datos de una persona (reservas, pagos, cuenta, asistente) llevan `private, no-store` | Ninguna caché compartida puede guardarlas |

La colección de Postman (`postman/`, sección 10) comprueba estas cabeceras en cada ejecución: catálogo y grilla se pueden guardar en la CDN; «mis reservas», el asistente y el estado del sistema, no.

---

## 9. Decisión: Redis queda pospuesto (ADR-013)

El plan incluía Redis (Upstash) en el Sprint 2 para compartir la caché entre instancias de Vercel. Las mediciones muestran que hoy no aporta:

- El CDN de Vercel ya es una caché compartida entre todas las instancias: absorbió el 99,96 % del catálogo y el 89,7 % de la grilla.
- Las consultas que llegan a la base tardan 2–3 ms; un viaje a Redis (otro servicio en otra región) tardaría lo mismo o más.
- Con un año de datos ninguna pantalla pasa de 8 ms en la base (sección 6.2): el problema que encontró la medición se resolvió con un índice, no con más caché.
- Agregarlo sumaría otro servicio que mantener, con su propio límite gratuito, sin una mejora medible.

Se volverá a evaluar si la base supera ~50 ms por consulta o si las consultas por segundo se acercan al límite del plan gratuito de Supabase. Como la caché está detrás del puerto del repositorio, agregar Redis sería crear otro decorador, sin tocar los casos de uso.

---

## 10. Pruebas de la API con Postman

`postman/ReservaYa-Ayacucho.postman_collection.json` tiene 33 pedidos con 110 comprobaciones (111 contra producción, donde además revisa que las funciones corran en `iad1`) y no necesita contraseñas ni claves:

| Grupo | Qué comprueba |
|---|---|
| Salud y documentación | `/api/salud` (web, base y login funcionan; en producción la región es `iad1`), `/openapi.yaml` y `/api-docs` |
| Consultas públicas | Catálogo (sin números de Yape, Plin ni titular; los locales del directorio sin teléfono), grilla de mañana del primer local con reservas, grilla sin datos → `400`, asistente sin sesión (responde con reglas, sin gastar la IA) |
| Sin sesión: listas vacías | «Mis reservas» y «mis locales» devuelven listas vacías y son privadas |
| Sin sesión: rutas privadas | 24 rutas de jugador, dueño y administrador responden `401 SIN_SESION` sin ningún dato. Usan un id que no existe: no cambian nada aunque se ejecuten contra producción |

**Resultados del 09/12/2026:**

| Dónde | Comprobaciones | Duración total | Promedio por pedido |
|---|---|---|---|
| App local (compilada, con la base de pruebas; newman) | **110 de 110** | 0,8 s | 7 ms |
| Producción, primera corrida (21:55, Postman desde Ayacucho) | **110 de 111**: falló solo «Responde en menos de 5 s» de `/api/salud`, que tardó 5 173 ms | 23,6 s | — |
| Producción, segunda corrida (21:58, *Run Again*) | **111 de 111**, 0 errores | 17,0 s | 398 ms |

![Postman contra producción: 111 de 111](../../img/evidencias/postman-produccion.png)

**Hallazgo: arranque en frío.** En la primera corrida, el primer pedido (`/api/salud`) tardó 5,2 s; los demás respondieron normal. Cuando nadie usa la web por un rato, Vercel apaga la función del servidor, y la primera visita espera a que vuelva a arrancar. Tres minutos después, con la función ya encendida, la misma comprobación pasó. Solo le pasa a la primera persona después de un rato sin uso: lo que sale de la CDN (mapa, grilla, ficha) no se ve afectado.

![Primera corrida: el arranque en frío de /api/salud](../../img/evidencias/postman-arranque-en-frio.png)

Para ejecutarla: en Postman, *Import* → el archivo `.json` → *Run collection*; o en la terminal, `npx newman run postman/ReservaYa-Ayacucho.postman_collection.json`.

---

## 11. Resumen

| Escenario | Medida | Resultado |
|---|---|---|
| EQ-01 Rendimiento | p95 ≤ 1,5 s y < 1 % de errores con 100 usuarios | ✔ Cumple, incluso sin CDN: p95 171 ms / 494 ms y 0,02 % de errores con las funciones en `gru1`; 300 ms / 343 ms y 0,04 % con `iad1` |
| EQ-01 (carga progresiva) | Hasta 2 000 usuarios | La protección anti-DDoS de Vercel frena la carga desde una sola IP; las respuestas que llegan siguen dentro de la medida |
| EQ-01 (crecimiento) | Un año de datos (≈ 500 mil reservas) | ✔ Todas las pantallas ≤ 8 ms en la base después de la migración 015 (el panel del administrador bajó de 203 a 7,7 ms) |
| EQ-02 Consistencia | 1 reserva y 49 × `409` | ✔ Cumple |
| EQ-04 Seguridad | 100 % de rechazos, sin datos expuestos | ✔ Cumple (16 de 16 con k6; 24 de 24 rutas privadas con Postman, en local y en producción) |
| API (Postman) | La API publicada cumple su contrato | ✔ 111 de 111 en producción; la primera llamada después de un rato sin uso tarda ≈ 5 s (arranque en frío) |
| Caché (ADR-004) | Reducir las consultas a la base | ✔ 99,96 % (catálogo) y 89,7 % (grilla) con 2 000 usuarios |
| Región (ADR-019) | Funciones junto a la base | ✔ Consulta a la base de ≈ 430 ms a ≈ 66 ms; grilla sin CDN p95 494 → 343 ms; catálogo sin CDN 171 → 300 ms (sale de memoria y la función quedó más lejos del usuario) |
| Espacio | Plan gratuito de 500 MB | Alcanza para ≈ 1 año con 60 locales; plan de archivo definido |

## 12. Evidencias

| Archivo | Contenido |
|---|---|
| `pruebas-carga/resultados/eq01-base.html` | Reporte con gráficos de la prueba de 100 usuarios |
| `pruebas-carga/resultados/eq01-sin-cdn.json`, `eq01-progresivo.json` | Resúmenes de k6 |
| `pruebas-carga/resultados/eq01-sin-cdn-iad1.json` | Resumen de k6 sin CDN con las funciones en `iad1` (09/12/2026) |
| `pruebas-carga/resultados/eq02.json`, `eq04.json` | Resúmenes de concurrencia y seguridad |
| `img/evidencias/k6-bd-consultas-*.png` | Consultas que llegaron a PostgreSQL |
| `img/evidencias/vercel-firewall-ddos.png` | Firewall de Vercel durante la prueba de 2 000 usuarios |
| `database/analisis/resultados/1-pocos-datos.txt` a `3-volumen-con-015.txt` | Tiempo de cada pantalla con pocos datos y con un año de datos, antes y después de la migración 015 |
| `database/analisis/resultados/4-volumen-indices-y-espacio.txt` | Planes de ejecución, tamaño de tablas e índices y uso de cada índice con un año de datos |
| `postman/ReservaYa-Ayacucho.postman_collection.json` | Colección de pruebas de la API |
| `img/evidencias/postman-produccion.png`, `postman-arranque-en-frio.png` | Corridas de la colección contra producción (111 de 111, y la primera con el arranque en frío) |
