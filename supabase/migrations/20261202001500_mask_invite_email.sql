-- Stage 12 QA — an invite link opened while signed out no longer reveals the
-- invitee's full email address (masked as a***@domain).
create or replace function public.preview_invitation(p_token text)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  inv record;
  g record;
  em text;
begin
  select * into inv from public.group_invitations where token = p_token;
  if not found or inv.expires_at < now() then
    return jsonb_build_object('valid', false);
  end if;
  select * into g from public.groups where id = inv.group_id;
  em := inv.email;
  if em is not null and auth.uid() is null then
    em := left(em, 1) || '***' || substring(em from position('@' in em));
  end if;
  return jsonb_build_object(
    'valid', true,
    'group_id', g.id,
    'name', g.name,
    'type', g.type,
    'currency', g.currency,
    'member_count', (select count(*) from public.group_members where group_id = g.id),
    'invited_by', public._display_name(inv.invited_by),
    'email', em,
    'already_member', auth.uid() is not null and exists (
      select 1 from public.group_members where group_id = g.id and user_id = auth.uid())
  );
end;
$$;
