# Plan de trabajo

> **Proyecto:** ReservaYa Ayacucho · **Metodología:** iteraciones cortas con Spec-Driven Development · **Versión:** 2.5 (07/12/2026)

---

## 1. Fases

| Fase | Herramienta | Entregable | Estado |
|---|---|---|---|
| 1. Requerimientos | Markdown | Actores, historias, requisitos y atributos de calidad (`docs/01`) | Hecho (Sprint 1) |
| 2. Arquitectura y diseño | Markdown + Mermaid | Arquitectura, patrones, SOLID y modelo C4 (`docs/02` a `docs/04`) | Hecho; actualizado en el Sprint 2 para reflejar el código |
| 3. Modelo de datos | SQL en Supabase | Esquema inicial y migraciones (`database/`) | Hecho |
| 4. Desarrollo | VS Code + GitHub, Spec-Driven Development (`specs/`) | Código en `apps/web` organizado por módulos y capas | Primera versión funcional publicada (Sprint 2) |
| 5. Pruebas | Jest, Playwright, GitHub Actions, k6 | Pruebas unitarias, de integración y E2E con cobertura y CI (`docs/06`); pruebas de carga | Hecho: 420 pruebas de Jest, 28 E2E, 46 comprobaciones de PostgreSQL y k6 |
| 6. Despliegue | Vercel, Supabase, Upstash, Cloudflare | Sistema publicado (`docs/05/03`) | Publicado en Vercel con dominio propio `www.reservaya-ayacucho.app` (ADR-016); Redis pospuesto (ADR-013); integración verificada con `/api/salud` y E2E (Sprint 3, `docs/05/05`) |

---

## 2. Iteraciones de desarrollo

| Iteración | Objetivo | Historias | Resultado | Estado |
|---|---|---|---|---|
| 1 | Base del proyecto | — | Next.js 16 + Supabase; despliegue automático en Vercel | Hecho |
| 2 | Locales y mapa | HU02, HU07, HU09 | Mapa con OpenStreetMap, registro de canchas marcando el punto, aprobación del admin, «Cómo llegar» con Google Maps y Waze (spec 003) | Hecho |
| 3 | Cuentas y roles | — | Login con Supabase Auth, roles jugador, dueño y admin, paneles (spec 004) | Hecho |
| 4 | Reservas sin cruces | HU01, HU03, HU06 | Grilla de 14 días, apartado de 15 min, `EXCLUDE`, idempotencia, cancelación (spec 005) | Hecho |
| 5 | Pagos con IA | HU04, HU05 | Captura en Storage privado, lectura con OpenRouter, revisión del dueño (spec 006) | Hecho |
| 6 | Arquitectura en el código | — | Módulos con Clean Architecture, puertos y adaptadores, documentos alineados | Hecho (Sprint 2) |
| 7 | Calidad | — | Swagger, Jest + cobertura + GitHub Actions (spec 007); k6 hasta 2 000 usuarios y análisis de BD y caché (spec 008) | Hecho (Sprint 2) |
| 8 | Paneles del dueño y del admin | HU02, HU06, HU07 | Agenda del dueño (spec 009), precios, horarios y reglas desde la web, locales del admin (spec 010), pruebas E2E en el CI (spec 011) | Hecho (Sprint 2) |
| 9 | Servicios, usuarios y WhatsApp | HU01, HU02, HU11, HU12 | Servicios del local y filtro del mapa (RF01, RF03), gestión de usuarios (RF08), contacto y ayuda por WhatsApp con enlaces `wa.me` (RF15, ADR-014) (spec 012) | Hecho (Sprint 2) |
| 10 | Asistente con IA | HU08 | Chat que entiende lo que pide el jugador, muestra locales con horas libres reales y un enlace para reservarlas, y responde dudas; reglas primero e IA de OpenRouter solo cuando hace falta, con cupo diario (RF09, ADR-015) (spec 013) | Hecho (Sprint 2) |
| 11 | Dominio y CDN | — | Dominio propio `reservaya-ayacucho.app` (Name.com, GitHub Student Pack) con DNS directo a la CDN de Vercel (ADR-016). Los avisos de RF10, que estaban aquí por correo, pasaron a la iteración 14 por WhatsApp | Hecho (26/11/2026) |
| 12 | Preparar la prueba piloto | — | Copia de seguridad semanal, comprobada y cifrada, con GitHub Actions (ADR-017, spec 015, EQ-06) · política de privacidad y términos | Respaldo listo (26/11/2026), pausado hasta la prueba piloto: falta corregir la contraseña de la base en el secreto de GitHub; privacidad siguiente |
| 13 | Interfaz «Deportivo y vivo» | Todas | Rediseño de las 13 pantallas con colores y formas de cancha: tableros de título, acción principal en lima, grilla y barra de reserva tipo marcador, login 3D en verde, contraste AA y toques de 44 px (AC06, spec 016, `docs/03-diseño-de-software/guia-de-estilo-ui.md`) | Hecho (01/12/2026) |
| 14 | Avisos por WhatsApp | HU05, HU06, HU10 | Al confirmar o rechazar un pago y al cancelar desde la agenda, botón «Avisar al jugador por WhatsApp» con el mensaje ya escrito; «Recordar por WhatsApp» en las reservas confirmadas que aún no empiezan (RF10, ADR-014, spec 017) | Hecho (01/12/2026) |
| 15 | Integración y despliegue | — | README con instrucciones para reproducir (con Supabase propio o todo en local), `GET /api/salud` que comprueba la comunicación con la base y Auth, prueba E2E de integración, corrección del mapa al volver atrás (encontrada en el ensayo), documento de integración con diagramas de despliegue, secuencia y CI/CD (spec 018, `docs/05-implementacion/05-integracion.md`) | Hecho (03/12/2026, Sprint 3) |
| 16 | Directorio de canchas de Huamanga | HU13 | El admin publica en el directorio las canchas que todavía no usan ReservaYa, con datos propios (RC11): pin gris, ficha con «Cómo llegar» y botones para que el dueño pida activar sus reservas o que lo quiten. La base impide reservar en ellas; el admin activa las reservas cuando el local tiene precio y Yape o Plin (RF16, ADR-018, regla 9 de la constitución, spec 019) | Hecho (07/12/2026); falta cargar las canchas reales |
| 17 | Rendimiento y evidencias técnicas | — | Funciones de Vercel junto a la base (`iad1`, ADR-019): consulta a la base de ≈ 430 a ≈ 66 ms; con k6 sin CDN, grilla p95 de 494 a 343 ms y catálogo de 171 a 300 ms (intercambio medido). Base local con un año de datos (≈ 500 mil reservas): la medición encontró el panel del admin en 203 ms y la migración 015 lo dejó en 7,7 ms (ADR-020). Espacio frente a los 500 MB gratuitos, colección de Postman (33 pedidos; 111 de 111 contra producción) e imagen de la cobertura (spec 020, `docs/06-pruebas-y-calidad/02-pruebas-de-carga-y-analisis-bd.md`) | Hecho (09/12/2026) |

