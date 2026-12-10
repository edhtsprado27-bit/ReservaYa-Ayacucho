-- =====================================================================
--  ReservaYa Ayacucho - Pruebas de 015_rendimiento.sql (spec 020)
--
--  Comprueba que la nueva fn_reservas_futuras_cancha cuenta EXACTAMENTE lo
--  mismo que la anterior, también en los casos del borde (una reserva que
--  empezó hace 3 horas y aún no termina, un apartado vencido...).
--  Se ejecuta en la base LOCAL de pruebas, como 014_directorio.sql:
--    psql "$E2E_DATABASE_URL" -f ../../database/pruebas/015_rendimiento.sql
--  Todo se deshace al final (ROLLBACK).
-- =====================================================================
\set ON_ERROR_STOP on
BEGIN;

-- La versión anterior (011), para comparar
CREATE FUNCTION pg_temp.futuras_antes(p_cancha uuid) RETURNS integer LANGUAGE sql STABLE AS $$
  SELECT count(*)::int FROM public.bookings b
  WHERE b.court_id = p_cancha
    AND public.fn_estado_visible(b.status, b.hold_expires_at) IN ('pending_payment', 'payment_review', 'confirmed')
    AND b.ends_at > now();
$$;

CREATE FUNCTION pg_temp.ok(p_cond boolean, p_caso text) RETURNS text LANGUAGE plpgsql AS $$
BEGIN
  IF NOT coalesce(p_cond, false) THEN RAISE EXCEPTION 'FALLÓ: %', p_caso; END IF;
  RETURN 'ok ' || p_caso;
END $$;

-- Casos del borde en la cancha de Grass del Directorio (sin otras reservas).
-- Se insertan sin disparadores para poder poner reservas que ya empezaron.
SET LOCAL session_replication_role = replica;
INSERT INTO bookings (code, court_id, guest_name, starts_at, ends_at, status, source, price_per_hour,
                      total_amount, deposit_amount, hold_expires_at)
SELECT x.codigo, 'e2e00000-0000-4000-8000-0000000000c5', 'Prueba 015',
       date_trunc('hour', now()) + x.desde, date_trunc('hour', now()) + x.hasta,
       x.estado::booking_status, 'owner_manual', 50, 50, 0, x.vence
FROM (VALUES  -- horarios que no se cruzan (la base no deja cruzar reservas activas)
  ('P015-PASADA', interval '-9 hours', interval '-5 hours', 'confirmed',      NULL::timestamptz),   -- no: ya terminó
  ('P015-EMPEZO', interval '-3 hours', interval '1 hour',   'confirmed',      NULL),                -- cuenta: empezó y aún no termina
  ('P015-VENCID', interval '2 hours',  interval '3 hours',  'pending_payment', now() - interval '1 minute'), -- no: apartado vencido
  ('P015-APARTA', interval '4 hours',  interval '5 hours',  'pending_payment', now() + interval '10 minutes'), -- cuenta
  ('P015-REVISA', interval '6 hours',  interval '7 hours',  'payment_review', NULL),                -- cuenta
  ('P015-CANCEL', interval '8 hours',  interval '9 hours',  'cancelled',      NULL),                -- no
  ('P015-COMPLE', interval '10 hours', interval '11 hours', 'completed',      NULL)                 -- no
) AS x(codigo, desde, hasta, estado, vence);
SET LOCAL session_replication_role = origin;

SELECT pg_temp.ok(fn_reservas_futuras_cancha('e2e00000-0000-4000-8000-0000000000c5') = 3, 'cuenta 3 de los 7 casos del borde');
SELECT pg_temp.ok(pg_temp.futuras_antes('e2e00000-0000-4000-8000-0000000000c5') = 3, 'la versión anterior también cuenta 3');
SELECT pg_temp.ok(NOT EXISTS (
  SELECT 1 FROM courts c WHERE fn_reservas_futuras_cancha(c.id) <> pg_temp.futuras_antes(c.id)
), 'mismo resultado que antes en todas las canchas');
SELECT pg_temp.ok(NOT has_function_privilege('authenticated', 'fn_reservas_futuras_cancha(uuid)', 'execute'), 'sigue cerrada a la API');
SELECT pg_temp.ok(EXISTS (SELECT 1 FROM pg_indexes WHERE indexname = 'ix_bookings_por_atender'
                          AND indexdef LIKE '%WHERE (status = ANY%'), 'existe el índice parcial de reservas por atender');

ROLLBACK;
\echo '== Todas las pruebas de 015 pasaron'
