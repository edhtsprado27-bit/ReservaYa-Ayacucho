# Pruebas automatizadas

> **Proyecto:** ReservaYa Ayacucho · **Herramientas:** Jest 29 (con `next/jest`), Playwright, GitHub Actions · **Versión:** 1.5 (07/12/2026)  
> **Specs:** `specs/007-api-documentada-y-pruebas/spec.md`, `specs/011-pruebas-e2e/spec.md`, `specs/012-servicios-usuarios-whatsapp/spec.md`, `specs/013-asistente-ia/spec.md`, `specs/019-directorio-de-canchas/spec.md`

---

## 1. Objetivo

Comprobar automáticamente que las reglas de negocio y la API funcionan, cada vez que cambia el código, y medir qué parte del código está cubierta por las pruebas.

---

## 2. Cómo ejecutarlas

En la carpeta `apps/web`:

| Comando | Qué hace |
|---|---|
| `npm test` | Ejecuta todas las pruebas |
| `npm run test:cobertura` | Ejecuta las pruebas y genera el reporte de cobertura en `coverage/` (abrir `coverage/lcov-report/index.html`) |
| `npm run lint` | Revisa el estilo del código |
| `npm run typecheck` | Revisa los tipos de TypeScript |
| `npm run e2e` | Pruebas E2E con un navegador real (ver [`03-pruebas-e2e.md`](03-pruebas-e2e.md)) |

---

## 3. Qué se prueba

Las pruebas siguen las capas de Clean Architecture. Como los casos de uso reciben sus puertos por parámetro, se prueban con **implementaciones falsas** en memoria: no usan la base real, Storage ni OpenRouter.

