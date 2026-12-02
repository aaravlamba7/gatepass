-- Replace the placeholder below with your new private passphrase (12+ characters).
-- Run this whole file in Supabase SQL Editor. Do not commit a filled-in copy.
begin;

insert into public.visitor_admins (display_name, pin_hash)
values (
  'Campus Admin',
  extensions.crypt('REPLACE_WITH_PRIVATE_ADMIN_PASSPHRASE_12PLUS', extensions.gen_salt('bf'))
)
on conflict (display_name) do update
set pin_hash = excluded.pin_hash, active = true;

create or replace function public.visitor_admin_login(p_pin text)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare v_admin public.visitor_admins%rowtype; v_token uuid;
begin
  if length(btrim(coalesce(p_pin, ''))) < 12 then
    return jsonb_build_object('ok', false, 'error', 'Admin passphrase must be at least 12 characters.');
  end if;
  select * into v_admin from public.visitor_admins
  where active and extensions.crypt(coalesce(p_pin, ''), pin_hash) = pin_hash
  order by id limit 1;
  if not found then
    return jsonb_build_object('ok', false, 'error', 'Admin passphrase is incorrect or not configured.');
  end if;
  v_token := gen_random_uuid();
  insert into public.app_sessions (token_hash, role, admin_id, expires_at)
  values (encode(extensions.digest(v_token::text, 'sha256'), 'hex'), 'admin', v_admin.id, now() + interval '4 hours');
  return jsonb_build_object('ok', true, 'sessionToken', v_token, 'adminName', v_admin.display_name);
end;
$$;

commit;
