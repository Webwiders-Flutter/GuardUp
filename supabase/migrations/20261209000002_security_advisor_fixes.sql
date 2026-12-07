-- Security Advisor fixes and related access holes.
-- See documentation/database_security.md.

-- ---------------------------------------------------------------------------
-- 1. Trigger functions are not part of the API. Triggers keep firing: Postgres
--    checks EXECUTE only when a trigger is created.
-- ---------------------------------------------------------------------------

REVOKE EXECUTE ON FUNCTION
  public.enforce_bodyguard_review_rules(),
  public.enforce_user_document_review(),
  public.enforce_user_review_rules(),
  public.handle_bodyguard_lifecycle_events(),
  public.handle_booking_confirmed_conflicts(),
  public.handle_booking_notifications(),
  public.handle_new_user(),
  public.handle_notification_inserted(),
  public.handle_promotion_notifications(),
  public.handle_user_lifecycle_events(),
  public.notify_admins_on_document_resubmitted(),
  public.notify_company_on_bodyguard_deleted(),
  public.notify_user_on_document_resubmit_approved(),
  public.pending_user_on_document_resubmitted(),
  public.preserve_deleted_user_on_auth_delete(),
  public.push_user_identity_to_bodyguard(),
  public.reject_user_on_document_rejected(),
  public.sync_bodyguard_identity()
FROM PUBLIC, anon, authenticated;

-- ---------------------------------------------------------------------------
-- 2. Scheduled jobs (pg_cron runs them as their owner)
-- ---------------------------------------------------------------------------

REVOKE EXECUTE ON FUNCTION
  public.notify_expiring_and_expired_documents(),
  public.process_pending_booking_expiries()
FROM PUBLIC, anon, authenticated;

-- ---------------------------------------------------------------------------
-- 3. Admin panel filters: signed-in users only
-- ---------------------------------------------------------------------------

REVOKE EXECUTE ON FUNCTION
  public.has_resubmitted_documents(public.users),
  public.has_resubmitted_documents(public.bodyguards)
FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION
  public.has_resubmitted_documents(public.users),
  public.has_resubmitted_documents(public.bodyguards)
TO authenticated, service_role;

-- ---------------------------------------------------------------------------
-- 4. Fixed search_path
-- ---------------------------------------------------------------------------

ALTER FUNCTION public.handle_legal_content_updated_at() SET search_path = public;
ALTER FUNCTION public.handle_membership_plans_updated_at() SET search_path = public;
ALTER FUNCTION public.handle_notification_read_at() SET search_path = public;
ALTER FUNCTION public.handle_updated_at() SET search_path = public;
ALTER FUNCTION public.normalize_language_code(text) SET search_path = public;
ALTER FUNCTION public.set_document_types_display_order() SET search_path = public;
ALTER FUNCTION public.set_services_display_order() SET search_path = public;
ALTER FUNCTION public.slot_covers_range(boolean, text, text, time, time) SET search_path = public;
ALTER FUNCTION public.slot_covers_time(boolean, text, text, time) SET search_path = public;

-- ---------------------------------------------------------------------------
-- 5. Conflicting bookings: only for the provider of the booking or an admin.
--    Other callers get no rows.
-- ---------------------------------------------------------------------------

CREATE OR REPLACE FUNCTION public.get_conflicting_pending_bookings(
  p_booking_id uuid
)
RETURNS SETOF public.bookings
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT DISTINCT ob.*
  FROM public.bookings ob
  WHERE ob.id <> p_booking_id
    AND ob.status = 'PENDING'::public.booking_status
    AND EXISTS (
      SELECT 1
      FROM public.bookings src
      WHERE src.id = p_booking_id
        AND (
          public.is_admin()
          OR EXISTS (
            SELECT 1 FROM public.bodyguards b
            WHERE b.user_id = auth.uid() AND b.id = ANY (src.bodyguard_ids)
          )
          OR EXISTS (
            SELECT 1 FROM public.companies c
            WHERE c.user_id = auth.uid()
              AND (
                c.id = src.company_id
                OR EXISTS (
                  SELECT 1 FROM public.bodyguards b
                  WHERE b.company_id = c.id AND b.id = ANY (src.bodyguard_ids)
                )
              )
          )
        )
    )
    AND EXISTS (
      SELECT 1
      FROM public.booking_slots ns
      JOIN public.booking_slots os ON os.bodyguard_id = ns.bodyguard_id
      WHERE ns.booking_id = p_booking_id
        AND os.booking_id = ob.id
        AND ns.bodyguard_id IS NOT NULL
        AND os.start_date <= ns.end_date
        AND os.end_date >= ns.start_date
        AND os.start_time < ns.end_time
        AND os.end_time > ns.start_time
    )
  ORDER BY ob.created_at DESC;
