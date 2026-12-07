-- =====================================================================
--  ReservaYa Ayacucho - 014_directorio.sql
--  Directorio de canchas de Huamanga (RF16, HU13, spec 019, ADR-018).
--
--  Un local publicado puede estar:
--    - con reservas (como hasta ahora), o
--    - en el directorio: aparece en el mapa con su ubicación y "Cómo
--      llegar", pero NO recibe reservas, porque su dueño todavía no usa
--      ReservaYa.
--  La base de datos impide reservar en el directorio (disparador en
--  bookings), sin importar desde dónde llegue el pedido.
--
--  Los datos del directorio los toma el equipo en la cancha o salen de
--  OpenStreetMap o de la página pública del local. No se copian de Google
--  Maps ni de Waze (RC11).
--
--  Los locales que ya existen siguen con reservas (valor por defecto).
--  Ejecutar en Supabase > SQL Editor DESPUÉS de 013. Se puede ejecutar
--  más de una vez.
-- =====================================================================

-- ---------------------------------------------------------------------
-- 1. ¿El local recibe reservas?  true = sí (por defecto) · false = directorio
-- ---------------------------------------------------------------------
ALTER TABLE venues ADD COLUMN IF NOT EXISTS accepts_bookings boolean NOT NULL DEFAULT true;
COMMENT ON COLUMN venues.accepts_bookings IS
  'false = local del directorio: se ve en el mapa pero no recibe reservas (spec 019)';

-- ---------------------------------------------------------------------
-- 2. La garantía: ninguna reserva entra en un local del directorio,
--    ni desde la web del jugador (fn_reservar) ni desde la agenda del
--    dueño (fn_reserva_manual).
-- ---------------------------------------------------------------------
CREATE OR REPLACE FUNCTION fn_bookings_local_con_reservas()
RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
BEGIN
  IF EXISTS (SELECT 1 FROM courts c JOIN venues v ON v.id = c.venue_id
             WHERE c.id = NEW.court_id AND NOT v.accepts_bookings) THEN
    RAISE EXCEPTION 'LOCAL_SIN_RESERVAS' USING ERRCODE = 'P0001';
  END IF;
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_bookings_local_con_reservas ON bookings;
CREATE TRIGGER trg_bookings_local_con_reservas
BEFORE INSERT OR UPDATE OF court_id ON bookings
FOR EACH ROW EXECUTE FUNCTION fn_bookings_local_con_reservas();

-- ¿Tiene el local al menos una cancha activa con precio vigente?
CREATE OR REPLACE FUNCTION fn_local_con_precio(p_local uuid)
RETURNS boolean
LANGUAGE sql STABLE
SET search_path = public, pg_temp
AS $$
  SELECT EXISTS (
    SELECT 1 FROM courts c JOIN pricing_rules p ON p.court_id = c.id
    WHERE c.venue_id = p_local AND c.status = 'active' AND p.is_active
      AND (p.valid_to IS NULL OR p.valid_to >= fn_hoy_lima()));
$$;
REVOKE EXECUTE ON FUNCTION fn_local_con_precio(uuid) FROM PUBLIC, anon, authenticated;

-- ---------------------------------------------------------------------
-- 3. Grilla: el directorio no tiene turnos (misma función de 007)
-- ---------------------------------------------------------------------
CREATE OR REPLACE FUNCTION fn_disponibilidad_local(p_local_id uuid, p_fecha date)
RETURNS TABLE (
  cancha_id uuid,
  inicio    timestamptz,
  fin       timestamptz,
  estado    text,
  precio    numeric,
  pico      boolean
)
LANGUAGE sql STABLE SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
  SELECT
    c.id,
    a.slot_start,
    a.slot_end,
    CASE
      WHEN a.slot_start <= now() THEN 'pasado'
      WHEN EXISTS (
        SELECT 1 FROM court_blackouts bl
        WHERE bl.court_id = c.id
          AND tstzrange(bl.starts_at, bl.ends_at, '[)') && tstzrange(a.slot_start, a.slot_end, '[)')
      ) THEN 'cerrado'
      WHEN EXISTS (
        SELECT 1 FROM bookings b
        WHERE b.court_id = c.id
          AND b.status NOT IN ('cancelled', 'expired')       -- usa el indice del EXCLUDE
          AND b.period && tstzrange(a.slot_start, a.slot_end, '[)')
          AND NOT (b.status = 'pending_payment' AND b.hold_expires_at <= now())  -- apartado vencido = libre
      ) THEN 'ocupado'
      ELSE 'libre'
    END,
    a.price_per_hour,
    a.is_peak
  FROM venues v
  JOIN courts c ON c.venue_id = v.id AND c.status = 'active'
  CROSS JOIN LATERAL fn_court_availability(c.id, p_fecha) a
  WHERE v.id = p_local_id
    AND v.status = 'approved'
    AND v.accepts_bookings          -- el directorio no tiene turnos
    AND p_fecha BETWEEN fn_hoy_lima() AND fn_hoy_lima() + 30
  ORDER BY c.sort_order, c.name, a.slot_start;
