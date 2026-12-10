-- =====================================================================
--  ReservaYa Ayacucho · Datos de volumen para el análisis de la base
--
--  SOLO para la base LOCAL de pruebas (la de las E2E). NUNCA en Supabase:
--  el script se detiene si la base no se llama reservaya_e2e.
--
--  Simula un año de uso con 60 locales que reciben reservas, 20 del
--  directorio, 3 000 jugadores y unas 500 000 reservas (pasadas y de los
--  próximos 30 días), con sus pagos. Sirve para ver si las consultas
--  siguen rápidas y usan sus índices cuando la base crece.
--
--    cd apps/web
--    npm run e2e:base
--    psql "$E2E_DATABASE_URL" -f ../../database/analisis/datos-de-volumen.sql
--    psql "$E2E_DATABASE_URL" -q -f ../../database/analisis/medir-volumen.sql
--
--  Tarda 1 a 3 minutos. Los datos se reconocen por el correo @volumen.test
--  y el prefijo «Vol» de los locales.
-- =====================================================================
\set ON_ERROR_STOP on

DO $$
BEGIN
  IF current_database() <> 'reservaya_e2e' THEN
    RAISE EXCEPTION 'Este script es solo para la base local de pruebas (reservaya_e2e), no para %', current_database();
  END IF;
END $$;

SELECT setseed(0.2026); -- siempre los mismos datos

-- Carga masiva: sin disparadores ni claves foráneas (solo en esta sesión).
-- Las restricciones CHECK y EXCLUDE (anti doble reserva) siguen activas.
SET session_replication_role = replica;

-- 1. Jugadores y dueños --------------------------------------------------
INSERT INTO users (id, role, full_name, email, phone)
SELECT gen_random_uuid(), 'player', 'Jugador ' || n, 'jugador' || n || '@volumen.test', '97' || lpad(n::text, 7, '0')
FROM generate_series(1, 3000) n;

INSERT INTO users (id, role, full_name, email, phone)
SELECT gen_random_uuid(), 'owner', 'Dueño ' || n, 'dueno' || n || '@volumen.test', '96' || lpad(n::text, 7, '0')
FROM generate_series(1, 30) n;

-- 2. Locales: 60 con reservas (2 por dueño) y 20 del directorio ---------
WITH distritos AS (
  SELECT id, row_number() OVER (ORDER BY id) AS k FROM districts WHERE is_active
), duenos AS (
  SELECT id, row_number() OVER (ORDER BY email) AS k FROM users WHERE email LIKE 'dueno%@volumen.test'
)
INSERT INTO venues (id, owner_id, district_id, name, slug, address, lat, lng, status, accepts_bookings,
                    yape_phone, payment_holder_name, whatsapp_phone)
SELECT gen_random_uuid(),
       CASE WHEN n <= 60 THEN (SELECT id FROM duenos WHERE k = (n + 1) / 2)
            ELSE '00000000-0000-0000-0000-00000000a001' END,
       (SELECT id FROM distritos WHERE k = 1 + n % (SELECT count(*) FROM distritos)),
       'Vol ' || lpad(n::text, 2, '0') || CASE WHEN n <= 60 THEN ' Grass' ELSE ' Directorio' END,
       'vol-' || n,
       'Jr. Volumen ' || n,
       -13.120 - (n % 10) * 0.008,
       -74.250 + (n / 10) * 0.008,
       'approved', n <= 60,
       CASE WHEN n <= 60 THEN '95' || lpad(n::text, 7, '0') END,
       CASE WHEN n <= 60 THEN 'Titular ' || n END,
       CASE WHEN n <= 60 THEN '+5195' || lpad(n::text, 7, '0') END
FROM generate_series(1, 80) n;

-- 3. Canchas (3 por local con reservas, 1 en el directorio), horario y precios
INSERT INTO courts (venue_id, name, sport, surface, sort_order)
SELECT v.id, 'Cancha ' || k, CASE WHEN k = 3 THEN 'voley'::sport_type ELSE 'futbol' END, 'grass_sintetico', k
FROM venues v
CROSS JOIN generate_series(1, 3) k
WHERE v.slug LIKE 'vol-%' AND (v.accepts_bookings OR k = 1);

INSERT INTO court_operating_hours (court_id, day_of_week, open_time, close_time)
SELECT c.id, d, time '08:00', time '23:00'
FROM courts c JOIN venues v ON v.id = c.venue_id
CROSS JOIN generate_series(0, 6) d
WHERE v.slug LIKE 'vol-%';

INSERT INTO pricing_rules (court_id, name, is_peak, start_time, end_time, price_per_hour, priority)
SELECT c.id, 'Normal', false, time '00:00', time '24:00', 40 + (abs(hashtext(c.id::text)) % 4) * 5, 0
FROM courts c JOIN venues v ON v.id = c.venue_id
WHERE v.slug LIKE 'vol-%' AND v.accepts_bookings
UNION ALL
SELECT c.id, 'Punta', true, time '18:00', time '23:00', 70, 1
FROM courts c JOIN venues v ON v.id = c.venue_id
WHERE v.slug LIKE 'vol-%' AND v.accepts_bookings;

