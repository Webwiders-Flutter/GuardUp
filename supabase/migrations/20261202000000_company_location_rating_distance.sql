-- ==============================================================================
-- MIGRATION: Company address, coordinates, rating, and distance_km computed field
--
-- Mirrors public.bodyguards so company listings can display address and sort
-- by featured -> rating -> distance_km -> created_at -> id using the same
-- `x-search-origin: <lat>,<lng>` request header.
-- ==============================================================================

-- 1. Columns on public.companies -----------------------------------------------
ALTER TABLE public.companies
  ADD COLUMN IF NOT EXISTS address TEXT,
  ADD COLUMN IF NOT EXISTS latitude DOUBLE PRECISION,
  ADD COLUMN IF NOT EXISTS longitude DOUBLE PRECISION,
  ADD COLUMN IF NOT EXISTS rating DOUBLE PRECISION NOT NULL DEFAULT 0;

COMMENT ON COLUMN public.companies.address IS
  'Formatted office / service-area address selected by the company.';
COMMENT ON COLUMN public.companies.latitude IS
  'Latitude of the company address / service area.';
COMMENT ON COLUMN public.companies.longitude IS
  'Longitude of the company address / service area.';
COMMENT ON COLUMN public.companies.rating IS
  'Cached average customer rating (0-5) for the company.';

-- 2. Computed field: distance_km(public.companies) -----------------------------
CREATE OR REPLACE FUNCTION public.distance_km(public.companies)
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

COMMENT ON FUNCTION public.distance_km(public.companies) IS
  'Computed field: km from the company address to the x-search-origin request header (lat,lng). NULL without either.';

REVOKE ALL ON FUNCTION public.distance_km(public.companies) FROM public, anon;
GRANT EXECUTE ON FUNCTION public.distance_km(public.companies) TO authenticated, service_role;

NOTIFY pgrst, 'reload schema';
