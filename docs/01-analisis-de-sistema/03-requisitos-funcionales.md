# Requisitos funcionales

## Requisitos funcionales

| ID | Requisito funcional |
|---|---|
| RF01 | El sistema debe permitir buscar canchas por distrito, nombre y servicios. |
| RF02 | El sistema debe mostrar la disponibilidad de horarios de cada cancha en tiempo real. |
| RF03 | El sistema debe permitir registrar y actualizar locales, canchas, horarios, tarifas y servicios. |
| RF04 | El sistema debe permitir reservar un horario disponible e impedir que dos jugadores reserven el mismo horario. |
| RF05 | El sistema debe permitir subir la imagen del comprobante de pago de una reserva. |
| RF06 | El sistema debe leer el comprobante con IA y permitir que el dueño confirme o rechace el pago. |
| RF07 | El sistema debe permitir consultar y cancelar las reservas realizadas y ver su estado. |
| RF08 | El sistema debe permitir al administrador aprobar o rechazar canchas y gestionar usuarios. |
| RF09 | El sistema debe ofrecer un asistente con IA para recomendaciones y soporte: entiende lo que escribe el jugador (deporte, distrito, local, día, hora, servicios, precio), le muestra locales con horas libres reales y un enlace para reservarlas, y responde dudas sobre reservas y pagos. La IA (OpenRouter) solo interpreta el mensaje cuando las reglas no bastan, con un cupo diario; los locales y horarios salen siempre de la base (ADR-015). |
| RF10 | El sistema debe avisar al jugador la confirmación, el rechazo o la cancelación de su reserva y recordarle el partido: el cambio se ve en «Mi cuenta» y en su reserva, y el dueño le envía el aviso por WhatsApp con un toque y el mensaje ya escrito (fecha, hora, código, motivo y saldo). Se usan enlaces `wa.me`, sin correo ni la API de pago de WhatsApp (ADR-014). |
| RF11 | El sistema debe mostrar los locales en un mapa y permitir buscar las canchas más cercanas a la ubicación del jugador. |
| RF12 | El sistema debe permitir abrir la ruta hasta el local en Google Maps o Waze. |
| RF13 | El sistema debe guardar las coordenadas del local a partir del punto que el dueño marca en el mapa. |
| RF14 | El sistema debe liberar automáticamente el horario de las reservas sin comprobante cuando vence el apartado (15 minutos por defecto, configurable por local). |
| RF15 | El sistema debe permitir escribir por WhatsApp con el mensaje ya escrito: el jugador al local (desde la ficha y desde su reserva, con el código), cualquier persona a la ayuda de la plataforma (botón «Ayuda», número que configura el administrador), el dueño al jugador y el administrador al dueño o a cualquier cuenta. Se usan enlaces `wa.me`, sin la API de pago de WhatsApp (ADR-014). |
| RF16 | El sistema debe permitir al administrador publicar locales en un **directorio**: aparecen en el mapa (pin gris y etiqueta «Directorio · aún sin reservas») con su ubicación y «Cómo llegar», pero **no reciben reservas**, y la base lo impide. El administrador activa sus reservas cuando el dueño acepta y el local tiene una cancha con precio y su Yape o Plin (spec 019, ADR-018). |

---

## Relación entre historias de usuario y requisitos funcionales

| Historia de usuario | Requisitos funcionales relacionados |
|---|---|
| HU01 Buscar canchas | RF01, RF02, RF11 |
| HU02 Gestionar canchas | RF03, RF13 |
| HU03 Reservar horario | RF02, RF04, RF14 |
| HU04 Subir comprobante | RF05, RF06 |
| HU05 Validar pagos | RF06, RF10, RF15 |
| HU06 Consultar y cancelar reservas | RF07, RF10, RF15 |
| HU07 Aprobar canchas | RF08 |
| HU08 Asistente inteligente | RF09, RF01, RF02 |
| HU09 Ver mapa y ruta | RF11, RF12 |
| HU10 Confirmación y recordatorio | RF10 |
| HU11 Escribir por WhatsApp | RF15 |
| HU12 Gestionar cuentas y ayuda | RF08, RF15 |
| HU13 Directorio de canchas | RF16, RF11, RF12, RF15 |
