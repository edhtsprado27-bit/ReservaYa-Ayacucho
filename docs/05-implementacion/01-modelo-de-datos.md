# Modelo de datos

> **Proyecto:** ReservaYa Ayacucho · **Base de datos:** PostgreSQL en Supabase · **Versión:** 2.2 (09/12/2026: índice de reservas por atender, migración 015)  
> **Archivos:** `database/supabase_inicial.sql` (tablas, restricciones y datos base) y `database/migrations/004` a `015` (funciones, RLS y cambios)

---

## 1. Objetivo

Describir las tablas que usa el sistema, qué módulo es dueño de cada una y las restricciones que protegen las reglas del negocio. El detalle de cada columna está en los archivos SQL del repositorio.

---

## 2. Tablas por módulo

| Módulo | Tablas | Qué guarda |
|---|---|---|
| Cuentas | `users` | Perfil de cada cuenta de Supabase Auth: nombre, teléfono, rol (`player`, `owner`, `admin`), estado (`active`, `suspended`) y motivo de la suspensión (`status_reason`, 012) |
| Catálogo | `districts`, `venues`, `courts`, `pricing_rules`, `court_operating_hours`, `court_blackouts` | Distritos de Huamanga (activos e inactivos), locales con su ubicación, estado de revisión y si reciben reservas (`accepts_bookings`, 014: `false` = directorio), canchas, tarifas normal y punta, horario de atención y cierres |
| Servicios del local | `amenities`, `venue_amenities` | Lista fija de 8 servicios (vestuarios, duchas, baños, estacionamiento, cafetería, tribuna, iluminación, balón incluido) y cuáles ofrece cada local (012) |
| Reservas | `bookings`, `booking_status_history` | Reservas con su rango de tiempo (`period`), estado, montos, apartado y clave de idempotencia; historial de cambios de estado |
| Pagos | `payments`, `receipt_extractions` | Comprobantes (ruta en Storage, huella SHA-256, método, estado) y lo que leyó la IA |
| IA | `ai_model_configs`, `ai_requests` | Modelo, respaldos, temperatura y prompt por función (`receipt_ocr` para los comprobantes y `chat_assistant` para el asistente, 013); registro de cada llamada (tokens, costo, latencia, estado), que también sirve para contar el cupo diario del asistente |
| Archivos | `storage.objects` (bucket `comprobantes`) | Capturas de Yape/Plin, privadas |
| Plataforma | `app_settings` | Ajustes generales: el WhatsApp de ayuda (`whatsapp_soporte`, 012) y los límites del asistente (`ia_asistente_por_dia` = 30 e `ia_asistente_por_cuenta` = 10, 013). Sin acceso directo desde la API: solo por funciones |
| Auditoría | `audit_logs` | Quién hizo cada cambio de administración (locales, canchas, servicios, roles, suspensiones, ajustes) |

---

## 3. Restricciones y reglas en la base de datos

| Regla | Cómo se implementa | Por qué en la base |
|---|---|---|
| Nunca dos reservas activas cruzadas en la misma cancha | `EXCLUDE USING gist (court_id WITH =, period WITH &&)` en `bookings` (`bookings_no_overlap`) | Es la única garantía que resiste pedidos simultáneos (ADR-011) |
| Un pedido repetido no duplica la reserva | Clave de idempotencia por intento en `fn_reservar` | Doble clic o red lenta |
| Máximo 2 reservas «por pagar» por persona; hasta 30 días antes | Validación dentro de `fn_reservar` | Evita que alguien aparte todas las horas sin pagar |
| El precio no lo decide el navegador | `fn_reservar` calcula el total turno por turno con `pricing_rules` | Seguridad |
| Los apartados vencen solos | Un apartado vencido se trata como libre al instante; `pg_cron` ejecuta `fn_expire_holds()` cada minuto | Libera el horario aunque nadie use la web |
| Las tablas sensibles no se exponen | RLS activado y `REVOKE` a `anon` y `authenticated` en `bookings`, `payments`, `ai_*`, `app_settings`; acceso solo por funciones `SECURITY DEFINER` que validan `auth.uid()` | Nadie ve quién reservó otro horario ni pagos ajenos |
| Una cuenta suspendida no puede hacer nada | `fn_usuario_actual()` solo devuelve cuentas `active`; todas las funciones con sesión la usan | La suspensión vale al instante aunque la persona tenga la sesión abierta |
| Ningún admin se quita el acceso por error | `fn_usuario_gestionable()` rechaza cambiar o suspender cuentas de administrador (`USUARIO_ES_ADMIN`) | Evita quedarse sin administrador |
| Un dueño con locales no pasa a jugador | `fn_cambiar_rol` responde `DUENO_CON_LOCALES` | Sus locales no quedan sin quien los administre |
| Un local del directorio no recibe reservas | Disparador `trg_bookings_local_con_reservas` en `bookings` (`LOCAL_SIN_RESERVAS`), sin importar si la reserva viene de `fn_reservar`, de `fn_reserva_manual` o de un `INSERT` directo; `fn_disponibilidad_local` no le da turnos y el catálogo y la ficha no publican su celular (014) | El jugador no puede pagar un adelanto que nadie atiende (regla 9, ADR-018) |
| Solo se activan las reservas de un local listo | `fn_reservas_local` exige una cancha con precio vigente (`FALTAN_PRECIOS`) y Yape o Plin (`FALTA_YAPE`); no deja volver al directorio con reservas futuras (`TIENE_RESERVAS_FUTURAS`) | El jugador necesita saber cuánto y a quién pagar |
| El mismo comprobante no sirve dos veces | Se compara el número de operación y la huella de la imagen (`duplicate_operation`) | Evita fraudes |