-- 4. Reservas: cada cancha, cada día de hace un año hasta dentro de 30 días,
--    unas 7 horas de 08:00 a 22:00 (nunca se cruzan: cada hora es distinta)
CREATE TEMP TABLE jugadores_vol AS
SELECT id, row_number() OVER (ORDER BY email) - 1 AS k FROM users WHERE email LIKE 'jugador%@volumen.test';
CREATE UNIQUE INDEX ON jugadores_vol (k);

CREATE TEMP SEQUENCE codigo_vol;

INSERT INTO bookings (code, court_id, player_id, guest_name, starts_at, ends_at, status, source,
                      price_per_hour, total_amount, deposit_amount, amount_paid, hold_expires_at,
                      cancelled_at, created_at)
SELECT 'V' || lpad(nextval('codigo_vol')::text, 10, '0'),
       t.court_id,
       CASE WHEN t.manual THEN NULL ELSE (SELECT j.id FROM jugadores_vol j WHERE j.k = t.r_jugador) END,
       CASE WHEN t.manual THEN 'Cliente del local' END,
       t.inicio, t.inicio + interval '1 hour',
       t.estado::booking_status,
       CASE WHEN t.manual THEN 'owner_manual'::booking_source ELSE 'web' END,
       t.precio, t.precio, CASE WHEN t.manual THEN 0 ELSE t.precio / 2 END,
       CASE WHEN t.estado IN ('completed', 'confirmed', 'no_show') AND NOT t.manual THEN t.precio / 2 ELSE 0 END,
       CASE WHEN t.estado = 'pending_payment' THEN now() + interval '15 minutes' END,
       CASE WHEN t.estado = 'cancelled' THEN t.inicio - interval '1 day' END,
       t.inicio - interval '2 days'
FROM (
  SELECT c.id AS court_id,
         ((fn_hoy_lima() + d) + make_time(h, 0, 0)) AT TIME ZONE 'America/Lima' AS inicio,
         CASE WHEN h >= 18 THEN 70 ELSE 45 END::numeric AS precio,
         random() < 0.15 AS manual,
         floor(random() * 3000)::int AS r_jugador,
         CASE
           WHEN d < 0 THEN (ARRAY['completed','completed','completed','completed','completed','completed',
                                  'completed','completed','completed','completed','completed','completed',
                                  'completed','completed','completed','completed','completed','cancelled',
                                  'cancelled','no_show'])[1 + floor(random() * 20)::int]
           WHEN d = 0 THEN 'confirmed'
           ELSE (ARRAY['confirmed','confirmed','confirmed','confirmed','confirmed','confirmed','confirmed',
                       'cancelled','cancelled','payment_review','pending_payment',
                       'confirmed','confirmed','confirmed','confirmed','confirmed','confirmed','confirmed',
                       'cancelled','payment_review'])[1 + floor(random() * 20)::int]
         END AS estado
  FROM courts c
  JOIN venues v ON v.id = c.venue_id AND v.slug LIKE 'vol-%' AND v.accepts_bookings
  CROSS JOIN generate_series(-365, 30) d
  CROSS JOIN generate_series(8, 22) h
  WHERE random() < 7.0 / 15
) t;

-- 5. Pagos: el adelanto por Yape de cada reserva web que lo necesitaba
INSERT INTO payments (booking_id, method, amount, operation_number, status, paid_at, reviewed_at, created_at)
SELECT b.id, 'yape', b.deposit_amount, lpad((row_number() OVER ())::text, 8, '0'),
       CASE WHEN b.status = 'payment_review' THEN 'submitted' ELSE 'approved' END::payment_status,
       b.created_at, CASE WHEN b.status <> 'payment_review' THEN b.created_at + interval '10 minutes' END,
       b.created_at
FROM bookings b
WHERE b.code LIKE 'V%' AND b.source = 'web'
  AND b.status IN ('completed', 'confirmed', 'no_show', 'payment_review');

SET session_replication_role = origin;

-- 6. Estadísticas al día para el planificador (como hace solo el autovacuum de Supabase)
ANALYZE users; ANALYZE venues; ANALYZE courts; ANALYZE court_operating_hours; ANALYZE pricing_rules;
VACUUM ANALYZE bookings;
VACUUM ANALYZE payments;

SELECT (SELECT count(*) FROM venues)   AS locales,
       (SELECT count(*) FROM courts)   AS canchas,
       (SELECT count(*) FROM users)    AS usuarios,
       (SELECT count(*) FROM bookings) AS reservas,
       (SELECT count(*) FROM payments) AS pagos,
       pg_size_pretty(pg_total_relation_size('bookings')) AS tamano_reservas;
