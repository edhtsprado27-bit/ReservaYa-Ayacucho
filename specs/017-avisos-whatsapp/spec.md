# 017 · Avisos de la reserva por WhatsApp (RF10)

> **Estado:** implementado (paso 14) · **Fecha:** 01/12/2026 · **Historias:** HU05, HU06, HU10  
> **Decisión:** ADR-014 (enlaces `wa.me`, sin la API de pago de WhatsApp) · **Restricción:** RC09

## 1. Por qué por WhatsApp y no por correo

RF10 pedía avisos por correo. En Huamanga los jugadores y los locales se comunican por WhatsApp y casi no revisan el correo, así que el 01/12/2026 se decidió que los avisos vayan por WhatsApp. Se mantiene ADR-014: no se usa la API de pago de WhatsApp. El sistema arma el mensaje y el dueño lo envía con un toque desde su propio WhatsApp. Además, el jugador siempre ve el estado en «Mi cuenta» y en su reserva.

## 2. Historias

- **Jugador:** quiero enterarme por WhatsApp de que mi reserva quedó confirmada, de por qué rechazaron mi pago o cancelaron mi reserva, y que me recuerden el partido.
- **Dueño:** quiero avisar al jugador sin escribir todo a mano, justo después de confirmar, rechazar o cancelar.

## 3. Requisitos

| Código | Requisito |
|---|---|
| RF-1 | Al **confirmar** un pago, el aviso del panel trae «Avisar al jugador por WhatsApp»: código, local, día y hora, y el saldo que paga en el local. |
| RF-2 | Al **rechazar** un pago: el motivo y el enlace a su reserva para enviar otra captura mientras siga apartada. |
| RF-3 | Al **cancelar** desde la agenda: día y hora, el motivo y, si ya pagó, que se acuerde la devolución o se pase el partido a otra hora. |
| RF-4 | En la agenda, cada reserva **confirmada que aún no empieza** tiene «Recordar por WhatsApp» con «hoy» o «mañana», la hora, el código y el saldo. |
| RF-5 | Si el jugador no dejó un celular válido, el panel lo dice («verá el cambio en su reserva»). Si la reserva la anotó el dueño sin celular, no se muestra nada. |
| RNF-1 | **Costo cero:** enlaces `https://wa.me/51<celular>?text=…`; ni API, ni claves, ni servidor de correo. |
| RNF-2 | **Sin cambios en la base ni en la API:** los mensajes se arman en el dominio compartido (funciones puras, con pruebas). |

## 4. Plan técnico

| Archivo | Cambio |
|---|---|
| `apps/web/src/modules/compartido/dominio/whatsapp.ts` | `MENSAJES_WHATSAPP.reservaConfirmada`, `pagoRechazado`, `reservaCancelada` y `recordatorio` |
| `apps/web/src/modules/reservas/dominio/tiempo.ts` | `cuandoTexto()`: «hoy, de 19:00 a 20:00», «mañana, …» o «el jueves 20 de noviembre, …» |
| `apps/web/src/components/dueno/AvisoPanel.tsx` | Aviso del resultado con el botón «Avisar al jugador por WhatsApp» (pagos y agenda) |
| `apps/web/src/components/dueno/RevisionPagos.tsx` | Arma el aviso al confirmar o rechazar |
| `apps/web/src/components/dueno/AgendaDueno.tsx` | «Recordar por WhatsApp» y aviso al cancelar |

## 5. Criterios de aceptación

| # | Caso | Resultado esperado | Resultado |
|---|---|---|---|
| 1 | Mensajes con y sin nombre, saldo, enlace o pago previo (Jest) | El texto exacto de cada caso; el motivo sin punto doble | ✔ (4 pruebas) |
| 2 | «hoy», «mañana» y fecha completa (Jest) | `cuandoTexto` correcto en hora de Ayacucho | ✔ (1 prueba) |
| 3 | El dueño confirma el pago del recorrido del jugador (E2E) | Enlace `wa.me/51987111222` con «tu reserva … está confirmada» y «El resto (S/ 40) lo pagas en el local» | ✔ |
| 4 | Reserva anotada por teléfono para mañana (E2E) | «Recordar por WhatsApp» a `wa.me/51955444333` con «mañana, de 10:00 a 11:00» y «Falta pagar S/ 20» | ✔ |
| 5 | El dueño la cancela por lluvia después de cobrar (E2E) | «Motivo: Lluvia. Ya pagaste S/ 40: respóndenos para acordar la devolución» | ✔ |
| 6 | 384 pruebas de Jest y 23 E2E | Pasan | ✔ |
| 7 | CI en GitHub después del push | Verde | ✔ |

## 6. Lo que no hace

- No envía nada solo: si el dueño no pulsa el botón, el jugador se entera al abrir su reserva.
- No avisa al local cuando el jugador cancela: la hora vuelve a quedar libre en su agenda.

## 7. Tareas

- [x] Mensajes en `MENSAJES_WHATSAPP` y `cuandoTexto()`, con pruebas de Jest
- [x] `AvisoPanel` en pagos y agenda; «Recordar por WhatsApp» en la agenda
- [x] Comprobaciones de los enlaces en las E2E del jugador y del dueño
- [x] RF10, HU10, actores, RC09, ADR-014, C4 nivel 1, patrones y plan de trabajo
- [x] Push (commits `562b949`, `27c9012` y `4594acc`, 02/12) y CI verde

### Mejoras futuras

- «Agregar a mi calendario» en la reserva del jugador, para que su celular le recuerde el partido
