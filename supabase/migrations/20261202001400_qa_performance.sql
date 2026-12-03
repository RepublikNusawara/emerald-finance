-- Stage 12 QA — RLS init-plan fix (auth.uid() evaluated once per query, not
-- per row) and covering indexes for foreign keys flagged by the advisor.
alter policy "Own rows: select" on public.debt_payments using (user_id = (select auth.uid()));
alter policy "Own rows: insert" on public.debt_payments with check (user_id = (select auth.uid()));
alter policy "Own rows: update" on public.debt_payments using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));
alter policy "Own rows: delete" on public.debt_payments using (user_id = (select auth.uid()));

alter policy "Own rows: select" on public.savings_goals using (user_id = (select auth.uid()));
alter policy "Own rows: insert" on public.savings_goals with check (user_id = (select auth.uid()));
alter policy "Own rows: update" on public.savings_goals using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));
alter policy "Own rows: delete" on public.savings_goals using (user_id = (select auth.uid()));

alter policy "Own rows: select" on public.goal_contributions using (user_id = (select auth.uid()));
alter policy "Own rows: insert" on public.goal_contributions with check (user_id = (select auth.uid()));
alter policy "Own rows: update" on public.goal_contributions using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));
alter policy "Own rows: delete" on public.goal_contributions using (user_id = (select auth.uid()));

alter policy "Read market and own rates" on public.exchange_rates using (user_id is null or user_id = (select auth.uid()));
alter policy "Insert own manual rates" on public.exchange_rates with check (user_id = (select auth.uid()) and source = 'manual');
alter policy "Update own manual rates" on public.exchange_rates using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()) and source = 'manual');
alter policy "Delete own manual rates" on public.exchange_rates using (user_id = (select auth.uid()));

create index if not exists exchange_rates_user_idx on public.exchange_rates (user_id) where user_id is not null;
create index if not exists goal_contributions_user_idx on public.goal_contributions (user_id);
create index if not exists group_payments_responded_by_idx on public.group_payments (responded_by);
