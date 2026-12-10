# Constitución del proyecto · ReservaYa Ayacucho

> **Versión:** 1.1 · **Fecha:** 07/12/2026 (1.0: 05/12/2026) · **Metodología:** Spec-Driven Development (SDD)

Estas son las reglas que **ninguna funcionalidad puede romper**. Cada spec de esta carpeta (003 a 020) se escribe respetándolas, y su plan técnico y sus criterios de aceptación tienen que cumplirlas. Si una funcionalidad nueva necesita cambiar una regla, primero se cambia esta constitución con un ADR que lo justifique. Después se escribe la spec y, al final, el código.

## Cómo se trabaja con las specs

1. **Spec:** qué se quiere y por qué: historias, requisitos y criterios de aceptación.
2. **Plan técnico:** qué archivos, tablas y rutas se tocan, revisado contra estas reglas.
3. **Tareas:** la lista que se marca `[x]` al terminar cada paso. Lo que no entra queda en **«Mejoras futuras»**.
4. **Código y pruebas:** cada criterio de aceptación termina en una prueba de Jest, E2E o k6, o en una comprobación manual anotada en la spec.
5. **Commit de la spec antes que el código** (`docs:` y después `feat:`/`test:`).

## Las reglas

### 1. Nunca dos reservas para la misma cancha y hora

| | |
|---|---|
| **Por qué** | Es el problema que resuelve el sistema: hoy los locales reciben las reservas por WhatsApp y llamadas, y a veces dos equipos llegan a la misma hora. |
| **Cómo se cumple** | La garantía está en la base de datos, no en la pantalla: restricción `EXCLUDE USING gist` en `bookings`, apartado de 15 minutos, clave de idempotencia y bloqueo por usuario en `fn_reservar` (ADR-011, DA01, spec 005). |
| **Cómo se comprueba** | k6: 50 pedidos simultáneos dan 1 reserva y 49 rechazos (EQ-02, spec 008). E2E: `doble-reserva.spec.ts` (spec 011). |

### 2. Solo la provincia de Huamanga

| | |
|---|---|
| **Por qué** | El alcance es Huamanga (Ayacucho). Arranca con 5 distritos urbanos y los 11 rurales quedan cargados pero inactivos. |
| **Cómo se cumple** | Tabla `districts` con distritos activos, coordenadas limitadas a Huamanga (`venues_lat_huamanga`, `venues_lng_huamanga`) y el disparador `fn_venue_district_active` que rechaza locales en distritos inactivos (`database/supabase_inicial.sql`, specs 003 y 004). |
| **Cómo se comprueba** | La base responde `DISTRICT_NOT_ACTIVE` al intentar registrar un local fuera de los distritos activos. |

### 3. Costo cero

| | |
|---|---|
| **Por qué** | El proyecto no tiene presupuesto (RC06, DA08). |
| **Cómo se cumple** | Planes gratis de Vercel y Supabase (ADR-009, ADR-010), mapa con OpenStreetMap (ADR-012, RC07), WhatsApp solo con enlaces `wa.me` (ADR-014, RC09), modelos gratis de OpenRouter con cupo diario (RC10), dominio del GitHub Student Pack (ADR-016) y Redis pospuesto mientras el CDN basta (ADR-013). |
| **Cómo se comprueba** | Antes de usar un servicio nuevo, la spec debe decir cuánto cuesta. Si cuesta, hace falta un ADR. |

### 4. La IA ayuda, decide una persona

| | |
|---|---|
| **Por qué** | La IA gratis se equivoca y puede no responder. Un pago o una reserva no pueden depender de ella. |
| **Cómo se cumple** | La IA lee el comprobante y recomienda, pero **confirma el dueño** (ADR-005, spec 006). El asistente usa reglas primero y la IA solo cuando hace falta; las canchas y las horas libres salen siempre de la base (ADR-015, spec 013). El modelo se cambia en `ai_model_configs`, sin tocar código (ADR-006, EQ-05). |
| **Cómo se comprueba** | Jest simula la IA caída, lenta, sin clave y sin cupo: el pago queda para revisión manual y el asistente responde con sus reglas (EQ-03). |

### 5. La seguridad vive en la base de datos

| | |
|---|---|
| **Por qué** | La pantalla se puede saltar. La base no. |
| **Cómo se cumple** | Las operaciones importantes pasan por funciones `SECURITY DEFINER` que revisan el rol con `auth.uid()`, y las tablas tienen RLS (ADR-010, DA03). Las claves secretas (`OPENROUTER_API_KEY`, la clave secreta de Supabase) solo viven en el servidor, nunca en variables `NEXT_PUBLIC_`. Las cuentas suspendidas se bloquean en la base (`fn_usuario_actual`, spec 012). |
| **Cómo se comprueba** | k6: 16 de 16 intentos sin permiso rechazados (EQ-04). E2E: un jugador no entra a los paneles del dueño ni del admin (la API responde `403`), un dueño no entra a `/admin/usuarios` y una cuenta suspendida recibe `401` al reservar. |

