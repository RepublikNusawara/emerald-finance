# NUSFIN by Nusawara — Finance Made Simple.

Personal finance + shared expenses (Splitwise / Settle Up style), built with
Flutter + Supabase (PostgreSQL, Row Level Security on every table).
UI in English and Bahasa Indonesia.

- **Web app:** https://republiknusawara.github.io/emerald-finance/
- **Android APK (latest build):** GitHub → Releases → `latest-build`

## Features

| Area | What works |
|---|---|
| Auth | Email + password, Google login, profile, language, account deletion |
| Money | Accounts / wallets, income, expense, transfers, categories, multi-currency (per currency, no silent conversion) |
| Planning | Budgets, savings goals, debts & lending, recurring bills, subscriptions, calendar |
| Groups | Groups, invitations (link/email), shared expenses (equal / exact / % / shares / selected), settlement engine, payment confirm/reject |
| Reports | Reports & analytics, CSV export |
| Currencies | Automatic rates (Frankfurter / ECB via `fx-sync`) + manual rates |
| AI | Assistant + receipt scanner — **built but "not connected"** until `ANTHROPIC_API_KEY` is set |

## Run locally

```bash
flutter create . --platforms=web,android --org com.emeraldfinance --project-name emerald_finance
python3 tool/patch_platforms.py
flutter pub get
cp env.example.json env.json          # fill in Supabase URL + publishable key
flutter run --dart-define-from-file=env.json
```

Without `env.json` the app starts in UI-only mode (no backend).

## Backend (Supabase project `emerald-finance`)

- `supabase/migrations/` — schema, RLS policies and RPC functions, applied in order.
- `supabase/functions/` — Edge Functions:
  - `fx-sync` — exchange-rate sync
  - `ai-status`, `ai-assistant`, `receipt-scan` — need secret `ANTHROPIC_API_KEY`
    (optional `ANTHROPIC_MODEL`)
- RPCs are `SECURITY DEFINER` by design and check membership/ownership inside.
  `preview_invitation` is callable without login on purpose (invite links);
  it needs the 256-bit token, respects expiry and masks the email for guests.

## CI / deploy (`.github/workflows`)

- `build.yml` (push to `main`): analyze → test → build web (GitHub Pages) +
  APK (`latest-build` release). Signed App Bundle for Play Store is built when
  `ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS`,
  `ANDROID_KEY_PASSWORD` secrets are set.
- `backup.yml` (weekly): encrypted DB backup. Needs `SUPABASE_DB_URL` and
  `BACKUP_PASSPHRASE` secrets.

## Before a public launch

- [ ] Add `ANTHROPIC_API_KEY` to Edge Function secrets (enables AI features)
- [ ] Add backup secrets and run `Database backup` once manually
- [ ] Add Android signing secrets (Play Store bundle)
- [ ] Supabase free tier pauses after ~1 week of inactivity — upgrade to Pro
      for production (also unlocks leaked-password protection in Auth)

## Folder structure

```
lib/
  main.dart / app.dart     bootstrap, router, theme
  core/                    config, constants, finance helpers, router, services, theme, i18n
  shared/widgets/          reusable UI components
  features/<module>/       one folder per module (pages + data/ repositories & models)
supabase/                  migrations, edge functions, tests
tool/                      branding + platform patch scripts
```

## Design system

Primary Emerald `#059669` (dark `#10B981`), Navy `#0B1426`, Manrope (headings,
amounts) + Inter (body), 4-pt spacing. Use `context.palette`, `context.text`,
`context.colors` — never hard-code colors. Extend existing components and
pages; do not duplicate pages or navigation.
