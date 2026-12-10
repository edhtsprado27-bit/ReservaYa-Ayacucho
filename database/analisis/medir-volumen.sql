-- =====================================================================
--  ReservaYa Ayacucho · Tiempo de las consultas de cada pantalla
--
--  SOLO para la base LOCAL de pruebas (reservaya_e2e). Mide, como la
--  cuenta que usa cada pantalla, cuánto tarda la base en responder:
--  se repite cada consulta 15 veces y se informa la mediana y el p95.
--  Las reservas de prueba se deshacen al momento: la base queda igual.
--
--  Se corre dos veces: con los datos de las E2E (pocos datos, como hoy
--  en producción) y después de datos-de-volumen.sql (un año de uso).
--  Desde apps/web, con la base local preparada (npm run e2e:base):
--    psql "$E2E_DATABASE_URL" -q -f ../../database/analisis/medir-volumen.sql
--  Resultados guardados: database/analisis/resultados/
-- =====================================================================
\set ON_ERROR_STOP on
\pset footer off

DO $$
BEGIN
  IF current_database() <> 'reservaya_e2e' THEN
    RAISE EXCEPTION 'Este script es solo para la base local de pruebas (reservaya_e2e), no para %', current_database();
  END IF;
END $$;

BEGIN;

-- Sesión de una cuenta, como la arma Supabase con el JWT
CREATE FUNCTION pg_temp.como(p_correo text) RETURNS void LANGUAGE plpgsql AS $$
DECLARE v_auth uuid;
BEGIN
  SELECT auth_user_id INTO v_auth FROM users WHERE email = p_correo;
  IF v_auth IS NULL THEN
    -- Cuentas de volumen: se les da un id de sesión solo dentro de esta transacción
    SET LOCAL session_replication_role = replica;
    v_auth := gen_random_uuid();
    UPDATE users SET auth_user_id = v_auth WHERE email = p_correo;
    SET LOCAL session_replication_role = origin;
  END IF;
  PERFORM set_config('request.jwt.claims', jsonb_build_object('sub', v_auth, 'role', 'authenticated')::text, true);
END $$;

-- Ejecuta la consulta N veces y devuelve la mediana y el p95 en milisegundos.
-- «x::text» obliga a PostgreSQL a calcular todas las columnas (si no, puede
-- saltarse una función cuyo resultado nadie lee).
CREATE FUNCTION pg_temp.medir(p_consulta text, p_veces int DEFAULT 15)
RETURNS TABLE (mediana_ms numeric, p95_ms numeric, filas bigint) LANGUAGE plpgsql AS $$
DECLARE
  v_t0 timestamptz; v_ms numeric[] := '{}'; v_filas bigint;
BEGIN
  EXECUTE format('SELECT count(*) FROM (%s) x WHERE x::text IS NOT NULL', p_consulta) INTO v_filas; -- calienta la caché
  FOR i IN 1..p_veces LOOP
    v_t0 := clock_timestamp();
    EXECUTE format('SELECT count(*) FROM (%s) x WHERE x::text IS NOT NULL', p_consulta) INTO v_filas;
    v_ms := v_ms || (extract(epoch FROM clock_timestamp() - v_t0) * 1000)::numeric;
  END LOOP;
  RETURN QUERY
    SELECT round(percentile_cont(0.5) WITHIN GROUP (ORDER BY m)::numeric, 2),
           round(percentile_cont(0.95) WITHIN GROUP (ORDER BY m)::numeric, 2),
           v_filas
    FROM unnest(v_ms) m;
END $$;

-- Reserva y la deshace en el acto (subtransacción): mide fn_reservar completo
CREATE FUNCTION pg_temp.medir_reserva(p_cancha uuid, p_fecha date, p_veces int DEFAULT 15)
RETURNS TABLE (mediana_ms numeric, p95_ms numeric, filas bigint) LANGUAGE plpgsql AS $$
DECLARE
  v_t0 timestamptz; v_ms numeric[] := '{}'; v_inicio timestamptz;