$$;

-- ---------------------------------------------------------------------------
-- 6. Slot search: same visibility as reading public.bodyguards
-- ---------------------------------------------------------------------------

CREATE OR REPLACE FUNCTION public.bodyguards_available_for_slots(
  p_slots jsonb,
  p_exclude_expired_documents boolean DEFAULT false
)
RETURNS SETOF public.bodyguards
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT g.*
  FROM public.bodyguards g
  WHERE
    (
      g.user_id = auth.uid()
      OR (g.company_id IS NOT NULL AND g.company_id = public.my_company_id())
      OR public.is_admin()
      OR public.is_bodyguard_listed(g.id)
    )
    AND (
      NOT COALESCE(p_exclude_expired_documents, false)
      OR NOT EXISTS (
        SELECT 1
        FROM public.user_documents d
        WHERE (
            d.bodyguard_id = g.id
            OR (g.user_id IS NOT NULL AND d.user_id = g.user_id)
          )
          AND d.is_lifetime = false
          AND d.valid_till IS NOT NULL
          AND d.valid_till < CURRENT_DATE
      )
    )
    AND NOT EXISTS (
      SELECT 1
      FROM jsonb_to_recordset(COALESCE(p_slots, '[]'::jsonb))
        AS s(date date, start_time time, end_time time)
      WHERE NOT EXISTS (
          SELECT 1
          FROM public.listing_availabilities(g) a
          WHERE lower(trim(a.day_of_week)) = lower(trim(to_char(s.date, 'Day')))
            AND public.slot_covers_range(
              a.is_available, a.from_time, a.to_time, s.start_time, s.end_time
            )
        )
        OR EXISTS (
          SELECT 1
          FROM public.booking_slots bs
          JOIN public.bookings b ON b.id = bs.booking_id
          WHERE b.status = 'CONFIRMED'::public.booking_status
            AND bs.bodyguard_id = g.id
            AND bs.start_date <= s.date
            AND bs.end_date >= s.date
            AND bs.start_time < s.end_time
            AND bs.end_time > s.start_time
        )
    );
$$;

-- ---------------------------------------------------------------------------
-- 7. Company documents: others see approved ones; the company and admins all
-- ---------------------------------------------------------------------------

CREATE OR REPLACE FUNCTION public.listing_documents(public.companies)
RETURNS SETOF public.user_documents
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT ud.*
  FROM public.user_documents ud
  WHERE ud.user_id = $1.user_id
    AND (
      ud.status = 'APPROVED'
      OR $1.user_id = auth.uid()
      OR public.is_admin()
    );
$$;

-- ---------------------------------------------------------------------------
-- 8. documents bucket: no listing by others. Public file links still work,
--    and uploads (upsert) only need to read the uploader's own folder.
--    Avatars stay readable through "Avatars are public".
-- ---------------------------------------------------------------------------

DROP POLICY IF EXISTS "Documents and avatars are readable" ON storage.objects;
DROP POLICY IF EXISTS "Owner or admin can read documents" ON storage.objects;

CREATE POLICY "Owner or admin can read documents"
  ON storage.objects FOR SELECT TO authenticated
  USING (
    bucket_id = 'documents'
    AND (
      (storage.foldername(name))[1] = (select auth.uid())::text
      OR (select public.is_admin())
    )
  );
