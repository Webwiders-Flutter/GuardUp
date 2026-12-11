-- ============================================================================
-- Transactions & Bank Accounts
-- ============================================================================

-- Enums
CREATE TYPE public.transaction_type AS ENUM (
  'credit',
  'debit'
);

CREATE TYPE public.transaction_status AS ENUM (
  'pending',
  'completed',
  'failed',
  'refunded'
);

CREATE TYPE public.transaction_reference_type AS ENUM (
  'booking',
  'promotion',
  'membership',
  'withdrawal',
  'other'
);

-- ============================================================================
-- 1. Transactions Table
-- ============================================================================

CREATE TABLE public.transactions (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  amount numeric(12, 2) NOT NULL CHECK (amount > 0),
  currency text NOT NULL DEFAULT 'usd',
  type public.transaction_type NOT NULL,
  status public.transaction_status NOT NULL DEFAULT 'pending',
  title text NOT NULL,
  reference_id uuid,
  reference_type public.transaction_reference_type,
  gateway text,
  gateway_id text,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);

-- Indexes
CREATE INDEX idx_transactions_user_created_at
  ON public.transactions (user_id, created_at DESC);

CREATE INDEX idx_transactions_reference
  ON public.transactions (reference_type, reference_id)
  WHERE reference_id IS NOT NULL;

CREATE UNIQUE INDEX idx_transactions_gateway_unique
  ON public.transactions (gateway, gateway_id, type)
  WHERE gateway IS NOT NULL AND gateway_id IS NOT NULL;

-- RLS
ALTER TABLE public.transactions ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Users can view their own transactions"
  ON public.transactions
  FOR SELECT
  TO authenticated
  USING (user_id = auth.uid());
