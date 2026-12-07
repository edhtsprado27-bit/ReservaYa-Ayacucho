-- =====================================================================
--  ReservaYa Ayacucho - Pruebas de 014_directorio.sql (spec 019)
--
--  Se ejecutan en la base LOCAL de pruebas (la de las E2E), NO en Supabase:
--    cd apps/web
--    npm run e2e:base
--    psql "$E2E_DATABASE_URL" -f ../../database/pruebas/014_directorio.sql
--  Usan las cuentas y los locales de pruebas-e2e/supabase-de-pruebas/datos-e2e.sql
--  y simulan la sesión de cada cuenta como lo hace Supabase (request.jwt.claims).
--  Todo va en una transacción que se deshace al final (ROLLBACK): la base queda igual.
--  Si un caso falla, psql se detiene y muestra cuál.
-- =====================================================================
\set ON_ERROR_STOP on
BEGIN;

CREATE FUNCTION pg_temp.como(p_correo text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN
  PERFORM set_config('request.jwt.claims',
    coalesce((SELECT jsonb_build_object('sub', auth_user_id, 'role', 'authenticated')::text
              FROM users WHERE email = p_correo), ''), true);
END $$;

CREATE FUNCTION pg_temp.falla(p_sql text, p_codigo text) RETURNS text LANGUAGE plpgsql AS $$
BEGIN
  EXECUTE p_sql;
  RAISE EXCEPTION 'NO FALLÓ: % (se esperaba %)', p_sql, p_codigo;
EXCEPTION WHEN others THEN
  IF SQLERRM = p_codigo THEN RETURN 'ok ' || p_codigo; END IF;
  RAISE EXCEPTION 'Error distinto en %: % (se esperaba %)', p_sql, SQLERRM, p_codigo;
END $$;

CREATE FUNCTION pg_temp.ok(p_cond boolean, p_caso text) RETURNS text LANGUAGE plpgsql AS $$
BEGIN
  IF NOT coalesce(p_cond, false) THEN RAISE EXCEPTION 'FALLÓ: %', p_caso; END IF;
  RETURN 'ok ' || p_caso;
END $$;

\echo '== 10. Locales de antes siguen con reservas'
SELECT pg_temp.ok((SELECT bool_and(accepts_bookings) FROM venues WHERE slug IN ('complejo-los-andes', 'la-canchita-del-barrio')), 'antes = con reservas');

\echo '== Catálogo, ficha y grilla'
SELECT pg_temp.ok((SELECT NOT reservas FROM fn_catalogo_canchas() WHERE slug = 'grass-del-directorio'), 'catálogo: directorio reservas=false');
SELECT pg_temp.ok((SELECT reservas FROM fn_catalogo_canchas() WHERE slug = 'complejo-los-andes'), 'catálogo: Los Andes reservas=true');
SELECT pg_temp.ok((fn_local_publico('grass-del-directorio')->>'reservas')::boolean = false, 'ficha: reservas=false');
SELECT pg_temp.ok((SELECT count(*) FROM fn_disponibilidad_local('e2e00000-0000-4000-8000-000000000004', fn_hoy_lima() + 1)) = 0, 'grilla: directorio sin turnos');
UPDATE venues SET whatsapp_phone = '+51955111222' WHERE slug = 'grass-del-directorio';
SELECT pg_temp.ok((SELECT telefono IS NULL FROM fn_catalogo_canchas() WHERE slug = 'grass-del-directorio')
                  AND fn_local_publico('grass-del-directorio')->>'telefono' IS NULL, 'directorio: no publica el celular');
SELECT pg_temp.ok((SELECT telefono IS NOT NULL FROM fn_catalogo_canchas() WHERE slug = 'complejo-los-andes'), 'con reservas: sí muestra su WhatsApp');
SELECT pg_temp.ok((SELECT count(*) FROM fn_disponibilidad_local('e2e00000-0000-4000-8000-000000000001', fn_hoy_lima() + 1)) > 0, 'grilla: Los Andes con turnos');

\echo '== 3. Jugador intenta reservar en el directorio'
SELECT pg_temp.como('jugador@e2e.pe');
SELECT pg_temp.falla($$SELECT fn_reservar('e2e00000-0000-4000-8000-0000000000c5',
  ((fn_hoy_lima() + 1) + time '10:00') AT TIME ZONE 'America/Lima',
  ((fn_hoy_lima() + 1) + time '11:00') AT TIME ZONE 'America/Lima', 'clave-dir-1')$$, 'LOCAL_SIN_RESERVAS');
SELECT pg_temp.ok((SELECT count(*) FROM bookings b JOIN courts c ON c.id = b.court_id
                   WHERE c.venue_id = 'e2e00000-0000-4000-8000-000000000004') = 0, 'no se creó nada');

\echo '== 9. Dueño y jugador no pueden registrar en el directorio ni activar reservas'
SELECT pg_temp.falla($$SELECT fn_registrar_directorio('Grass X', 'Ayacucho', -13.16, -74.22)$$, 'SOLO_ADMIN');
SELECT pg_temp.falla($$SELECT fn_reservas_local('e2e00000-0000-4000-8000-000000000004', true)$$, 'SOLO_ADMIN');
SELECT pg_temp.como('dueno@e2e.pe');
SELECT pg_temp.falla($$SELECT fn_registrar_directorio('Grass X', 'Ayacucho', -13.16, -74.22)$$, 'SOLO_ADMIN');
SELECT pg_temp.falla($$SELECT fn_reservas_local('e2e00000-0000-4000-8000-000000000001', false)$$, 'SOLO_ADMIN');
SELECT pg_temp.ok(NOT has_function_privilege('anon', 'fn_registrar_directorio(text, text, numeric, numeric, text, text, text[], boolean)', 'execute'), 'anon sin permiso registrar');
SELECT pg_temp.ok(NOT has_function_privilege('anon', 'fn_reservas_local(uuid, boolean)', 'execute'), 'anon sin permiso activar');
SELECT pg_temp.ok(NOT has_function_privilege('anon', 'fn_local_con_precio(uuid)', 'execute'), 'anon sin permiso con_precio');
SELECT pg_temp.ok(has_function_privilege('anon', 'fn_catalogo_canchas()', 'execute'), 'anon sí ve el catálogo');

\echo '== 1. Admin registra en el directorio'
SELECT pg_temp.como('admin@e2e.pe');
SELECT fn_registrar_directorio('Grass Nuevo', 'Carmen Alto', -13.1755, -74.2222, 'Jr. Prueba 123', 'Frente al parque', ARRAY['futbol'], false) AS nuevo \gset
\echo :nuevo
SELECT pg_temp.ok((SELECT status = 'approved' AND NOT accepts_bookings AND whatsapp_phone IS NULL AND reviewed_by IS NOT NULL
                   FROM venues WHERE name = 'Grass Nuevo'), 'publicado al instante, sin reservas ni teléfono');
SELECT pg_temp.ok((SELECT owner_id = '00000000-0000-0000-0000-00000000a001' FROM venues WHERE name = 'Grass Nuevo'), 'de la plataforma (sin dueño)');
SELECT pg_temp.ok((SELECT count(*) FROM courts c JOIN venues v ON v.id = c.venue_id WHERE v.name = 'Grass Nuevo') = 1, 'con su cancha');
SELECT pg_temp.ok(NOT fn_local_con_precio((SELECT id FROM venues WHERE name = 'Grass Nuevo')), 'sin precio');
SELECT pg_temp.ok(EXISTS (SELECT 1 FROM fn_catalogo_canchas() WHERE nombre = 'Grass Nuevo' AND NOT reservas), 'en el mapa como directorio');
SELECT pg_temp.ok(EXISTS (SELECT 1 FROM audit_logs WHERE action = 'directory_add' AND diff->>'nombre' = 'Grass Nuevo'), 'auditado directory_add');
SELECT pg_temp.falla($$SELECT fn_registrar_directorio('grass nuevo', 'Carmen Alto', -13.19, -74.25)$$, 'LOCAL_DUPLICADO');
SELECT pg_temp.falla($$SELECT fn_registrar_directorio('Otro Grass', 'Carmen Alto', -13.1755, -74.2222)$$, 'LOCAL_DUPLICADO');
SELECT pg_temp.falla($$SELECT fn_registrar_directorio('Lejos', 'Ayacucho', -12.0, -77.0)$$, 'FUERA_DE_HUAMANGA');

\echo '== Admin: su lista de locales para la agenda no se llena con el directorio'
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM fn_mis_locales_pago() WHERE NOT reservas), 'admin: mis locales sin directorio');
SELECT pg_temp.ok((SELECT NOT reservas AND con_precio AND con_yape FROM fn_locales_admin() WHERE slug = 'grass-del-directorio'), 'locales_admin: directorio listo para activar');
SELECT pg_temp.ok((SELECT NOT reservas AND NOT con_precio AND NOT con_yape FROM fn_locales_admin() WHERE nombre = 'Grass Nuevo'), 'locales_admin: Grass Nuevo incompleto');

