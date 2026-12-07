-- ==============================================================================
-- MIGRATION: Distance ordering for customer bodyguard listings
--
-- 1. Drops `bodyguards.latest_lat` / `latest_lng` (20261201000003): unused. A
--    bodyguard's position for listings is the service area
--    (`bodyguards.latitude` / `longitude`, set with the address).
--
-- 2. Adds the computed field `distance_km(public.bodyguards)`: kilometres from
--    the bodyguard's service area to the caller's search point.
--
--    PostgREST computed fields cannot take arguments, so the point travels in
--    the request header `x-search-origin: <lat>,<lng>` (read from
--    `request.headers`). This keeps filters, embeds, ordering and the exact
--    count in one request:
--
--      GET /bodyguards?select=*,…&order=is_featured.desc,rating.desc,
--          distance_km.asc.nullslast        (header x-search-origin: 28.6,77.2)
--
--    NULL when the header is missing / invalid or the bodyguard has no
--    coordinates (sorted last with `nullslast`).
-- ==============================================================================

-- 1. ---------------------------------------------------------------------------
ALTER TABLE public.bodyguards
  DROP COLUMN IF EXISTS latest_lat,
  DROP COLUMN IF EXISTS latest_lng;

-- 2. ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.distance_km(public.bodyguards)
RETURNS DOUBLE PRECISION
LANGUAGE plpgsql
STABLE
SECURITY INVOKER
SET search_path = public
AS $$
DECLARE
  v_origin TEXT;
  v_parts TEXT[];
  v_lat DOUBLE PRECISION;
  v_lng DOUBLE PRECISION;
BEGIN
  IF $1.latitude IS NULL OR $1.longitude IS NULL THEN
    RETURN NULL;
  END IF;

  v_origin := NULLIF(
    current_setting('request.headers', true)::json ->> 'x-search-origin',
    ''
  );
  IF v_origin IS NULL
     OR v_origin !~ '^\s*-?\d+(\.\d+)?\s*,\s*-?\d+(\.\d+)?\s*$' THEN
    RETURN NULL;
  END IF;

  v_parts := string_to_array(v_origin, ',');
  v_lat := trim(v_parts[1])::DOUBLE PRECISION;
  v_lng := trim(v_parts[2])::DOUBLE PRECISION;
  IF v_lat NOT BETWEEN -90 AND 90 OR v_lng NOT BETWEEN -180 AND 180 THEN
    RETURN NULL;
  END IF;

  -- Haversine, mean Earth radius 6371 km.
  RETURN 2 * 6371 * asin(sqrt(
    power(sin(radians($1.latitude::DOUBLE PRECISION - v_lat) / 2), 2)
    + cos(radians(v_lat))
      * cos(radians($1.latitude::DOUBLE PRECISION))
      * power(sin(radians($1.longitude::DOUBLE PRECISION - v_lng) / 2), 2)
  ));
END;
$$;

COMMENT ON FUNCTION public.distance_km(public.bodyguards) IS
  'Computed field: km from the bodyguard service area to the x-search-origin request header (lat,lng). NULL without either.';

REVOKE ALL ON FUNCTION public.distance_km(public.bodyguards) FROM public, anon;
GRANT EXECUTE ON FUNCTION public.distance_km(public.bodyguards) TO authenticated, service_role;

NOTIFY pgrst, 'reload schema';
