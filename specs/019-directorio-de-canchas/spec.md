# 019 · Directorio de canchas de Huamanga

> **Estado:** implementado (iteración 16) · **Fecha:** 07/12/2026 · **Historias:** HU13 · **Requisito:** RF16  
> **Decisión:** ADR-018 · **Restricción:** RC11 · **Constitución:** reglas 1, 3, 5 y 9

## 1. Por qué

Hoy el mapa solo muestra los locales que reciben reservas. Un jugador que abre ReservaYa ve pocas canchas y piensa que no sirve para su barrio. El directorio publica **todas las canchas de grass de Huamanga**, aunque su dueño todavía no use el sistema, con lo básico para encontrarlas. Además le da al dueño una forma simple de pedir que se activen sus reservas.

Hay dos condiciones que no se negocian:

1. **Datos propios.** Nombre, ubicación y dirección los toma el equipo en la cancha o salen de OpenStreetMap o de la página pública del propio local. **No se copian de Google Maps ni de Waze**: los términos de Google Maps prohíben copiar su contenido, descargarlo en masa y usarlo para crear otra base de datos de negocios (RC11, ADR-018).
2. **Un local del directorio no recibe reservas.** Si se pudiera reservar, un jugador pagaría el adelanto en un local cuyo dueño no sabe nada. La base de datos lo impide (regla 5 de la constitución). Tampoco se publica el celular de un dueño sin su permiso.

## 2. Historias

- **HU13 · Jugador:** quiero ver en el mapa todas las canchas de Huamanga, aunque todavía no reciban reservas, para saber dónde hay una y cómo llegar.
- **Administrador:** quiero registrar rápido las canchas que existen, sin pasar cada una por revisión, y activar sus reservas cuando el dueño acepte.
- **Dueño no afiliado:** quiero saber que mi local aparece y poder pedir, por WhatsApp, que activen mis reservas o que lo quiten.

## 3. Requisitos

| Código | Requisito |
|---|---|
| RF-1 | Un local publicado puede estar **«en el directorio»** (sin reservas) o **«con reservas»**. Los locales que ya existían siguen con reservas. |
| RF-2 | El admin registra un local en el directorio desde «+ Agregar cancha» con la casilla **«Solo directorio»** (marcada por defecto para el admin). Se publica al instante, sin pasar por revisión, y sin teléfono ni precio. |
| RF-3 | Mapa y lista: pin gris, etiqueta **«Directorio · aún sin reservas»** y botón **«Ver ficha»** en lugar de «Reservar». |
| RF-4 | Ficha del local: nombre, distrito, dirección, deportes, «Cómo llegar» y Waze. En vez de la grilla, el aviso **«Este local todavía no recibe reservas en ReservaYa»** y, en el recuadro «¿Eres el dueño de …?», dos botones al WhatsApp de ayuda con el mensaje ya escrito: **«Activa las reservas gratis»** y **«Pedir que lo quitemos»**. Sin número de ayuda configurado, se muestra el texto sin botones. **No se muestra el celular del local** (ni en la ficha, ni en el mapa, ni en la lista), aunque lo tuviera de antes. |
| RF-5 | **La base no deja reservar** en un local del directorio: ni el jugador (`fn_reservar`) ni la agenda del dueño (`fn_reserva_manual`). Su grilla sale vacía. |
| RF-6 | En «Locales publicados» del admin, cada local dice si está en el directorio y qué le falta para activarlo; hay filtros «Todos», «Con reservas» y «Directorio». **«Activar reservas»** exige al menos una cancha con precio y el Yape o Plin del local. **«Pasar al directorio»** no se permite si tiene reservas futuras. |
| RF-7 | El asistente no recomienda locales del directorio. Las listas de locales del admin en la agenda y en la configuración no se llenan con ellos (los abre desde «Locales publicados»). Si el admin asigna uno a un dueño, el dueño lo ve en su panel y en su configuración con un aviso, para completar sus datos, canchas, precios y Yape; su agenda no lo muestra hasta que se activen las reservas. |
| RNF-1 | **Costo cero:** solo una columna nueva y funciones de PostgreSQL. Los avisos van por enlaces `wa.me` (ADR-014). |
| RNF-2 | **Accesible:** el pin gris siempre va acompañado de la etiqueta en texto; no se distingue solo por color. |
| RNF-3 | **Compatible:** los locales que ya existen siguen con reservas (valor por defecto de la columna) y la web trata como «con reservas» cualquier dato que no traiga `reservas`. Igual, la migración 014 se ejecuta en Supabase **antes** de publicar la web. |