---

## 4. Funciones que usa la aplicación

| Módulo | Funciones (`fn_*`) |
|---|---|
| Catálogo | `fn_catalogo_canchas` (con servicios), `fn_proponer_local`, `fn_reemplazar_propuesta`, `fn_retirar_propuesta`, `fn_mis_pendientes`, `fn_revisar_local`, `fn_servicios_local` |
| Cuentas | `fn_mi_perfil` (con estado y motivo de suspensión) |
| Reservas | `fn_local_publico` (con servicios), `fn_disponibilidad_local`, `fn_reservar`, `fn_mis_reservas`, `fn_cancelar_reserva` |
| Pagos | `fn_estado_pago`, `fn_config_ia`, `fn_registrar_pago`, `fn_pagos_por_revisar`, `fn_revisar_pago`, `fn_mis_locales_pago`, `fn_guardar_datos_pago` |
| Agenda (010) | `fn_agenda_local`, `fn_reserva_manual`, `fn_gestionar_reserva`, `fn_bloquear_horario`, `fn_quitar_bloqueo` |
| Locales (011, 012) | `fn_config_local`, `fn_guardar_local`, `fn_guardar_servicios`, `fn_guardar_cancha`, `fn_agregar_cancha`, `fn_quitar_cancha`, `fn_locales_admin`, `fn_asignar_dueno`, `fn_cambiar_estado_local` |
| Usuarios (012) | `fn_usuarios_admin`, `fn_cambiar_rol`, `fn_cambiar_estado_usuario` |
| Ayuda por WhatsApp (012) | `fn_ajustes_publicos` (cualquiera), `fn_guardar_ajustes` (admin) |
| Directorio (014) | `fn_registrar_directorio` (admin: publica al instante, sin reservas), `fn_reservas_local` (admin: activar reservas o volver al directorio), `fn_local_con_precio` (interna). El dato `reservas` viaja en `fn_catalogo_canchas`, `fn_local_publico`, `fn_locales_admin` y `fn_mis_locales_pago` |
| Asistente (013) | `fn_cupo_asistente` (¿puede usar la IA? sin sesión, cupo de la cuenta o del día), `fn_config_ia` (`chat_assistant`), `fn_registrar_ia_asistente` (solo con sesión), `fn_uso_ia_hoy` (admin: uso del día UTC, como cuenta OpenRouter) |

Cada función corresponde a un método de un repositorio en `apps/web/src/modules/*/infraestructura/` (patrón Repository).

---

## 5. Índices principales

| Índice | Para qué consulta |
|---|---|
| `bookings_no_overlap` (GiST) | Detectar cruces de horario al reservar y armar la grilla |
| `ix_bookings_jugador_estado` | «Mis reservas» y el límite de reservas por pagar |
| `ix_payments_reserva_estado` | Estado del pago de una reserva |
| `ix_receipt_extractions_pago` | Lectura de la IA de cada pago |
| `ix_ai_requests_funcion_fecha` | Contar el uso de la IA del día por función (cupo del asistente y panel del admin) |
| `ix_bookings_por_atender` (parcial, 015) | Contar las reservas por atender de una cancha (`fn_reservas_futuras_cancha`): panel del admin, configuración del local, quitar una cancha, suspender un local o pasarlo al directorio. Solo guarda reservas por pagar, en revisión o confirmadas, así que no crece con el historial (2,8 MB con un año de datos) |

> El análisis del comportamiento de la base (planes de ejecución con `EXPLAIN ANALYZE`, pruebas de carga, medición con un año de datos y espacio frente a los 500 MB gratuitos) está en `docs/06-pruebas-y-calidad/02-pruebas-de-carga-y-analisis-bd.md` (ADR-020).