$$;
REVOKE EXECUTE ON FUNCTION fn_disponibilidad_local(uuid, date) FROM PUBLIC;
GRANT  EXECUTE ON FUNCTION fn_disponibilidad_local(uuid, date) TO anon, authenticated;

-- ---------------------------------------------------------------------
-- 4. Catálogo del mapa: cada local dice si recibe reservas (misma de 012)
-- ---------------------------------------------------------------------
DROP FUNCTION IF EXISTS fn_catalogo_canchas();
CREATE OR REPLACE FUNCTION fn_catalogo_canchas()
RETURNS TABLE (
  id            uuid,
  slug          varchar,
  nombre        varchar,
  distrito      varchar,
  direccion     varchar,
  referencia    varchar,
  lat           numeric,
  lng           numeric,
  deportes      text[],
  techada       boolean,
  precio_desde  numeric,
  telefono      varchar,
  rating        numeric,
  total_resenas integer,
  servicios     text[],
  reservas      boolean
)
LANGUAGE sql STABLE SECURITY INVOKER
SET search_path = public, pg_temp
AS $$
  SELECT v.id, v.slug, v.name, d.name, v.address, v.address_reference, v.lat, v.lng,
         COALESCE(ARRAY(SELECT DISTINCT c.sport::text FROM courts c
                        WHERE c.venue_id = v.id AND c.status = 'active' ORDER BY 1), '{}'),
         COALESCE((SELECT bool_or(c.is_covered) FROM courts c
                   WHERE c.venue_id = v.id AND c.status = 'active'), false),
         (SELECT min(p.price_per_hour)
            FROM pricing_rules p JOIN courts c ON c.id = p.court_id
           WHERE c.venue_id = v.id AND c.status = 'active' AND p.is_active
             AND (p.valid_to IS NULL OR p.valid_to >= current_date)),
         -- En el directorio no se publica el celular del local: su dueño no lo autorizó (RC11)
         CASE WHEN v.accepts_bookings THEN v.whatsapp_phone END, v.rating_avg, v.rating_count,
         fn_servicios_local(v.id),
         v.accepts_bookings
  FROM venues v
  JOIN districts d ON d.id = v.district_id AND d.is_active
  WHERE v.status = 'approved' AND v.lat IS NOT NULL AND v.lng IS NOT NULL
  ORDER BY v.name;
$$;
REVOKE EXECUTE ON FUNCTION fn_catalogo_canchas() FROM PUBLIC;
GRANT  EXECUTE ON FUNCTION fn_catalogo_canchas() TO anon, authenticated, service_role;

-- ---------------------------------------------------------------------
-- 5. Ficha pública: también dice si recibe reservas (misma de 012)
-- ---------------------------------------------------------------------
CREATE OR REPLACE FUNCTION fn_local_publico(p_slug text)
RETURNS jsonb
LANGUAGE sql STABLE SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
  SELECT jsonb_build_object(
           'id',                v.id,
           'slug',              v.slug,
           'nombre',            v.name,
           'distrito',          d.name,
           'direccion',         v.address,
           'referencia',        v.address_reference,
           'lat',               v.lat,
           'lng',               v.lng,
           'telefono',          CASE WHEN v.accepts_bookings THEN v.whatsapp_phone END, -- directorio: sin celular (RC11)
           'adelanto_pct',      v.deposit_percent,
           'minutos_apartado',  v.hold_minutes,
           'horas_cancelacion', v.cancellation_hours,
           'servicios',         to_jsonb(fn_servicios_local(v.id)),
           'reservas',          v.accepts_bookings,
           'canchas', COALESCE((
             SELECT jsonb_agg(jsonb_build_object(
                      'id',           c.id,
                      'nombre',       c.name,
                      'deporte',      c.sport,
                      'techada',      c.is_covered,
                      'minutos_turno', c.slot_minutes,
                      'min_minutos',  c.min_booking_minutes,
                      'max_minutos',  c.max_booking_minutes,
                      'precio_desde', (SELECT min(r.price_per_hour + r.lighting_surcharge)
                                       FROM pricing_rules r
                                       WHERE r.court_id = c.id AND r.is_active
                                         AND (r.valid_to IS NULL OR r.valid_to >= fn_hoy_lima())))
                    ORDER BY c.sort_order, c.name)
             FROM courts c
             WHERE c.venue_id = v.id AND c.status = 'active'), '[]'::jsonb))
  FROM venues v
  JOIN districts d ON d.id = v.district_id
  WHERE v.slug = p_slug
    AND v.status = 'approved';