## 4. Plan técnico

```
Admin ─ «+ Agregar cancha» (Solo directorio) ─▶ POST /api/canchas { directorio: true }
        └▶ fn_registrar_directorio()  = fn_proponer_local() + publicado + accepts_bookings = false

Jugador ─ mapa / lista ─▶ GET /api/canchas  (cada cancha trae "reservas": true | false)
        └ ficha ─▶ fn_local_publico() con "reservas"; si es false: aviso + WhatsApp de ayuda, sin grilla

Reserva en un local del directorio ─▶ disparador en bookings ─▶ LOCAL_SIN_RESERVAS (409)

Admin ─ «Activar reservas» / «Pasar al directorio» ─▶ PATCH /api/admin/locales/:id
        └▶ fn_reservas_local()  (exige cancha con precio y Yape o Plin; no deja pasar al directorio con reservas futuras)
```

| Archivo | Cambio |
|---|---|
| `database/migrations/014_directorio.sql` | Columna `venues.accepts_bookings`, disparador `trg_bookings_local_con_reservas`, `fn_local_con_precio`, `fn_registrar_directorio`, `fn_reservas_local` y el dato `reservas` en `fn_catalogo_canchas`, `fn_local_publico`, `fn_locales_admin` (más `con_precio` y `con_yape`) y `fn_mis_locales_pago`. `fn_disponibilidad_local` ya no da turnos para el directorio |
| `database/pruebas/014_directorio.sql` | 46 comprobaciones de las reglas en PostgreSQL (también corren en GitHub Actions) |
| `apps/web/src/modules/catalogo/` | `reservas` en la cancha, `directorio` al registrar (`fn_registrar_directorio`) y caché que se renueva al publicar en el directorio |
| `apps/web/src/modules/locales/` | Acciones `activar_reservas` y `pasar_a_directorio` (`cambiarReservas`, renueva la ficha y el mapa), y `reservas` en los locales del admin y del dueño |
| `apps/web/src/modules/reservas/` | `reservas` en la ficha |
| `apps/web/src/modules/agenda/` | La agenda no muestra los locales del directorio |
| `apps/web/src/modules/asistente/aplicacion/asistente.casos-de-uso.ts` | Solo busca en locales con reservas |
| `apps/web/src/modules/compartido/dominio/` | Mensajes de error (`LOCAL_SIN_RESERVAS`, `FALTAN_PRECIOS`, `FALTA_YAPE`, `TIENE_RESERVAS_FUTURAS`, `LOCAL_SIN_CAMBIO`) y de WhatsApp («activar mi local» y «quitar mi local») |
| `apps/web/src/components/` y `app/` | Pin, tarjeta y ventanita del mapa; `FichaDirectorio`; casilla del formulario; filtros y botones del admin; aviso en la configuración y en el panel del dueño |
| `apps/web/public/openapi.yaml` | Campo `reservas`, `directorio` al registrar, acciones nuevas y error 409 (siguen siendo 31 operaciones) |

**Flujo con el dueño**, casi todo con lo que ya existe:
1. El dueño ve su local en el directorio y escribe con «¿Eres el dueño? Activa las reservas gratis».
2. El admin le asigna el local con su correo (`/admin` → Asignar dueño; ya existe).
3. El dueño corrige sus datos exactos y carga canchas, precios, horario y Yape en su configuración (ya existe).
4. El admin pulsa «Activar reservas». Desde ese momento el local recibe reservas en producción.

