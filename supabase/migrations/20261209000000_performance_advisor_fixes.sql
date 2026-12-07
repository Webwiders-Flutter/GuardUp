-- Performance Advisor fixes (see documentation/database_performance.md).
-- Access rules do not change; only how Postgres evaluates them.
--   * auth.uid(), is_admin(), my_company_id() are wrapped in (select ...) so
--     they run once per query instead of once per row.
--   * One permissive policy per table, role and action.
--   * Index for the bookings.cancelled_by foreign key.

CREATE INDEX IF NOT EXISTS idx_bookings_cancelled_by
  ON public.bookings (cancelled_by);

-- ---------------------------------------------------------------------------
-- Policies that only need the (select ...) wrapper
-- ---------------------------------------------------------------------------

-- users
ALTER POLICY "Users can view their own profile or admin can view all" ON public.users
  USING ((select auth.uid()) = id OR (select public.is_admin()));
ALTER POLICY "Users can update own profile or admin can update any" ON public.users
  USING ((select auth.uid()) = id OR (select public.is_admin()))
  WITH CHECK ((select auth.uid()) = id OR (select public.is_admin()));

-- user_devices
ALTER POLICY "Users and admins can view devices" ON public.user_devices
  USING ((select auth.uid()) = user_id OR (select public.is_admin()));
ALTER POLICY "Users and admins can insert devices" ON public.user_devices
  WITH CHECK ((select auth.uid()) = user_id OR (select public.is_admin()));
ALTER POLICY "Users and admins can update devices" ON public.user_devices
  USING ((select auth.uid()) = user_id OR (select public.is_admin()))
  WITH CHECK ((select auth.uid()) = user_id OR (select public.is_admin()));
ALTER POLICY "Users and admins can delete devices" ON public.user_devices
  USING ((select auth.uid()) = user_id OR (select public.is_admin()));

-- notifications
ALTER POLICY "Users and admins can view notifications" ON public.notifications
  USING ((select auth.uid()) = user_id OR (select public.is_admin()));
ALTER POLICY "Users and admins can update notifications" ON public.notifications
  USING ((select auth.uid()) = user_id OR (select public.is_admin()))
  WITH CHECK ((select auth.uid()) = user_id OR (select public.is_admin()));
ALTER POLICY "Users and admins can delete notifications" ON public.notifications
  USING ((select auth.uid()) = user_id OR (select public.is_admin()));

-- saved
ALTER POLICY "Customers can view own saved items" ON public.saved
  USING (customer_id = (select auth.uid()) OR (select public.is_admin()));
ALTER POLICY "Customers can insert own saved items" ON public.saved
  WITH CHECK (customer_id = (select auth.uid()) OR (select public.is_admin()));
ALTER POLICY "Customers can update own saved items" ON public.saved
  USING (customer_id = (select auth.uid()) OR (select public.is_admin()))
  WITH CHECK (customer_id = (select auth.uid()) OR (select public.is_admin()));
ALTER POLICY "Customers can delete own saved items" ON public.saved
  USING (customer_id = (select auth.uid()) OR (select public.is_admin()));

-- companies
ALTER POLICY "Companies are readable by owner, admins, or when active" ON public.companies
  USING (
    user_id = (select auth.uid())
    OR (select public.is_admin())
    OR public.is_account_active(user_id)
  );
ALTER POLICY "Company accounts can create their company" ON public.companies
  WITH CHECK (
    (
      user_id = (select auth.uid())
      AND EXISTS (
        SELECT 1 FROM public.users u
        WHERE u.id = (select auth.uid()) AND u.role = 'COMPANY'
      )
    )
    OR (select public.is_admin())
  );
ALTER POLICY "Owner or admin can update company" ON public.companies
  USING (user_id = (select auth.uid()) OR (select public.is_admin()))
  WITH CHECK (user_id = (select auth.uid()) OR (select public.is_admin()));

-- bodyguards
ALTER POLICY "Bodyguards are readable by owner, company, admins, or when list" ON public.bodyguards
  USING (
    user_id = (select auth.uid())
    OR (company_id IS NOT NULL AND company_id = (select public.my_company_id()))
    OR (select public.is_admin())
    OR public.is_bodyguard_listed(id)
  );