$$;
REVOKE EXECUTE ON FUNCTION fn_local_publico(text) FROM PUBLIC;
GRANT  EXECUTE ON FUNCTION fn_local_publico(text) TO anon, authenticated;

-- ---------------------------------------------------------------------
-- 6. Locales del panel (Yape y Plin, agenda, configuración).
--    Misma de 011, con el dato "reservas".
-- ---------------------------------------------------------------------
DROP FUNCTION IF EXISTS fn_mis_locales_pago();
CREATE OR REPLACE FUNCTION fn_mis_locales_pago()
RETURNS TABLE (id uuid, nombre varchar, estado venue_status, yape varchar, plin varchar, titular varchar, adelanto_pct smallint,
               reservas boolean)
LANGUAGE sql STABLE SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
  SELECT v.id, v.name, v.status, v.yape_phone, v.plin_phone, v.payment_holder_name, v.deposit_percent,
         v.accepts_bookings
  FROM venues v
  JOIN users u ON u.id = fn_usuario_actual() AND u.status = 'active'
  WHERE (u.role = 'owner' AND v.owner_id = u.id AND v.status IN ('approved', 'pending_review', 'suspended'))
     -- El admin no ve aquí los locales del directorio: si no, su panel se llenaría
     -- con todas las canchas de Huamanga. El dueño asignado sí los ve, para configurarlos.
     OR (u.role = 'admin' AND v.status IN ('approved', 'suspended') AND v.accepts_bookings)
  ORDER BY v.name;
$$;
REVOKE EXECUTE ON FUNCTION fn_mis_locales_pago() FROM PUBLIC, anon;
GRANT  EXECUTE ON FUNCTION fn_mis_locales_pago() TO authenticated;

-- ---------------------------------------------------------------------
-- 7. Locales publicados del admin: si están en el directorio y si ya
--    tienen precio y Yape para activar sus reservas (misma de 012)
-- ---------------------------------------------------------------------
DROP FUNCTION IF EXISTS fn_locales_admin();
CREATE OR REPLACE FUNCTION fn_locales_admin()
RETURNS TABLE (
  id               uuid,
  nombre           varchar,
  slug             varchar,
  distrito         varchar,
  estado           venue_status,
  motivo           text,
  sin_dueno        boolean,
  dueno_nombre     varchar,
  dueno_correo     varchar,
  canchas          integer,
  reservas_futuras integer,
  dueno_telefono   varchar,
  whatsapp         varchar,
  reservas         boolean,
  con_precio       boolean,
  con_yape         boolean
)
LANGUAGE plpgsql STABLE SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
BEGIN
  IF NOT fn_es_admin() THEN
    RAISE EXCEPTION 'SOLO_ADMIN' USING ERRCODE = 'P0001';
  END IF;
  RETURN QUERY
    SELECT v.id, v.name, v.slug, d.name, v.status,
           CASE WHEN v.status = 'suspended' THEN v.rejection_reason END,
           (u.role = 'admin'),
           CASE WHEN u.role = 'admin' THEN NULL ELSE u.full_name END,
           CASE WHEN u.role = 'admin' THEN NULL ELSE u.email END,
           (SELECT count(*)::int FROM courts c WHERE c.venue_id = v.id AND c.status = 'active'),
           (SELECT coalesce(sum(fn_reservas_futuras_cancha(c.id)), 0)::int
              FROM courts c WHERE c.venue_id = v.id AND c.status = 'active'),
           CASE WHEN u.role = 'admin' THEN NULL ELSE u.phone END,
           v.whatsapp_phone,
           v.accepts_bookings,
           fn_local_con_precio(v.id),
           (v.yape_phone IS NOT NULL OR v.plin_phone IS NOT NULL)
    FROM venues v
    JOIN districts d ON d.id = v.district_id
    JOIN users u ON u.id = v.owner_id
    WHERE v.status IN ('approved', 'suspended')
    ORDER BY v.status DESC, v.accepts_bookings DESC, v.name;
END;
$$;
REVOKE EXECUTE ON FUNCTION fn_locales_admin() FROM PUBLIC, anon;
GRANT  EXECUTE ON FUNCTION fn_locales_admin() TO authenticated;

-- ---------------------------------------------------------------------
-- 8. Registrar un local en el directorio (solo admin).
--    Usa las mismas reglas que fn_proponer_local (nombre, Huamanga,
--    distrito activo, duplicados por nombre o a menos de ~25 m) y lo
--    publica al instante, sin teléfono ni precio.
-- ---------------------------------------------------------------------
DROP FUNCTION IF EXISTS fn_registrar_directorio(text, text, numeric, numeric, text, text, text[], boolean);
CREATE OR REPLACE FUNCTION fn_registrar_directorio(
  p_nombre     text,
  p_distrito   text,
  p_lat        numeric,
  p_lng        numeric,
  p_direccion  text    DEFAULT NULL,
  p_referencia text    DEFAULT NULL,
  p_deportes   text[]  DEFAULT ARRAY['futbol'],
  p_techada    boolean DEFAULT false
)
RETURNS jsonb
LANGUAGE plpgsql VOLATILE SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
DECLARE
  v_nuevo jsonb;
  v_id    uuid;