---

## 3. Pantallas del frontend

| Pantalla | Usuario | Contenido |
|---|---|---|
| Inicio | Jugador | Buscador por distrito, botón «Cerca de mí» y mapa con los locales (los del directorio con pin gris y «Ver ficha») |
| Detalle del local | Jugador | Canchas, servicios, botones «Google Maps», «Waze» y «Escribir por WhatsApp», calendario de horas libres. Si el local está en el directorio: aviso, «Cómo llegar» y botones para su dueño, sin calendario |
| Confirmar reserva | Jugador | Resumen, total, cuenta regresiva de 15 minutos, número Yape/Plin y subida del comprobante |
| Mis reservas | Jugador | Estado de cada reserva, cancelar, cómo llegar |
| Asistente | Jugador | Chat (`/asistente`): pedir una cancha escribiendo («fútbol en Carmen Alto mañana a las 7»), locales con horas libres que abren la grilla con esa hora elegida, dudas frecuentes y sugerencias |
| Mis locales | Dueño | Registro con mapa para marcar la ubicación, canchas, horarios y tarifas |
| Agenda | Dueño | Reservas del día por cancha; «Recordar por WhatsApp» y aviso al jugador cuando el local cancela |
| Pagos por revisar | Dueño | Comprobante, lo que leyó la IA, botones Confirmar / Rechazar y «Avisar al jugador por WhatsApp» |
| Panel | Administrador | Locales por aprobar, locales publicados (con filtro del directorio, «Activar reservas» y «Pasar al directorio»), usuarios (`/admin/usuarios`), WhatsApp de ayuda, uso de la IA del día; estadísticas pendientes |

---

## 4. Definición de terminado

| # | Criterio |
|---|---|
| 1 | La funcionalidad cumple la historia de usuario y sus requisitos |
| 2 | Respeta la estructura de Clean Architecture y las reglas del monolito modular |
| 3 | Tiene pruebas unitarias del dominio y del caso de uso |
| 4 | Funciona en el celular (pantalla de 360 px) |
| 5 | Está desplegada en el entorno de producción |
