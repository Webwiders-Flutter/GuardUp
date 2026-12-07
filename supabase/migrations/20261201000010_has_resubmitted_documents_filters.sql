-- ==============================================================================
-- MIGRATION: Computed-column filters for resubmitted / resubmit-rejected docs
--
-- Lets PostgREST filter `public.users` and `public.bodyguards` directly via
-- `?has_resubmitted_documents=eq.true` without duplicating parent rows or
-- breaking pagination counts.
-- ==============================================================================

CREATE OR REPLACE FUNCTION public.has_resubmitted_documents(u public.users)
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT EXISTS (
    SELECT 1
    FROM public.user_documents d
    WHERE d.user_id = u.id
      AND d.status IN ('RESUBMITTED', 'RESUBMIT_REJECTED')
  );
$$;

CREATE OR REPLACE FUNCTION public.has_resubmitted_documents(b public.bodyguards)
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT EXISTS (
    SELECT 1
    FROM public.user_documents d
    WHERE d.bodyguard_id = b.id
      AND d.status IN ('RESUBMITTED', 'RESUBMIT_REJECTED')
  );
$$;

GRANT EXECUTE ON FUNCTION public.has_resubmitted_documents(public.users) TO authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.has_resubmitted_documents(public.bodyguards) TO authenticated, service_role;

NOTIFY pgrst, 'reload schema';