### 6. Arquitectura respetada: monolito modular con Clean Architecture

| | |
|---|---|
| **Por qué** | Es la arquitectura documentada en el Sprint 1. El curso evalúa que el código la respete. |
| **Cómo se cumple** | Una sola aplicación Next.js con 10 módulos en `apps/web/src/modules` (ADR-001, ADR-009). Cada módulo separa `dominio`, `aplicacion` e `infraestructura` (ADR-002); `cuentas` y `compartido` no tienen casos de uso propios porque la cuenta la maneja Supabase Auth. El dominio no importa `next`, `@supabase` ni nada de infraestructura. Todo cambio de arquitectura se registra en un ADR. |
| **Cómo se comprueba** | `docs/03-diseño-de-software/diseño-interno/diseño-interno-de-modulos.md` y las pruebas de dominio, que corren sin red ni base de datos. |

### 7. Todo cambio pasa por las pruebas

| | |
|---|---|
| **Por qué** | Cada push despliega solo a producción. |
| **Cómo se cumple** | En cada push, GitHub Actions corre lint, tipos, Jest con cobertura mínima (80 % de líneas), la compilación y las pruebas E2E (`.github/workflows/ci.yml`, specs 007 y 011). Si algo falla, el commit queda con una X roja y se corrige antes de seguir. Vercel compila por su cuenta y no publica si la compilación falla. Toda ruta nueva entra en `public/openapi.yaml` (RC03). |
| **Cómo se comprueba** | La pestaña **Actions** del repositorio, el resumen de cobertura y la prueba que cuenta las operaciones de OpenAPI. |

### 8. Hecho para el jugador de Huamanga

| | |
|---|---|
| **Por qué** | Los usuarios entran sobre todo desde el celular y hablan español. |
| **Cómo se cumple** | Fechas y horas en hora de Ayacucho (`America/Lima`, `reservas/dominio/tiempo.ts`), textos en español sencillo, contraste AA, botones de 44 px en pantallas táctiles y web adaptable a celular y computadora (RC01, spec 016, guía de estilo). Los avisos al jugador van por WhatsApp (RF10, spec 017). |
| **Cómo se comprueba** | E2E en escritorio y celular (`celular.spec.ts`) y la tabla de contraste de la guía de estilo. |

### 9. Solo datos propios, y solo se reserva donde el dueño aceptó

| | |
|---|---|
| **Por qué** | El directorio publica canchas cuyo dueño todavía no usa ReservaYa. Copiar sus datos de otro mapa rompe los términos de ese servicio, y dejar que se reserven haría pagar a un jugador un adelanto que nadie atiende. |
| **Cómo se cumple** | Los datos del directorio los toma el equipo en la cancha o salen de OpenStreetMap o de la página pública del local, nunca de Google Maps ni de Waze (RC11). No se publica el celular de un dueño sin su permiso. Un local del directorio no recibe reservas: lo impide el disparador `trg_bookings_local_con_reservas` en la base, y sus reservas solo las activa el administrador cuando el local tiene precio y Yape o Plin (ADR-018, spec 019). |
| **Cómo se comprueba** | Pruebas de PostgreSQL de la migración 014 (`database/pruebas/014_directorio.sql`), Jest (`directorio.test.ts`) y E2E (`directorio.spec.ts`): reservar en el directorio responde `409 LOCAL_SIN_RESERVAS`. |

> **Cambio de la versión 1.1 (07/12/2026):** se agregó la regla 9 con el ADR-018, antes de escribir la spec 019 y su código.

## Specs que siguen esta constitución

| Spec | Funcionalidad | Reglas que más toca |
|---|---|---|
| 003 | Conexión con Supabase | 2, 5 |
| 004 | Cuentas y roles | 5 |
| 005 | Reservas | 1, 8 |
| 006 | Pagos | 4, 5 |
| 007 | API documentada y pruebas | 6, 7 |
| 008 | Pruebas de calidad (k6) | 1, 5, 7 |
| 009 | Agenda del dueño | 1, 5 |
| 010 | Configuración del local | 5, 6 |
| 011 | Pruebas E2E | 7 |
| 012 | Servicios, usuarios y WhatsApp | 3, 5 |
| 013 | Asistente con IA | 3, 4 |
| 014 | Dominio, DNS y CDN | 3 |
| 015 | Respaldo de la base | 3, 5 |
| 016 | Interfaz «Deportivo y vivo» | 8 |
| 017 | Avisos por WhatsApp | 3, 8 |
| 018 | Integración y despliegue | 6, 7 |
| 019 | Directorio de canchas | 1, 3, 5, 9 |
| 020 | Rendimiento y evidencias técnicas | 3, 5, 7 |