ALTER POLICY "Guards and active companies can create bodyguards" ON public.bodyguards
  WITH CHECK (
    (
      user_id = (select auth.uid())
      AND company_id IS NULL
      AND EXISTS (
        SELECT 1 FROM public.users u
        WHERE u.id = (select auth.uid()) AND u.role = 'GUARD'
      )
    )
    OR (
      user_id IS NULL
      AND company_id IS NOT NULL
      AND company_id = (select public.my_company_id())
      AND public.is_account_active((select auth.uid()))
    )
    OR (select public.is_admin())
  );
ALTER POLICY "Owner, managing company or admin can update bodyguard" ON public.bodyguards
  USING (
    user_id = (select auth.uid())
    OR public.can_manage_bodyguard(id)
    OR (select public.is_admin())
  )
  WITH CHECK (
    user_id = (select auth.uid())
    OR (
      user_id IS NULL
      AND company_id IS NOT NULL
      AND company_id = (select public.my_company_id())
    )
    OR (select public.is_admin())
  );

-- bookings (insert, update)
ALTER POLICY "Customers can create own bookings" ON public.bookings
  WITH CHECK (customer_id = (select auth.uid()) OR (select public.is_admin()));
ALTER POLICY "Booking participants and admins can update bookings" ON public.bookings
  USING (
    customer_id = (select auth.uid())
    OR (select public.is_admin())
    OR EXISTS (
      SELECT 1 FROM public.bodyguards b
      WHERE b.user_id = (select auth.uid()) AND b.id = ANY (bookings.bodyguard_ids)
    )
    OR EXISTS (
      SELECT 1 FROM public.companies c
      WHERE c.user_id = (select auth.uid())
        AND (
          c.id = bookings.company_id
          OR EXISTS (
            SELECT 1 FROM public.bodyguards b
            WHERE b.company_id = c.id AND b.id = ANY (bookings.bodyguard_ids)
          )
        )
    )
  )
  WITH CHECK (
    customer_id = (select auth.uid())
    OR (select public.is_admin())
    OR EXISTS (
      SELECT 1 FROM public.bodyguards b
      WHERE b.user_id = (select auth.uid()) AND b.id = ANY (bookings.bodyguard_ids)
    )
    OR EXISTS (
      SELECT 1 FROM public.companies c
      WHERE c.user_id = (select auth.uid())
        AND (
          c.id = bookings.company_id
          OR EXISTS (
            SELECT 1 FROM public.bodyguards b
            WHERE b.company_id = c.id AND b.id = ANY (bookings.bodyguard_ids)
          )
        )
    )
  );

-- booking_slots
ALTER POLICY "Customers and admins can insert booking slots" ON public.booking_slots
  WITH CHECK (
    EXISTS (
      SELECT 1 FROM public.bookings bk
      WHERE bk.id = booking_slots.booking_id
        AND (bk.customer_id = (select auth.uid()) OR (select public.is_admin()))
    )
  );

-- ---------------------------------------------------------------------------
-- bookings (select): four policies -> one
-- ---------------------------------------------------------------------------

DROP POLICY IF EXISTS "Admins can view all bookings" ON public.bookings;
DROP POLICY IF EXISTS "Bodyguards can view assigned bookings" ON public.bookings;
DROP POLICY IF EXISTS "Companies can view their bookings" ON public.bookings;
DROP POLICY IF EXISTS "Customers can view own bookings" ON public.bookings;

CREATE POLICY "Booking participants and admins can view bookings"
  ON public.bookings FOR SELECT TO authenticated
  USING (
    customer_id = (select auth.uid())
    OR (select public.is_admin())
    OR EXISTS (
      SELECT 1 FROM public.bodyguards b
      WHERE b.user_id = (select auth.uid()) AND b.id = ANY (bookings.bodyguard_ids)
    )
    OR EXISTS (
      SELECT 1 FROM public.companies c
      WHERE c.user_id = (select auth.uid())
        AND (
          c.id = bookings.company_id
          OR EXISTS (
            SELECT 1 FROM public.bodyguards b
            WHERE b.company_id = c.id AND b.id = ANY (bookings.bodyguard_ids)
          )
        )
    )
  );

