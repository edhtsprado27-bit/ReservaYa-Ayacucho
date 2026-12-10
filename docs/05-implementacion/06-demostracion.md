# Demostración del Sprint 3 (5 minutos)

> **Proyecto:** ReservaYa Ayacucho · **Sprint:** 3 (integración y despliegue) · **Versión:** 1.0 (03/12/2026)

La demostración usa el sistema **desplegado en producción**, no capturas: https://www.reservaya-ayacucho.app

---

## 1. Antes de la clase (preparación)

| # | Qué preparar | Cómo |
|---|---|---|
| 1 | El sistema responde | Abrir https://www.reservaya-ayacucho.app/api/salud: debe decir `"estado": "ok"` |
| 2 | Cuenta de **administrador** (revisa pagos) | La cuenta admin del proyecto; en `/dueno` ve los pagos por revisar de todos los locales |
| 3 | Cuenta de **jugador** | Una cuenta de jugador registrada en la web (otro correo) |
| 4 | Local con Yape configurado | Como admin, en `/dueno` → «Tu Yape y Plin», cargar un número en el local que se va a usar |
| 5 | Captura de pago | Una imagen de un pago de Yape (puede ser de prueba) guardada en la computadora |
| 6 | Dos ventanas | Ventana normal con el admin; ventana de incógnito (Ctrl + Shift + N) con el jugador |
| 7 | Pestañas abiertas | Web, `/api/salud`, `/api-docs`, GitHub (repositorio, Actions y `docs/05-implementacion/05-integracion.md`) |
| 8 | Sin traducción | En Chrome: «No traducir nunca este sitio» para la web y para GitHub |

---

## 2. Guion

| Tiempo | Parte que pide el sprint | Qué se hace | Qué se dice |
|---|---|---|---|
| 0:00 – 0:45 | **Proyecto en funcionamiento** | Abrir la web, buscar «Carmen Alto» o mover el mapa, abrir una cancha y su grilla de horarios | «El sistema está publicado en un dominio propio y funciona desde cualquier computadora o celular.» |
| 0:45 – 1:30 | **Despliegue** | Abrir `/api/salud` y señalar `region: "iad1"`, `entorno: "production"`, `version` y los componentes en `ok` | «Está alojado en Vercel: la CDN nos atiende desde São Paulo y las funciones corren en Washington, junto a la base de datos, las cuentas y los archivos, que están en Supabase, en Virginia; la IA en OpenRouter; el dominio en Name.com. Esta ruta comprueba en vivo que la web llega a la base y a las cuentas.» |
| 1:30 – 3:45 | **Integración** (flujo funcional) | **Jugador** (incógnito): elegir una hora → Reservar → subir la captura de Yape → «Pago en revisión». **Admin** (ventana normal): `/dueno` → «Pagos por revisar» → ver la captura y lo que leyó la IA → Confirmar. **Jugador**: recargar → «Confirmada» | «En este flujo trabajan todos los componentes: la web en Vercel, PostgreSQL guarda la reserva y evita la doble reserva, Storage guarda la captura, OpenRouter la lee y Supabase Auth identifica a cada persona.» |
| 3:45 – 4:40 | **Evidencias** (repositorio Git) | GitHub: README (despliegue y cómo ejecutarlo) → `docs/05-implementacion/05-integracion.md` (diagramas) → pestaña **Actions** en verde | «El repositorio tiene el código, la documentación, la configuración y las instrucciones para reproducirlo. Cada push pasa 399 pruebas y 25 pruebas E2E antes de publicarse.» |
| 4:40 – 5:00 | Cierre | Volver a la web | «El sistema está integrado, desplegado y verificado con pruebas.» |

---

## 3. Si algo falla en vivo

| Problema | Qué hacer |
|---|---|
| La red del laboratorio bloquea la web | Compartir internet desde el celular a la computadora |
| La IA no lee la captura | Es el comportamiento previsto: el pago queda «en revisión» y el admin lo revisa igual (ADR-005) |
| No se puede mostrar el flujo completo | Mostrar la evidencia de la prueba E2E «Recorrido completo del jugador»: GitHub → Actions → última ejecución → Artifacts → `informe-e2e` (capturas y video) |
| `/api/salud` responde `503` | Leer el `detalle`: `BASE_NO_RESPONDE` o `TIEMPO_AGOTADO` indican que Supabase no responde; revisar el estado del proyecto en Supabase |

Después de la demostración, la reserva de prueba se puede cancelar desde «Mi cuenta» del jugador.