\echo '== 5. Activar sin precio o sin Yape'
SELECT pg_temp.falla($$SELECT fn_reservas_local((SELECT id FROM venues WHERE name = 'Grass Nuevo'), true)$$, 'FALTAN_PRECIOS');
INSERT INTO pricing_rules (court_id, name, start_time, end_time, price_per_hour)
SELECT c.id, 'Normal', time '08:00', time '23:00', 50 FROM courts c JOIN venues v ON v.id = c.venue_id WHERE v.name = 'Grass Nuevo';
SELECT pg_temp.falla($$SELECT fn_reservas_local((SELECT id FROM venues WHERE name = 'Grass Nuevo'), true)$$, 'FALTA_YAPE');
UPDATE venues SET plin_phone = '955000111' WHERE name = 'Grass Nuevo';
SELECT pg_temp.ok((fn_reservas_local((SELECT id FROM venues WHERE name = 'Grass Nuevo'), true)->>'reservas')::boolean, 'activado con precio y Plin');
SELECT pg_temp.falla($$SELECT fn_reservas_local((SELECT id FROM venues WHERE name = 'Grass Nuevo'), true)$$, 'LOCAL_SIN_CAMBIO');
SELECT pg_temp.ok(EXISTS (SELECT 1 FROM audit_logs WHERE action = 'enable_bookings'), 'auditado enable_bookings');
SELECT pg_temp.falla($$SELECT fn_reservas_local('e2e00000-0000-4000-8000-000000000003', true)$$, 'LOCAL_NO_ENCONTRADO');
SELECT pg_temp.falla($$SELECT fn_reservas_local('e2e00000-0000-4000-8000-0000000000ff', true)$$, 'LOCAL_NO_ENCONTRADO');