BEGIN
  IF NOT fn_es_admin() THEN
    RAISE EXCEPTION 'SOLO_ADMIN' USING ERRCODE = 'P0001';
  END IF;

  v_nuevo := fn_proponer_local(p_nombre, p_distrito, p_lat, p_lng, p_direccion, p_referencia,
                               p_deportes, p_techada, NULL, NULL);
  v_id := (v_nuevo->>'id')::uuid;

  UPDATE venues
  SET status = 'approved', accepts_bookings = false,
      reviewed_by = fn_usuario_actual(), reviewed_at = now()
  WHERE id = v_id;

  PERFORM fn_auditar('venue', v_id::text, 'directory_add', jsonb_build_object('nombre', p_nombre));
  RETURN v_nuevo || jsonb_build_object('estado', 'approved', 'reservas', false);
END;
$$;
REVOKE EXECUTE ON FUNCTION fn_registrar_directorio(text, text, numeric, numeric, text, text, text[], boolean) FROM PUBLIC, anon;
GRANT  EXECUTE ON FUNCTION fn_registrar_directorio(text, text, numeric, numeric, text, text, text[], boolean) TO authenticated;

-- ---------------------------------------------------------------------
-- 9. Activar las reservas de un local o pasarlo al directorio (solo admin)
--    Activar: necesita al menos una cancha con precio y el Yape o Plin
--             del local (sin eso el jugador no sabría cuánto ni a quién pagar).
--    Pasar al directorio: no si tiene reservas futuras (quedarían sin atender).
--    Errores: SOLO_ADMIN, LOCAL_NO_ENCONTRADO, LOCAL_SIN_CAMBIO,
--             FALTAN_PRECIOS, FALTA_YAPE, TIENE_RESERVAS_FUTURAS
-- ---------------------------------------------------------------------
DROP FUNCTION IF EXISTS fn_reservas_local(uuid, boolean);
CREATE OR REPLACE FUNCTION fn_reservas_local(p_local uuid, p_activar boolean)
RETURNS jsonb
LANGUAGE plpgsql VOLATILE SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
DECLARE
  v_local   venues%ROWTYPE;
  v_futuras int;
BEGIN
  IF NOT fn_es_admin() THEN
    RAISE EXCEPTION 'SOLO_ADMIN' USING ERRCODE = 'P0001';
  END IF;
  SELECT * INTO v_local FROM venues WHERE id = p_local FOR UPDATE;
  IF NOT FOUND OR v_local.status NOT IN ('approved', 'suspended') THEN
    RAISE EXCEPTION 'LOCAL_NO_ENCONTRADO' USING ERRCODE = 'P0001';
  END IF;
  IF p_activar IS NULL OR v_local.accepts_bookings = p_activar THEN
    RAISE EXCEPTION 'LOCAL_SIN_CAMBIO' USING ERRCODE = 'P0001';
  END IF;

  IF p_activar THEN
    IF NOT fn_local_con_precio(p_local) THEN
      RAISE EXCEPTION 'FALTAN_PRECIOS' USING ERRCODE = 'P0001';
    END IF;
    IF v_local.yape_phone IS NULL AND v_local.plin_phone IS NULL THEN
      RAISE EXCEPTION 'FALTA_YAPE' USING ERRCODE = 'P0001';
    END IF;
  ELSE
    SELECT coalesce(sum(fn_reservas_futuras_cancha(c.id)), 0)::int INTO v_futuras
    FROM courts c WHERE c.venue_id = p_local;
    IF v_futuras > 0 THEN
      RAISE EXCEPTION 'TIENE_RESERVAS_FUTURAS' USING ERRCODE = 'P0001';
    END IF;
  END IF;

  UPDATE venues SET accepts_bookings = p_activar, updated_at = now() WHERE id = p_local;
  PERFORM fn_auditar('venue', p_local::text,
    CASE WHEN p_activar THEN 'enable_bookings' ELSE 'directory_only' END, NULL);
  RETURN jsonb_build_object('id', p_local, 'slug', v_local.slug, 'reservas', p_activar);
END;
$$;
REVOKE EXECUTE ON FUNCTION fn_reservas_local(uuid, boolean) FROM PUBLIC, anon;
GRANT  EXECUTE ON FUNCTION fn_reservas_local(uuid, boolean) TO authenticated;

-- Que la API (PostgREST) vea las funciones nuevas
NOTIFY pgrst, 'reload schema';
