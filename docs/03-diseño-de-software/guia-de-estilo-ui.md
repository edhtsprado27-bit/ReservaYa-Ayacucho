# Guía de estilo de la interfaz · «Deportivo y vivo»

> **Versión:** 1.0 (01/12/2026) · **Spec:** 016 · **Atributo de calidad:** AC06 – Usabilidad  
> **Archivos:** `apps/web/src/app/globals.css` (colores y componentes), `apps/web/src/app/layout.tsx` (fuentes), `apps/web/src/components/login/login.module.css` y `estadio3d.ts` (login 3D)

## 1. Por qué se cambió

La primera interfaz era gris con un naranja de acento. Funcionaba, pero se veía apagada: los títulos eran texto suelto sobre gris, la hora elegida y el botón «Reservar» no resaltaban lo suficiente y la pantalla no se parecía a lo que vende el sistema, que es una cancha.

La nueva interfaz toma sus formas de las canchas sintéticas de Huamanga:

| Idea de la cancha | Cómo aparece en la web |
|---|---|
| Franjas del césped cortado | Fondo de la página con franjas suaves; tableros con franjas verdes |
| Líneas de cal (círculo central, media cancha) | Dibujo de líneas blancas transparentes en cada tablero de título |
| Marcador del estadio | Títulos en letra condensada, cursiva y mayúsculas; barra oscura con la hora elegida y el total |
| Petos de entrenamiento verde lima | Color de la acción principal y de la hora elegida |

## 2. Colores

Todos están en `:root` de `globals.css`; los componentes usan las variables, no los códigos.

| Variable | Color | Uso |
|---|---|---|
| `--noche` | `#0b3a24` | Cabecera, tableros de título, botón normal, chips activos, barra de la reserva |
| `--noche-2` | `#0e4a2e` | Franjas claras de los tableros y hover de botones oscuros |
| `--cesped` | `#11803f` | «Reservar» en la lista, bordes de foco, horas libres al pasar el mouse |
| `--cesped-texto` | `#0e6b38` | Enlaces, precios y textos verdes sobre blanco |
| `--lima` | `#c8f031` | **Acción principal** de cada pantalla (Ingresar, Pregúntale al asistente, Reservar, Guardar) y la hora elegida |
| `--lima-suave` | `#f4fae4` | Fondo del panel de pago y de los formularios de la agenda |
| `--fondo` / `--franja` | `#f3f6f1` / `#eef3eb` | Franjas del fondo de la página |
| `--tinta` / `--tenue` | `#0f2219` / `#4b5d53` | Texto principal y secundario |
| `--ambar` | `#c98a00` | Reservas por pagar en la agenda |
| `--wsp` | `#08756a` | Botones de WhatsApp: verde azulado, para no confundirlos con «Reservar» |

### Contraste (WCAG 2.1 AA pide 4,5 para texto normal)

| Combinación | Contraste |
|---|---|
| Blanco sobre `--noche` | 12,77 |
| `--lima` sobre `--noche` y `--noche` sobre `--lima` | 9,71 |
| Texto claro `#c9dccf` sobre `--noche` | 8,89 |
| Blanco sobre `--cesped` | 5,02 |
| `--cesped-texto` sobre blanco | 6,61 |
| Precio `--cesped-texto` sobre su pastilla `#e5f3e9` | 5,77 |
| Blanco sobre `--wsp` | 5,58 |
| `--tenue` sobre blanco / sobre `--franja` | 7,02 / 6,24 |
| `--tinta` sobre `--fondo` | 15,25 |
| Etiqueta del directorio `#3f4a44` sobre `#e9ecea` | 7,76 |

## 3. Letras

| Uso | Fuente | Detalle |
|---|---|---|
| Texto, botones, formularios | Barlow 400–700 | Fácil de leer en celulares baratos |
| Títulos de página, marca, login | Barlow Condensed 800 cursiva, en mayúsculas | Como los marcadores y los números de las camisetas |
| Subtítulos de paneles, horas y montos | Barlow Condensed 700–800 | Números tabulares (`tabular-nums`): las horas y los montos quedan alineados |

Las dos se cargan con `next/font` (sin pedidos a Google desde el navegador del usuario).

## 4. Componentes