\echo '== 4. Dueño asignado al directorio no puede anotar reservas'
SELECT fn_asignar_dueno('e2e00000-0000-4000-8000-000000000004', 'dueno2@e2e.pe') IS NOT NULL AS asignado;
SELECT pg_temp.como('dueno2@e2e.pe');
SELECT pg_temp.ok(EXISTS (SELECT 1 FROM fn_mis_locales_pago() WHERE id = 'e2e00000-0000-4000-8000-000000000004' AND NOT reservas), 'dueño ve su local del directorio para configurarlo');
SELECT pg_temp.falla($$SELECT fn_reserva_manual('e2e00000-0000-4000-8000-0000000000c5',
  ((fn_hoy_lima() + 1) + time '10:00') AT TIME ZONE 'America/Lima',
  ((fn_hoy_lima() + 1) + time '11:00') AT TIME ZONE 'America/Lima', 'Cliente')$$, 'LOCAL_SIN_RESERVAS');
SELECT pg_temp.falla($$INSERT INTO bookings (court_id, player_id, starts_at, ends_at, status, total_amount)
  SELECT 'e2e00000-0000-4000-8000-0000000000c5', id, now() + interval '1 day', now() + interval '25 hours', 'confirmed', 55
  FROM users WHERE email = 'jugador@e2e.pe'$$, 'LOCAL_SIN_RESERVAS');

\echo '== 6. Activar el directorio y reservar'
SELECT pg_temp.como('admin@e2e.pe');
SELECT pg_temp.ok((fn_reservas_local('e2e00000-0000-4000-8000-000000000004', true)->>'reservas')::boolean, 'activado');
SELECT pg_temp.ok((SELECT count(*) FROM fn_disponibilidad_local('e2e00000-0000-4000-8000-000000000004', fn_hoy_lima() + 1)) > 0, 'ahora tiene turnos');
SELECT pg_temp.como('jugador@e2e.pe');
SELECT (fn_reservar('e2e00000-0000-4000-8000-0000000000c5',
  ((fn_hoy_lima() + 1) + time '10:00') AT TIME ZONE 'America/Lima',
  ((fn_hoy_lima() + 1) + time '11:00') AT TIME ZONE 'America/Lima', 'clave-dir-2')->>'codigo') IS NOT NULL AS reservo;

\echo '== 7. Pasar al directorio con reservas futuras'
SELECT pg_temp.como('admin@e2e.pe');
SELECT pg_temp.falla($$SELECT fn_reservas_local('e2e00000-0000-4000-8000-000000000004', false)$$, 'TIENE_RESERVAS_FUTURAS');
SELECT pg_temp.ok(NOT (fn_reservas_local('e2e00000-0000-4000-8000-000000000002', false)->>'reservas')::boolean, 'Canchita sin reservas futuras pasa al directorio');
SELECT pg_temp.ok(EXISTS (SELECT 1 FROM audit_logs WHERE action = 'directory_only'), 'auditado directory_only');
SELECT pg_temp.ok((SELECT NOT reservas FROM fn_catalogo_canchas() WHERE slug = 'la-canchita-del-barrio'), 'Canchita aparece como directorio');

ROLLBACK;
\echo '== Todas las pruebas de 014 pasaron'
