# 016 · Interfaz «Deportivo y vivo»

> **Estado:** implementado (paso 13) · **Fecha:** 01/12/2026 · **Para:** la presentación final y la prueba piloto  
> **Atributo de calidad:** AC06 – Usabilidad · **Guía:** `docs/03-diseño-de-software/guia-de-estilo-ui.md`

## 1. Historias

- **Jugador:** quiero una web que se vea como una cancha y que me deje claro qué tocar para reservar, sobre todo desde el celular.
- **Dueño:** quiero ver mi agenda y mis pagos sin que nada se tape ni se desordene.
- **Equipo:** quiero que todas las pantallas sigan las mismas reglas de color, letra y botones.

## 2. Requisitos

| Código | Requisito |
|---|---|
| RF-1 | Las 13 pantallas (inicio, login y registro, ficha de la cancha, reserva y pago, mi cuenta, asistente, panel, agenda y configuración del dueño, panel y usuarios del admin, nueva contraseña, cuenta suspendida) usan la misma paleta y tipografía. |
| RF-2 | Cada pantalla empieza con un tablero de título con franjas y líneas de cancha. |
| RF-3 | La acción principal de cada pantalla va en lima; la hora elegida también, con un borde grueso. |
| RF-4 | Los avisos de la reserva (por ejemplo, «Alguien acaba de reservar ese horario») salen dentro de la barra «Reservar», donde la persona está mirando. |
| RNF-1 | **Accesibilidad:** contraste AA (4,5 o más) en todos los textos; nada se indica solo con color; foco visible; toques de 44 px en pantallas táctiles; se respeta `prefers-reduced-motion`. |
| RNF-2 | **Sin costo ni dependencias nuevas:** solo CSS y las mismas fuentes (`next/font`). |
| RNF-3 | **Sin cambios de lógica:** las 379 pruebas de Jest y las 23 E2E pasan sin tocarlas. |

## 3. Plan técnico

| Archivo | Cambio |
|---|---|
| `apps/web/src/app/globals.css` | Variables nuevas (`--noche`, `--cesped`, `--lima`, `--wsp`, `--ambar`, `--sombra`, `--radio`) y estilos de todos los componentes |
| `apps/web/src/app/layout.tsx` | Barlow Condensed también en cursiva; color del navegador en celular `#0b3a24` |
| `apps/web/src/app/page.tsx` | Tablero grande de portada con el botón «Pregúntale al asistente» |
| 13 componentes | `boton--naranja` pasa a llamarse `boton--acento` |
| `apps/web/src/components/reservas/ReservaCancha.tsx` | Los avisos pasan dentro de la barra «Reservar» |
| `apps/web/src/components/login/login.module.css`, `estadio3d.ts` | Estadio de noche verde, tarjeta lima y paneles LED en lima |

## 4. Criterios de aceptación

| # | Caso | Resultado esperado | Resultado |
|---|---|---|---|
| 1 | Revisar las 13 pantallas en computadora (1280 px) y celular (412 px) | Mismo estilo, sin textos cortados ni elementos encimados | ✔ (capturas) |
| 2 | Elegir una hora en la ficha de la cancha | Hora en lima con borde; barra oscura con fecha, total y «Reservar» | ✔ |
| 3 | Dos jugadores reservan la misma hora a la vez (E2E) | Quien pierde ve «Alguien acaba de reservar ese horario» dentro de la barra | ✔ |
| 4 | Agenda y configuración del dueño con dos locales | El selector «Local» tiene la altura de un campo normal | ✔ |
| 5 | Contraste de cada combinación de colores | 4,5 o más | ✔ (mínimo 5,02) |
| 6 | ESLint, TypeScript y Jest | Sin errores; 379 pruebas pasan | ✔ |
| 7 | Pruebas E2E en escritorio y celular | 23 pasan | ✔ |
| 8 | CI en GitHub después del push | Verde | ✔ |

## 5. Tareas

- [x] Paleta, tipografía y componentes en `globals.css`
- [x] Portada, login 3D y renombre de `boton--naranja`
- [x] Avisos dentro de la barra de reserva y corrección del selector de local
- [x] Guía de estilo, láminas de antes y después, plan de trabajo
- [x] Push (commits `71fe1d8` y `9279615`, 01/12) y CI verde