| Componente | Clase | Regla |
|---|---|---|
| Cabecera | `.cabecera` | Verde noche con una línea lima abajo; «Ingresar» y el avatar en lima |
| Tablero de título | `.titulo`, `.titulo--portada` | Cada pantalla empieza con su tablero; el de la portada es más grande y lleva el botón del asistente |
| Botón principal | `.boton--acento` | Lima con texto verde noche. **Uno por pantalla o por panel**: es lo que el usuario debe hacer |
| Botón normal | `.boton` | Verde noche con texto blanco |
| Botón secundario | `.boton--claro` | Blanco con borde; al pasar el mouse el borde se pone verde |
| WhatsApp | `.boton--wsp`, `.ayuda-wsp` | Verde azulado |
| Chips (distritos, servicios, canchas, días) | `.chip`, `.dia` | Elegido = relleno verde noche con texto blanco |
| Tarjetas y paneles | `.tarjeta`, `.panel`, `.reserva` | Blancas, esquinas de 16 px y sombra verdosa suave |
| Precio | `.precio` | Pastilla verde clara con texto verde |
| Horas de la grilla | `.turno` | Libre = blanca; **elegida = lima con borde verde noche de 2 px**; ocupada = rayada y con la palabra «Ocupada»; tuya = verde noche |
| Barra de la reserva | `.resumen-reserva` | Marcador oscuro que se queda abajo al bajar la página: fecha, hora, total, «Reservar» en lima y los avisos (por ejemplo, si otra persona tomó la hora) |
| Marcadores del mapa | `.ry-pin` | Verde noche con punto lima; el elegido se invierte (lima con punto verde noche). **Directorio** (`.ry-pin--directorio`): gris liso con punto blanco; en revisión: gris con borde punteado. El color nunca va solo: la tarjeta y la ventanita dicen «Directorio · aún sin reservas» |
| Etiquetas | `.etiqueta`, `.etiqueta--revision`, `.etiqueta--directorio` | Pastillas pequeñas: «Ejemplo», «En revisión» (ámbar) y «Directorio · aún sin reservas» (gris) |
| Ficha del directorio | `.directorio-panel`, `.directorio-dueno` | En vez de la grilla: aviso, «Cómo llegar» y un recuadro punteado para el dueño con sus dos botones de WhatsApp |
| Chat del asistente | `.chat-*` | Mensajes del jugador en verde noche; horas sugeridas como en la grilla, la pedida en lima |
| Login 3D | `login.module.css` | Estadio de noche, tarjeta lima y paneles LED con «RESERVAYA» en lima |

## 5. Reglas de usabilidad

1. **El lima marca la acción principal.** Si en una pantalla hay dos botones lima, uno sobra.
2. **Nada se indica solo con color.** La hora elegida tiene borde grueso, la ocupada dice «Ocupada», los estados de pago llevan texto («Por pagar», «Confirmada») y la grilla tiene leyenda.
3. **Toques de al menos 44 px** en botones, chips y horas, para usar con el pulgar.
4. **Foco visible** con teclado: contorno verde sobre fondo claro y lima sobre fondos oscuros.
5. **Movimiento reducido:** si el sistema del usuario lo pide (`prefers-reduced-motion`), se apagan las animaciones del login y del chat.
6. **Celular primero:** en pantallas de menos de 640 px el tablero de la portada se achica para que el buscador y el mapa aparezcan antes.

## 6. Problemas de uso corregidos con el rediseño

| Antes | Ahora |
|---|---|
| Si otra persona tomaba la hora al mismo tiempo, el aviso salía encima de la barra fija y podía quedar tapado por ella | El aviso sale dentro de la barra, justo donde la persona pulsó «Reservar» |
| El selector «Local» de la agenda y de la configuración medía 260 px de alto | Tiene la altura de los demás campos |
| La hora elegida era naranja como el resto de los acentos | Es lima con borde: se distingue de los precios y de los enlaces |
| Los botones de WhatsApp eran del mismo verde que los de reservar | Tienen su propio verde azulado |

## 7. Antes y después

![Antes y después en computadora: inicio, ficha de la cancha y agenda del dueño](../../img/evidencias/interfaz-antes-despues-pc.png)

![Antes y después en celular: inicio, ficha de la cancha y login](../../img/evidencias/interfaz-antes-despues-celular.png)
