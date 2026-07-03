CREATE TABLE IF NOT EXISTS payment_transactions (
  id UUID PRIMARY KEY,
  merchant_id TEXT NOT NULL,
  amount_cents INTEGER NOT NULL CHECK (amount_cents > 0),
  currency CHAR(3) NOT NULL,
  token TEXT NOT NULL,
  pan_last4 CHAR(4) NOT NULL,
  auth_status TEXT NOT NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_payment_transactions_created_at
  ON payment_transactions (created_at DESC);