## 5. Criterios de aceptación

| # | Caso | Resultado esperado | Resultado |
|---|---|---|---|
| 1 | El admin registra una cancha con «Solo directorio» | Aparece al instante en el mapa con el pin gris y la etiqueta, sin pasar por «En revisión» | ✔ E2E |
| 2 | Un visitante abre la ficha de un local del directorio | Ve el aviso, «Cómo llegar» y los dos botones de WhatsApp; no ve la grilla | ✔ E2E |
| 3 | Alguien llama a `POST /api/reservas` con una cancha del directorio | `409 LOCAL_SIN_RESERVAS`; no se crea nada | ✔ E2E + SQL |
| 4 | El dueño intenta anotar una reserva en un local del directorio | La base responde `LOCAL_SIN_RESERVAS` (también un `INSERT` directo en `bookings`) | ✔ SQL |
| 5 | El admin pulsa «Activar reservas» en un local sin precio o sin Yape | `FALTAN_PRECIOS` o `FALTA_YAPE`, con un mensaje claro | ✔ SQL + Jest + E2E |
| 6 | El admin activa las reservas de un local completo | La ficha muestra la grilla y se puede reservar | ✔ E2E + SQL |
| 7 | El admin intenta pasar al directorio un local con reservas futuras | `TIENE_RESERVAS_FUTURAS` | ✔ SQL |
| 8 | El asistente busca canchas | No recomienda locales del directorio | ✔ Jest |
| 9 | Un dueño o un jugador intentan registrar en el directorio o activar reservas | `SOLO_ADMIN` (y sin sesión ni siquiera pueden llamar a las funciones) | ✔ SQL + Jest |
| 10 | Locales que existían antes de la migración | Siguen con reservas; las 25 E2E anteriores pasan sin cambios | ✔ E2E |

### Cómo se probó (07/12/2026)

- **PostgreSQL 16** con el esquema real y las migraciones 004 a 014: **46 de 46** comprobaciones de `database/pruebas/014_directorio.sql`. La migración se ejecutó dos veces seguidas sin errores.
- **Jest:** **420 de 420** pruebas (21 nuevas en `pruebas/unitarias/catalogo/directorio.test.ts`); cobertura 99,35 % de líneas.
- **E2E (Playwright):** **28 de 28** (3 nuevas en `pruebas-e2e/directorio.spec.ts`), en 1,9 minutos.
- ESLint y TypeScript sin errores; `next build` correcto.

**Hallazgo al probar:** en el formulario «+ Agregar cancha» los campos salían muy altos desde el rediseño (paso 13): `.campo` tiene `flex: 1 1 260px` y, dentro de una etiqueta en columna, eso es alto y no ancho. Se corrigió con `flex: none` en los formularios en columna, como ya se había hecho en el selector de la agenda.

## 6. Tareas

- [x] Spec 019, regla 9 de la constitución, ADR-018 y RC11
- [x] Migración `014_directorio.sql` y pruebas en PostgreSQL
- [x] Dominio, casos de uso, repositorios y rutas
- [x] Pantallas: mapa, lista, ficha, formulario, admin y configuración del dueño
- [x] OpenAPI, pruebas de Jest y E2E
- [x] Documentos: RF16, HU13, actores, RC11, ADR-018, modelo de datos, API, C4, plan y pruebas
- [ ] Ejecutar `014_directorio.sql` en Supabase antes del push (usuario)
- [ ] Cargar las canchas reales de Huamanga con datos propios (usuario)

### Mejoras futuras

- Que el dueño pida la activación desde su panel, con un botón, en lugar de escribir por WhatsApp
- Importar las canchas que ya existen en OpenStreetMap (`leisure=pitch`), con su crédito y respetando su licencia (ODbL)