| Tipo | Archivo | Qué comprueba | Pruebas |
|---|---|---|---|
| Unitaria · dominio | `unitarias/pagos/verificar.test.ts` | Revisión de lo que lee la IA: nombres abreviados, fechas en hora de Perú, montos, n.º de operación, JSON de la IA | 19 |
| Unitaria · dominio | `unitarias/pagos/imagen-y-textos.test.ts` | Tipo real de la imagen (JPG, PNG, WEBP) y textos para el jugador | 5 |
| Unitaria · dominio + aplicación | `unitarias/reservas/reservas.test.ts` | `validarPedido`, estados, fechas en hora de Ayacucho (también para los mensajes de WhatsApp) y casos de uso de reservas | 20 |
| Unitaria · dominio + aplicación | `unitarias/catalogo/catalogo.test.ts` | Reglas de la cancha, distancias, validación, caché del catálogo (Decorator) y casos de uso | 17 |
| Unitaria · todas las capas | `unitarias/catalogo/directorio.test.ts` | Directorio de canchas (RF16, spec 019): registro sin teléfono ni precio (`fn_registrar_directorio`), caché que se renueva al publicar, `reservas` en el mapa y la ficha, error `LOCAL_SIN_RESERVAS`, activar reservas o volver al directorio (`fn_reservas_local`) con sus errores, agenda y asistente sin locales del directorio, mensajes de WhatsApp del dueño | 21 |
| Unitaria · dominio | `unitarias/catalogo/servicios.test.ts` | Servicios del local: lista igual a la tabla `amenities`, orden y filtro del mapa | 4 |
| Unitaria · dominio + aplicación | `unitarias/agenda/agenda.test.ts` | Agenda del dueño: saldo, acciones posibles, filas por cancha, turnos libres, resumen del día, WhatsApp, validaciones y casos de uso | 30 |
| Unitaria · dominio + aplicación | `unitarias/locales/locales.test.ts` | Configuración del local: horas de 30 min, día válido, resumen del horario, servicios, validaciones y casos de uso del dueño y del admin | 24 |
| Unitaria · dominio + aplicación + infraestructura | `unitarias/usuarios/usuarios.test.ts` | Gestión de usuarios (RF08): búsqueda, validación de pedidos, fechas, casos de uso, repositorio y traducción de errores | 18 |
| Unitaria · dominio + aplicación + infraestructura | `unitarias/soporte/soporte.test.ts` | WhatsApp de ayuda (RF15): validación del celular, guardado con renovación de caché y lectura `"use cache"` | 6 |
| Unitaria · dominio | `unitarias/asistente/reglas.test.ts` | Intérprete por reglas del asistente (RF09): distritos y apodos, deportes, servicios, días, horas («a las 7» = 19:00), franjas, fechas fuera de rango, seguimiento de la conversación, saludos y dudas | 21 |
| Unitaria · dominio | `unitarias/asistente/dominio.test.ts` | Validación del pedido y de la respuesta de la IA, textos, búsqueda en el catálogo, horas libres cercanas de la grilla con su enlace, preguntas frecuentes e instrucciones para la IA | 21 |
| Unitaria · aplicación | `unitarias/asistente/casos-de-uso.test.ts` | `consultarAsistente` con datos e IA falsos: reglas sin gastar IA, IA con registro, sin cupo (sin sesión, por cuenta, por día), IA caída o sin configuración, fallas de la base | 14 |
| Unitaria · aplicación | `unitarias/pagos/enviar-comprobante.test.ts` | Caso de uso principal de pagos con puertos falsos: cada error y el camino feliz | 7 |
| Unitaria · aplicación | `unitarias/pagos/pagos-casos-de-uso.test.ts` | Revisión del dueño, enlaces firmados, datos de Yape/Plin | 6 |
| Unitaria · compartido | `unitarias/compartido/errores.test.ts` | Códigos de error y traducción de errores de Supabase | 14 |
| Unitaria · compartido | `unitarias/compartido/salud.test.ts` | Estado del sistema (`/api/salud`): caso de uso con comprobaciones falsas (todo ok, base o Auth caídas, tiempo agotado, IA opcional), códigos seguros y adaptadores de Supabase | 13 |
| Unitaria · compartido | `unitarias/compartido/whatsapp.test.ts` | Enlaces `wa.me` con el mensaje ya escrito (RF15) y avisos de la reserva: confirmación, rechazo, cancelación y recordatorio (RF10) | 8 |
| Unitaria · infraestructura | `unitarias/infraestructura/repositorios.test.ts` | Qué función de PostgreSQL llama cada repositorio, con qué parámetros y cómo convierte filas y errores | 19 |
| Unitaria · infraestructura | `unitarias/infraestructura/openrouter-lector.test.ts` | Adaptador de IA: modelo de respaldo, demora, modelos gratis y de pago | 6 |
| Unitaria · infraestructura | `unitarias/infraestructura/asistente-infra.test.ts` | Intérprete de OpenRouter (instrucciones, historial, máximo 2 modelos, respaldo), cliente `pedirJSON`, cupo y registro en Supabase, uso del día y límite de mensajes por IP | 15 |
| Unitaria · infraestructura | `unitarias/infraestructura/local-publico.test.ts` | Ficha del local con la caché de Next.js | 2 |
| Unitaria · infraestructura | `unitarias/infraestructura/agenda-repositorio.test.ts` | Repositorio de la agenda, mapeo y errores; motivo de cancelación del local | 15 |
| Unitaria · infraestructura | `unitarias/infraestructura/locales-repositorio.test.ts` | Repositorio de locales (incluye servicios), renovación de cachés (Decorator) y llamadas a la API desde el navegador | 24 |
| Integración · API | `integracion/api.test.ts` | Las 24 rutas `/api` reales (presentación → caso de uso → repositorio) con Supabase falso: códigos HTTP, cabeceras de caché, errores; el asistente con y sin IA (fetch simulado) y el límite de 20 mensajes por minuto | 66 |
| Integración · API | `integracion/salud.test.ts` | `GET /api/salud`: `200` con versión, entorno y región de Vercel y sin caché; `503` si la base no responde | 2 |
| Integración · contrato | `integracion/openapi.test.ts` | `openapi.yaml` describe exactamente las 31 operaciones del código | 3 |
| **Total** | **27 archivos** | | **420** |

---

## 4. Resultados

Ejecución del 07/12/2026, con el directorio de canchas (spec 019): **420 de 420 pruebas pasan** en aproximadamente 4 segundos. (03/12/2026: 399 de 399.)

### Cobertura

| Métrica | % | Cubiertas |
|---|---|---|
| Líneas | **99,35 %** | 1862 / 1874 |
| Sentencias | 97,14 % | 2347 / 2416 |
| Funciones | 97,13 % | 543 / 559 |
| Ramas | 93,79 % | 1225 / 1306 |

Mínimo exigido en `jest.config.mjs`: 80 % de líneas, sentencias y funciones y 70 % de ramas. Si la cobertura baja de eso, la prueba falla.

![Reporte de cobertura de Jest (09/12/2026)](../../img/evidencias/cobertura-jest.png)

El reporte es el de `coverage/lcov-report/index.html` (comando `npm run test:cobertura`), el mismo que GitHub Actions guarda como artefacto `reporte-cobertura`. La ejecución del 09/12/2026, después de la spec 020, dio los mismos 420 de 420 y la misma cobertura: la spec 020 no cambió código de la aplicación.

**Qué se mide:** los módulos (`src/modules/**`) y las rutas de la API (`src/app/api/**/route.ts`). No se miden los componentes visuales de React ni los clientes de conexión de Supabase: esos los recorren las pruebas E2E ([`03-pruebas-e2e.md`](03-pruebas-e2e.md)).

---

### Pruebas de las reglas en la base (PostgreSQL)