-- ---------------------------------------------------------------------------
-- user_documents
-- ---------------------------------------------------------------------------

DROP POLICY IF EXISTS "Users can view own documents or admin can view all" ON public.user_documents;
DROP POLICY IF EXISTS "Companies can view their bodyguards' documents" ON public.user_documents;
DROP POLICY IF EXISTS "Users can upload own documents" ON public.user_documents;
DROP POLICY IF EXISTS "Companies can upload their bodyguards' documents" ON public.user_documents;
DROP POLICY IF EXISTS "Users can update own documents, admin can update all" ON public.user_documents;
DROP POLICY IF EXISTS "Companies can update their bodyguards' documents" ON public.user_documents;
-- Older policy that added no access on top of the two above (name is cut at
-- Postgres' 63 character limit).
DROP POLICY IF EXISTS "Users can update own pending or rejected or admin can update al" ON public.user_documents;

CREATE POLICY "Owner, managing company or admin can view documents"
  ON public.user_documents FOR SELECT TO authenticated
  USING (
    (select auth.uid()) = user_id
    OR (select public.is_admin())
    OR public.can_manage_bodyguard(bodyguard_id)
  );

CREATE POLICY "Owner or managing company can upload documents"
  ON public.user_documents FOR INSERT TO authenticated
  WITH CHECK (
    (select auth.uid()) = user_id
    OR public.can_manage_bodyguard(bodyguard_id)
  );

CREATE POLICY "Owner, managing company or admin can update documents"
  ON public.user_documents FOR UPDATE TO authenticated
  USING (
    (select auth.uid()) = user_id
    OR (select public.is_admin())
    OR public.can_manage_bodyguard(bodyguard_id)
  )
  WITH CHECK (
    (select public.is_admin())
    OR (
      status IN ('PENDING', 'RESUBMITTED')
      AND (
        (select auth.uid()) = user_id
        OR public.can_manage_bodyguard(bodyguard_id)
      )
    )
  );

-- ---------------------------------------------------------------------------
-- user_services (public read stays as is)
-- ---------------------------------------------------------------------------

DROP POLICY IF EXISTS "Users can insert their own services" ON public.user_services;
DROP POLICY IF EXISTS "Companies can insert their bodyguards' services" ON public.user_services;
DROP POLICY IF EXISTS "Users can delete their own services" ON public.user_services;
DROP POLICY IF EXISTS "Companies can delete their bodyguards' services" ON public.user_services;

CREATE POLICY "Owner or managing company can insert services"
  ON public.user_services FOR INSERT TO authenticated
  WITH CHECK (
    (select auth.uid()) = user_id
    OR public.can_manage_bodyguard(bodyguard_id)
  );

CREATE POLICY "Owner or managing company can delete services"
  ON public.user_services FOR DELETE TO authenticated
  USING (
    (select auth.uid()) = user_id
    OR public.can_manage_bodyguard(bodyguard_id)
  );

-- ---------------------------------------------------------------------------
-- user_availabilities (public read stays as is)
-- ---------------------------------------------------------------------------

DROP POLICY IF EXISTS "Users can manage their own availability" ON public.user_availabilities;
DROP POLICY IF EXISTS "Companies can manage their bodyguards' availability" ON public.user_availabilities;

CREATE POLICY "Owner or managing company can insert availability"
  ON public.user_availabilities FOR INSERT TO authenticated
  WITH CHECK (
    (select auth.uid()) = user_id
    OR public.can_manage_bodyguard(bodyguard_id)
  );

CREATE POLICY "Owner or managing company can update availability"
  ON public.user_availabilities FOR UPDATE TO authenticated
  USING (
    (select auth.uid()) = user_id
    OR public.can_manage_bodyguard(bodyguard_id)
  )
  WITH CHECK (
    (select auth.uid()) = user_id
    OR public.can_manage_bodyguard(bodyguard_id)
  );

CREATE POLICY "Owner or managing company can delete availability"
  ON public.user_availabilities FOR DELETE TO authenticated
  USING (
    (select auth.uid()) = user_id
    OR public.can_manage_bodyguard(bodyguard_id)
  );

-- ---------------------------------------------------------------------------
-- user_bank_accounts
-- ---------------------------------------------------------------------------

DROP POLICY IF EXISTS "Users can manage their own bank accounts" ON public.user_bank_accounts;
DROP POLICY IF EXISTS "Admins can read all bank accounts" ON public.user_bank_accounts;

CREATE POLICY "Owner or admin can view bank accounts"
  ON public.user_bank_accounts FOR SELECT TO authenticated
  USING ((select auth.uid()) = user_id OR (select public.is_admin()));

CREATE POLICY "Owner can insert bank accounts"
  ON public.user_bank_accounts FOR INSERT TO authenticated
  WITH CHECK ((select auth.uid()) = user_id);

CREATE POLICY "Owner can update bank accounts"
  ON public.user_bank_accounts FOR UPDATE TO authenticated
  USING ((select auth.uid()) = user_id)
  WITH CHECK ((select auth.uid()) = user_id);

CREATE POLICY "Owner can delete bank accounts"
  ON public.user_bank_accounts FOR DELETE TO authenticated
  USING ((select auth.uid()) = user_id);

-- ---------------------------------------------------------------------------
-- contact_us (public insert stays as is)
-- ---------------------------------------------------------------------------

DROP POLICY IF EXISTS "Admins can manage all contact_us inquiries" ON public.contact_us;
DROP POLICY IF EXISTS "Users can view their own contact_us inquiries" ON public.contact_us;

CREATE POLICY "Owner or admin can view contact_us inquiries"
  ON public.contact_us FOR SELECT TO authenticated
  USING ((select auth.uid()) = user_id OR (select public.is_admin()));

CREATE POLICY "Admins can update contact_us inquiries"
  ON public.contact_us FOR UPDATE TO authenticated
  USING ((select public.is_admin()))
  WITH CHECK ((select public.is_admin()));

CREATE POLICY "Admins can delete contact_us inquiries"
  ON public.contact_us FOR DELETE TO authenticated
  USING ((select public.is_admin()));

-- ---------------------------------------------------------------------------
-- document_types, membership_plans
-- ---------------------------------------------------------------------------

DROP POLICY IF EXISTS "Admins have full access to document types" ON public.document_types;
DROP POLICY IF EXISTS "Anyone can view active document types" ON public.document_types;

CREATE POLICY "Guests can view active document types"
  ON public.document_types FOR SELECT TO anon
  USING (is_active = true);
CREATE POLICY "Users can view active document types or admin can view all"
  ON public.document_types FOR SELECT TO authenticated
  USING (is_active = true OR (select public.is_admin()));
CREATE POLICY "Admins can insert document types"
  ON public.document_types FOR INSERT TO authenticated
  WITH CHECK ((select public.is_admin()));
CREATE POLICY "Admins can update document types"
  ON public.document_types FOR UPDATE TO authenticated
  USING ((select public.is_admin()))
  WITH CHECK ((select public.is_admin()));
CREATE POLICY "Admins can delete document types"
  ON public.document_types FOR DELETE TO authenticated
  USING ((select public.is_admin()));

DROP POLICY IF EXISTS "Admins have full access to membership plans" ON public.membership_plans;
DROP POLICY IF EXISTS "Anyone can view active membership plans" ON public.membership_plans;

CREATE POLICY "Guests can view active membership plans"
  ON public.membership_plans FOR SELECT TO anon
  USING (is_active = true);
CREATE POLICY "Users can view active membership plans or admin can view all"
  ON public.membership_plans FOR SELECT TO authenticated
  USING (is_active = true OR (select public.is_admin()));
CREATE POLICY "Admins can insert membership plans"
  ON public.membership_plans FOR INSERT TO authenticated
  WITH CHECK ((select public.is_admin()));
CREATE POLICY "Admins can update membership plans"
  ON public.membership_plans FOR UPDATE TO authenticated
  USING ((select public.is_admin()))
  WITH CHECK ((select public.is_admin()));
CREATE POLICY "Admins can delete membership plans"
  ON public.membership_plans FOR DELETE TO authenticated
  USING ((select public.is_admin()));

-- ---------------------------------------------------------------------------
-- promotions
-- ---------------------------------------------------------------------------

DROP POLICY IF EXISTS "Admins have full access to promotions" ON public.promotions;
DROP POLICY IF EXISTS "Companies can view own promotions" ON public.promotions;
DROP POLICY IF EXISTS "Users can view live promotions" ON public.promotions;
DROP POLICY IF EXISTS "Active companies can apply for promotions" ON public.promotions;
DROP POLICY IF EXISTS "Companies can update own promotions" ON public.promotions;

CREATE POLICY "Users can view live or own promotions, admin all"
  ON public.promotions FOR SELECT TO authenticated
  USING (
    (select public.is_admin())
    OR EXISTS (
      SELECT 1 FROM public.companies c
      WHERE c.id = promotions.company_id AND c.user_id = (select auth.uid())
    )
    OR (
      status = 'ACTIVE'
      AND (CURRENT_TIMESTAMP AT TIME ZONE 'Asia/Kolkata')::date
        BETWEEN start_date AND end_date
      AND EXISTS (
        SELECT 1 FROM public.companies c
        WHERE c.id = promotions.company_id
          AND public.account_status(c) = 'ACTIVE'
      )
    )
  );

CREATE POLICY "Active companies or admin can create promotions"
  ON public.promotions FOR INSERT TO authenticated
  WITH CHECK (
    (select public.is_admin())
    OR EXISTS (
      SELECT 1 FROM public.companies c
      WHERE c.id = promotions.company_id
        AND c.user_id = (select auth.uid())
        AND public.account_status(c) = 'ACTIVE'
    )
  );

CREATE POLICY "Owning company or admin can update promotions"
  ON public.promotions FOR UPDATE TO authenticated
  USING (
    (select public.is_admin())
    OR (
      status <> 'BLOCKED'
      AND EXISTS (
        SELECT 1 FROM public.companies c
        WHERE c.id = promotions.company_id AND c.user_id = (select auth.uid())
      )
    )
  )
  WITH CHECK (
    (select public.is_admin())
    OR (
      status <> 'BLOCKED'
      AND EXISTS (
        SELECT 1 FROM public.companies c
        WHERE c.id = promotions.company_id AND c.user_id = (select auth.uid())
      )
    )
  );

CREATE POLICY "Admins can delete promotions"
  ON public.promotions FOR DELETE TO authenticated
  USING ((select public.is_admin()));

-- ---------------------------------------------------------------------------
-- services: the linked database already has these policies, but a database
-- built from the earlier migrations does not. Make both the same.
-- ---------------------------------------------------------------------------

DROP POLICY IF EXISTS "Admins have full access to services" ON public.services;
DROP POLICY IF EXISTS "Anyone can view active services" ON public.services;
DROP POLICY IF EXISTS "Anyone can view active services or admin can view all" ON public.services;
DROP POLICY IF EXISTS "Admins can insert services" ON public.services;
DROP POLICY IF EXISTS "Admins can update services" ON public.services;
DROP POLICY IF EXISTS "Admins can delete services" ON public.services;

CREATE POLICY "Anyone can view active services or admin can view all"
  ON public.services FOR SELECT TO public
  USING (is_active = true OR (select public.is_admin()));
CREATE POLICY "Admins can insert services"
  ON public.services FOR INSERT TO authenticated
  WITH CHECK ((select public.is_admin()));
CREATE POLICY "Admins can update services"
  ON public.services FOR UPDATE TO authenticated
  USING ((select public.is_admin()))
  WITH CHECK ((select public.is_admin()));
CREATE POLICY "Admins can delete services"
  ON public.services FOR DELETE TO authenticated
  USING ((select public.is_admin()));
