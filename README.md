# NUSFIN by Nusawara — Finance Made Simple. (Flutter + Supabase)

Premium personal finance + shared expenses (Splitwise / Settle Up style).
Flutter · Supabase · PostgreSQL. **Stage 01 = structure, design system,
navigation and placeholder pages only.** No financial logic or fake data.

## Run

```bash
# 1. Generate platform folders (android/ios/web) — keeps existing lib/
flutter create . --org com.emeraldfinance --project-name emerald_finance
# 2. Packages
flutter pub get
# 3a. UI-only mode (no backend)
flutter run
# 3b. With Supabase
cp env.example.json env.json   # fill in URL + publishable key
flutter run --dart-define-from-file=env.json
```

## Folder structure

```
lib/
  main.dart                 bootstrap (Supabase init → runApp)
  app.dart                  MaterialApp.router + light/dark theme
  core/
    config/env.dart         --dart-define values
    constants/              app info, feature → stage map
    layout/breakpoints.dart responsive breakpoints
    navigation/nav_items.dart  single list of tab destinations
    router/                 go_router config + route constants
    services/               Supabase service
    theme/                  colors, palette (light/dark), typography,
                            spacing/radius/shadows, ThemeData, controller
    utils/
  shared/widgets/           reusable UI (import widgets.dart barrel)
  features/<module>/        one folder per page/module
supabase/migrations/        SQL from Stage 02
```

## Navigation

Bottom bar: **Home · Activity · ( + ) · Groups · Reports**. The emerald `+`
opens a sheet → Add Income / Add Expense. Width ≥ 840 px switches to a
side NavigationRail (same `AppNavItems`, no duplicated navigation).
Tabs use `StatefulShellRoute` so each keeps its own stack/scroll.
Other pages are pushed full-screen: Accounts, Budgets, Debts, Savings Goals,
Notifications, Profile, Settings, Group Details (`/groups/:groupId`).

## Design system

| Token | Value |
|---|---|
| Primary | Emerald `#059669` (dark mode `#10B981`) |
| Secondary | Dark Navy `#0B1426` / `#111C33` |
| Neutrals | White, Light Gray `#F6F8FA` / `#E4E7EC` |
| Income / Expense | Emerald / Red |
| Fonts | Manrope (headings, amounts, tabular figures) · Inter (body) |
| Spacing | 4-pt scale `AppSpacing` (page padding 20) |
| Radius | 8 / 12 / 16 / 24 / pill |

Use `context.palette`, `context.text`, `context.colors` — never hard-code colors.

## Reusable components

`AppCard`, `SectionHeader`, `StatTile`, `IconBadge`, `MenuTile` / `MenuGroup`,
`PlaceholderState`, `StageBadge`, `ChartPlaceholder` (bar / line / donut
ghost), `PageScaffold` + `ResponsiveCenter`, `AppBottomNav`,
`AddActionButton`, `AddTransactionSheet`, `AppShell`.

## Placeholder rules

- Unbuilt features show a yellow `StageBadge` ("Coming in Stage 0X").
  Stage numbers live in `core/constants/feature_stages.dart`.
- Amounts show `—`, charts are ghost silhouettes labelled "No data yet".
- Save / create buttons are disabled until their stage.
- Working in Stage 01: navigation, theme switch (System/Light/Dark),
  form inputs, date picker, filters/segments (UI state only).

## Rules for future stages

Extend existing components and pages; do not duplicate pages or navigation,
and do not redesign existing components unless explicitly requested.