Algunas reglas viven solo en la base de datos, porque ahí no se pueden saltar (regla 5 de la constitución). Las del directorio (spec 019) se prueban con `database/pruebas/014_directorio.sql`, sobre la misma base local de las E2E: simula la sesión de cada cuenta como lo hace Supabase y todo se deshace al final.

| Qué comprueba | Casos |
|---|---|
| Los locales de antes siguen con reservas; el catálogo, la ficha y la grilla dicen si un local es del directorio; en el directorio no se publica el celular | 8 |
| Reservar en el directorio (jugador, dueño asignado, `INSERT` directo) → `LOCAL_SIN_RESERVAS`, sin crear nada | 4 |
| Solo el admin registra en el directorio o activa reservas (`SOLO_ADMIN`); sin sesión no se pueden llamar | 8 |
| Registrar: publicado al instante, sin teléfono, de la plataforma, auditado; duplicados y fuera de Huamanga rechazados | 9 |
| Activar: `FALTAN_PRECIOS`, `FALTA_YAPE`, `LOCAL_SIN_CAMBIO`, `LOCAL_NO_ENCONTRADO`; con precio y Yape se activa, tiene turnos y se puede reservar | 9 |
| Volver al directorio: `TIENE_RESERVAS_FUTURAS`; sin reservas pendientes, sí (auditado); listas del admin y del dueño | 8 |
| **Total** | **46** |

Ejecución del 07/12/2026: **46 de 46** (`psql "$E2E_DATABASE_URL" -f ../../database/pruebas/014_directorio.sql`, después de `npm run e2e:base`). También corre en GitHub Actions, en el trabajo de las E2E.

La migración 015 (spec 020) cambió cómo se cuentan las reservas por atender de una cancha, para que siga rápido con un año de datos. `database/pruebas/015_rendimiento.sql` comprueba que el resultado es **exactamente el mismo** que con la versión anterior:

| Qué comprueba | Casos |
|---|---|
| 7 reservas en los bordes de la regla: confirmada que ya terminó, confirmada en juego (empezó hace 3 h), apartado vencido, apartado vigente, en revisión de pago, cancelada y completada. Cuentan 3 (en juego, apartado vigente y en revisión), igual que con la versión anterior | 2 |
| La función nueva y la anterior dan el mismo número en **todas** las canchas de la base | 1 |
| La función sigue cerrada a las cuentas (solo la usan otras funciones) | 1 |
| El índice parcial `ix_bookings_por_atender` existe con su condición | 1 |

Ejecución del 09/12/2026: pasa con los datos de las E2E y con la base de un año de datos (`database/analisis/datos-de-volumen.sql`, ≈ 500 mil reservas). También corre en GitHub Actions, después de la de 014.

---

## 5. Integración continua (GitHub Actions)

El archivo `.github/workflows/ci.yml` se ejecuta en cada push y pull request a `main`:

| Paso | Comando |
|---|---|
| 1. Instalar dependencias | `npm ci` |
| 2. Estilo | `npm run lint` |
| 3. Tipos | `npm run typecheck` |
| 4. Pruebas con cobertura | `npm run test:cobertura -- --ci` |
| 5. Resumen de cobertura | Tabla en la página de la ejecución |
| 6. Reporte de cobertura | Artefacto `reporte-cobertura` (30 días) |
| 7. Compilación | `npm run build` |
| 8. Pruebas E2E (trabajo aparte, si 1–7 pasan) | PostgreSQL 16 + `npm run e2e:base` + reglas de la base en SQL (`database/pruebas/014_directorio.sql` y `015_rendimiento.sql`) + `npm run build` + `npm run e2e`; informe, capturas y videos como artefactos `informe-e2e` y `evidencias-e2e` |

Para ver los resultados: GitHub → pestaña **Actions** → ejecución del commit. Si un paso falla, el commit aparece con una ✗ roja.

---

## 6. Documentación de la API

- Especificación: `apps/web/public/openapi.yaml` (OpenAPI 3.0.3, validada con Redocly CLI).
- Página interactiva: **`/api-docs`** (Swagger UI).
- Colección de Postman: `postman/ReservaYa-Ayacucho.postman_collection.json` (33 pedidos y 111 comprobaciones contra producción, sin contraseñas; 111 de 111 el 09/12/2026). Prueba la API publicada sin instalar el proyecto; detalle en [`02-pruebas-de-carga-y-analisis-bd.md`](02-pruebas-de-carga-y-analisis-bd.md), sección 10.

![Swagger UI de ReservaYa](../../img/evidencias/swagger-api-docs.png)

---

## 7. Pruebas de carga y de calidad

Las pruebas con k6 de los escenarios EQ-01, EQ-02 y EQ-04 y el análisis de la base de datos y la caché están en [`02-pruebas-de-carga-y-analisis-bd.md`](02-pruebas-de-carga-y-analisis-bd.md).
