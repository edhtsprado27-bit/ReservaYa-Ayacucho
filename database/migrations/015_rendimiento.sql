-- =====================================================================
--  ReservaYa Ayacucho - 015_rendimiento.sql
--  Consultas que siguen rápidas cuando la base crece (spec 020).
--
--  Con un año de datos de prueba (unas 500 000 reservas), «Locales
--  publicados» del admin tardaba 203 ms en la base. La causa:
--  fn_reservas_futuras_cancha, que se llama por cada cancha, leía TODAS
--  las reservas de la cancha (unas 2 800 por año, casi todas ya jugadas)
--  y por cada una llamaba a fn_estado_visible (una función con
--  «SET search_path» no se puede incrustar en la consulta: se llama fila
--  por fila).
--
--  Ahora:
--    1. Un índice parcial solo con las reservas que todavía hay que
--       atender (por pagar, en revisión o confirmadas): las jugadas y las
--       canceladas no entran, así que es pequeño y no crece con la historia.
--       Trae el estado y el vencimiento, para contar sin leer la tabla.
--    2. La función usa ese índice y escribe la regla de fn_estado_visible
--       dentro de la consulta. El resultado es el mismo (lo comprueba
--       database/pruebas/015_rendimiento.sql).
--  Resultado con el año de datos: «Locales publicados» del admin pasa de
--  203 ms a 8 ms (contar las 205 canchas toma 4 ms). También se usa al
--  quitar una cancha, suspender un local o pasarlo al directorio.
--
--  Ejecutar en Supabase > SQL Editor DESPUÉS de 014. Se puede ejecutar
--  más de una vez.
-- =====================================================================

CREATE INDEX IF NOT EXISTS ix_bookings_por_atender
  ON bookings (court_id, ends_at) INCLUDE (status, hold_expires_at)
  WHERE status IN ('pending_payment', 'payment_review', 'confirmed');

-- Reservas futuras de una cancha que todavía hay que atender. Misma regla
-- que antes: un apartado por pagar que ya venció no cuenta (como en
-- fn_estado_visible, que lo muestra como «expired»).
CREATE OR REPLACE FUNCTION fn_reservas_futuras_cancha(p_cancha uuid)
RETURNS integer
LANGUAGE sql STABLE SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
  SELECT count(*)::int FROM bookings b
  WHERE b.court_id = p_cancha
    AND b.status IN ('pending_payment', 'payment_review', 'confirmed')
    AND NOT (b.status = 'pending_payment' AND b.hold_expires_at IS NOT NULL AND b.hold_expires_at <= now())
    AND b.ends_at > now();
$$;
REVOKE EXECUTE ON FUNCTION fn_reservas_futuras_cancha(uuid) FROM PUBLIC, anon, authenticated;
