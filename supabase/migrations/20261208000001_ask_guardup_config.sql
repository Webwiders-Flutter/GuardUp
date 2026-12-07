-- Migration: Gemini API key and model for Ask GuardUp, set from Admin Settings.
-- See documentation/ask_guardup.md.
--
-- The key must not live in public.admin_settings: anyone can read that table,
-- even before signing in. It is stored in Supabase Vault. Admins can set, replace
-- and remove it but never read it back; only the service role (the ask-guardup
-- Edge Function) can.

CREATE TABLE IF NOT EXISTS public.assistant_settings (
  singleton boolean PRIMARY KEY DEFAULT true CHECK (singleton),
  model text NOT NULL DEFAULT 'gemini-3.5-flash-lite' CHECK (model ~ '^[a-z0-9.\-]+$'),
  updated_at timestamptz NOT NULL DEFAULT now()
);
-- No policies: only the functions below and the service role touch this table.
ALTER TABLE public.assistant_settings ENABLE ROW LEVEL SECURITY;
INSERT INTO public.assistant_settings (singleton) VALUES (true) ON CONFLICT DO NOTHING;

CREATE OR REPLACE FUNCTION public.get_assistant_config()
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_key text;
BEGIN
  IF NOT COALESCE(public.is_admin(), false) THEN
    RAISE EXCEPTION 'Admin access required' USING ERRCODE = '42501';
  END IF;

  SELECT decrypted_secret INTO v_key
  FROM vault.decrypted_secrets WHERE name = 'gemini_api_key';

  RETURN (
    SELECT jsonb_build_object(
      'has_api_key', v_key IS NOT NULL,
      'api_key_hint', right(v_key, 4),
      'model', s.model
    )
    FROM public.assistant_settings s
  );
END;
$$;

-- A NULL or blank argument keeps the current value.
CREATE OR REPLACE FUNCTION public.save_assistant_config(
  p_api_key text DEFAULT NULL,
  p_model text DEFAULT NULL
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_key text := NULLIF(btrim(COALESCE(p_api_key, '')), '');
  v_model text := NULLIF(btrim(COALESCE(p_model, '')), '');
  v_secret_id uuid;
BEGIN
  IF NOT COALESCE(public.is_admin(), false) THEN
    RAISE EXCEPTION 'Admin access required' USING ERRCODE = '42501';
  END IF;

  IF v_model IS NOT NULL THEN
    IF v_model !~ '^[a-z0-9.\-]+$' THEN
      RAISE EXCEPTION 'Model names use lowercase letters, numbers, dots and dashes'
        USING ERRCODE = '22023';
    END IF;
    UPDATE public.assistant_settings SET model = v_model, updated_at = now() WHERE singleton;
  END IF;

  IF v_key IS NOT NULL THEN
    SELECT id INTO v_secret_id FROM vault.secrets WHERE name = 'gemini_api_key';
    IF v_secret_id IS NULL THEN
      PERFORM vault.create_secret(v_key, 'gemini_api_key', 'Gemini API key for Ask GuardUp');
    ELSE
      PERFORM vault.update_secret(v_secret_id, v_key);
    END IF;
  END IF;

  RETURN public.get_assistant_config();
END;
$$;

CREATE OR REPLACE FUNCTION public.remove_assistant_api_key()
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  IF NOT COALESCE(public.is_admin(), false) THEN
    RAISE EXCEPTION 'Admin access required' USING ERRCODE = '42501';
  END IF;
  DELETE FROM vault.secrets WHERE name = 'gemini_api_key';
  RETURN public.get_assistant_config();
END;
$$;

-- Service role only: returns the decrypted key.
CREATE OR REPLACE FUNCTION public.read_assistant_secret()
RETURNS jsonb
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT jsonb_build_object('api_key', v.decrypted_secret, 'model', s.model)
  FROM vault.decrypted_secrets v, public.assistant_settings s
  WHERE v.name = 'gemini_api_key';
$$;

REVOKE ALL ON FUNCTION public.get_assistant_config() FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.save_assistant_config(text, text) FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.remove_assistant_api_key() FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.read_assistant_secret() FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.get_assistant_config() TO authenticated;
GRANT EXECUTE ON FUNCTION public.save_assistant_config(text, text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.remove_assistant_api_key() TO authenticated;
GRANT EXECUTE ON FUNCTION public.read_assistant_secret() TO service_role;