BEGIN
  SELECT d.inicio INTO v_inicio
  FROM fn_disponibilidad_local((SELECT venue_id FROM courts WHERE id = p_cancha), p_fecha) d
  WHERE d.cancha_id = p_cancha AND d.estado = 'libre'
  ORDER BY d.inicio LIMIT 1;
  IF v_inicio IS NULL THEN RAISE EXCEPTION 'No hay horas libres para medir la reserva'; END IF;
  FOR i IN 0..p_veces LOOP
    v_t0 := clock_timestamp();
    BEGIN
      PERFORM fn_reservar(p_cancha, v_inicio, v_inicio + interval '1 hour', 'medir-' || i || '-' || gen_random_uuid());
      RAISE EXCEPTION 'DESHACER';
    EXCEPTION WHEN raise_exception THEN
      IF SQLERRM <> 'DESHACER' THEN RAISE; END IF;
    END;
    IF i > 0 THEN v_ms := v_ms || (extract(epoch FROM clock_timestamp() - v_t0) * 1000)::numeric; END IF;
  END LOOP;
  RETURN QUERY
    SELECT round(percentile_cont(0.5) WITHIN GROUP (ORDER BY m)::numeric, 2),
           round(percentile_cont(0.95) WITHIN GROUP (ORDER BY m)::numeric, 2), 1::bigint
    FROM unnest(v_ms) m;
END $$;

CREATE TEMP TABLE resultados (n int, pantalla text, cuenta text, mediana_ms numeric, p95_ms numeric, filas bigint);

-- El local más cargado: el primero de volumen si existe; si no, el de las E2E
CREATE TEMP TABLE objetivo AS
SELECT v.id AS local_id, v.slug, v.name, v.owner_id,
       (SELECT c.id FROM courts c WHERE c.venue_id = v.id AND c.status = 'active' ORDER BY c.sort_order, c.name LIMIT 1) AS cancha_id,
       (SELECT email FROM users WHERE id = v.owner_id) AS dueno,
       COALESCE((SELECT u.email FROM users u WHERE u.email = 'jugador1@volumen.test'), 'jugador@e2e.pe') AS jugador
FROM venues v
WHERE v.slug IN ('vol-1', 'complejo-los-andes')
ORDER BY v.slug = 'vol-1' DESC
LIMIT 1;

SELECT name AS local_medido, dueno, jugador FROM objetivo;

-- 1-3. Lo que ve cualquiera (sin sesión)
INSERT INTO resultados SELECT 1, 'Mapa: catálogo (GET /api/canchas)', 'sin sesión', * FROM pg_temp.medir('SELECT * FROM fn_catalogo_canchas()');
INSERT INTO resultados SELECT 2, 'Ficha del local', 'sin sesión', * FROM pg_temp.medir(format('SELECT fn_local_publico(%L)', (SELECT slug FROM objetivo)));
INSERT INTO resultados SELECT 3, 'Grilla de un día (GET /api/disponibilidad)', 'sin sesión', * FROM pg_temp.medir(format('SELECT * FROM fn_disponibilidad_local(%L, fn_hoy_lima() + 3)', (SELECT local_id FROM objetivo)));

-- 4-5. Jugador
DO $$ BEGIN PERFORM pg_temp.como((SELECT jugador FROM objetivo)); END $$;
INSERT INTO resultados SELECT 4, 'Mis reservas', (SELECT jugador FROM objetivo), * FROM pg_temp.medir('SELECT * FROM fn_mis_reservas()');
DO $$ BEGIN PERFORM pg_temp.como('jugador3@e2e.pe'); END $$;
INSERT INTO resultados SELECT 5, 'Reservar (fn_reservar, se deshace)', 'jugador3@e2e.pe', * FROM pg_temp.medir_reserva((SELECT cancha_id FROM objetivo), fn_hoy_lima() + 5);

-- 6-7. Dueño del local
DO $$ BEGIN PERFORM pg_temp.como((SELECT dueno FROM objetivo)); END $$;
INSERT INTO resultados SELECT 6, 'Agenda del día', '', * FROM pg_temp.medir(format('SELECT fn_agenda_local(%L, fn_hoy_lima())', (SELECT local_id FROM objetivo)));
INSERT INTO resultados SELECT 7, 'Pagos por revisar', '', * FROM pg_temp.medir('SELECT * FROM fn_pagos_por_revisar()');

-- 8. Admin
DO $$ BEGIN PERFORM pg_temp.como('admin@e2e.pe'); END $$;
INSERT INTO resultados SELECT 8, 'Locales publicados del admin', 'admin@e2e.pe', * FROM pg_temp.medir('SELECT * FROM fn_locales_admin()');

UPDATE resultados SET cuenta = 'dueño del local' WHERE n IN (6, 7);

SELECT pantalla, cuenta, mediana_ms, p95_ms, filas FROM resultados ORDER BY n;

SELECT (SELECT count(*) FROM venues) AS locales, (SELECT count(*) FROM courts) AS canchas,
       (SELECT count(*) FROM bookings) AS reservas, (SELECT count(*) FROM payments) AS pagos;

ROLLBACK;
