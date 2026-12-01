-- Stage 02.1 — store the language chosen before sign-up on the new profile.
create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  meta jsonb := coalesce(new.raw_user_meta_data, '{}'::jsonb);
  v_country text := upper(nullif(meta ->> 'country', ''));
  v_currency text := upper(nullif(meta ->> 'currency', ''));
  v_language text := lower(nullif(meta ->> 'language', ''));
begin
  insert into public.profiles (id, full_name, email, avatar_url, country, currency, language)
  values (
    new.id,
    left(coalesce(nullif(meta ->> 'full_name', ''), nullif(meta ->> 'name', ''), ''), 100),
    new.email,
    coalesce(meta ->> 'avatar_url', meta ->> 'picture'),
    case when char_length(v_country) = 2 then v_country end,
    case when char_length(v_currency) = 3 then v_currency else 'USD' end,
    case when v_language in ('en', 'id') then v_language else 'en' end
  );
  return new;
end;
$$;

revoke execute on function public.handle_new_user() from public, anon, authenticated;
