# Supabase — NUSFIN backend

Project: `emerald-finance` (region ap-southeast-2).

- `migrations/` — schema, Row Level Security (enabled on every table) and RPC
  functions. Apply in filename order.
- `functions/` — Edge Functions: `fx-sync` (exchange rates), `ai-status`,
  `ai-assistant`, `receipt-scan` (need secret `ANTHROPIC_API_KEY`, optional
  `ANTHROPIC_MODEL`). Shared helpers in `functions/_shared/`.
- `tests/` — SQL test scripts per module (core, settlement, debts, budgets,
  reports, advanced, account deletion). Run against a branch/dev database,
  not production.
