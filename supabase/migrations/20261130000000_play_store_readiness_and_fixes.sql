-- =====================================================================
-- Kesiapan Google Play Store & hardening lanjutan (30 Nov 2026):
-- 1. Naikkan cost bcrypt admin_create_customer menjadi 10 (standar OWASP & GoTrue).
-- 2. Kebijakan Account Deletion Google Play:
--    - orders.customer_id menjadi nullable dengan ON DELETE SET NULL agar riwayat
--      transaksi selesai tetap utuh (teranonimkan tanpa data pribadi) saat akun dihapus.
--    - active_orders_view memakai LEFT JOIN + fallback nama.
--    - RPC sp_delete_my_account(): pelanggan menghapus akun & data pribadinya sendiri
--      secara permanen (ditolak jika admin atau masih memiliki cucian aktif).
-- 3. sp_pickup_order(): sertakan label zona waktu WIB pada pesan dan timestamp ISO-8601
--    di DETAIL agar aplikasi klien dapat memformat ke zona waktu lokal perangkat.
-- =====================================================================

-- 1. Naikkan cost bcrypt dari default 6 menjadi 10 di admin_create_customer
create or replace function public.admin_create_customer(
  p_full_name text,
  p_phone text,
  p_password text
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_id uuid := gen_random_uuid();
  v_name text := trim(p_full_name);
  v_phone text := trim(p_phone);
  v_email text;
begin
  if not public.is_admin() then
    raise exception 'Hanya admin yang dapat mendaftarkan pelanggan' using errcode = '42501';
  end if;

  perform public.fn_validate_customer_input(v_name, v_phone);
  if p_password is null or length(p_password) < 6 or p_password ~ '\s' then
    raise exception 'Password minimal 6 karakter tanpa spasi' using errcode = '22023', hint = 'invalid_password';
  end if;

  v_email := v_phone || '@yalt.test';
  if exists (select 1 from public.profiles where phone = v_phone)
     or exists (select 1 from auth.users where email = v_email) then
    raise exception 'Nomor HP sudah terdaftar' using errcode = '23505', hint = 'phone_taken';
  end if;

  insert into auth.users (
    instance_id, id, aud, role, email, encrypted_password, email_confirmed_at,
    raw_app_meta_data, raw_user_meta_data, created_at, updated_at,
    confirmation_token, recovery_token, email_change_token_new, email_change_token_current,
    email_change, phone_change, phone_change_token, reauthentication_token
  ) values (
    '00000000-0000-0000-0000-000000000000', v_id, 'authenticated', 'authenticated',
    v_email, extensions.crypt(p_password, extensions.gen_salt('bf', 10)), now(),
    jsonb_build_object('provider', 'email', 'providers', jsonb_build_array('email'), 'app_role', 'customer'),
    jsonb_build_object('full_name', v_name, 'phone', v_phone),
    now(), now(),
    '', '', '', '', '', '', '', ''
  );

  insert into auth.identities (id, user_id, provider_id, provider, identity_data, last_sign_in_at, created_at, updated_at)
  values (
    gen_random_uuid(), v_id, v_id::text, 'email',
    jsonb_build_object('sub', v_id::text, 'email', v_email, 'email_verified', true),
    now(), now(), now()
  );

  -- profil dibuat oleh trigger on_auth_user_created
  return (
    select jsonb_build_object('id', p.id, 'full_name', p.full_name, 'phone', p.phone, 'role', p.role, 'order_count', 0)
    from public.profiles p where p.id = v_id
  );
end;
$$;

-- 2. Anonimisasi pesanan selesai saat pelanggan menghapus akun sendiri
alter table public.orders
  alter column customer_id drop not null,
  drop constraint if exists orders_customer_id_fkey,
  add constraint orders_customer_id_fkey
    foreign key (customer_id) references public.profiles (id) on delete set null;

create or replace view public.active_orders_view
with (security_invoker = true) as
select
  o.id,
  o.order_code,
  o.customer_id,
  coalesce(p.full_name, 'Pelanggan Terhapus') as customer_name,
  coalesce(p.phone, '-') as customer_phone,
  o.status,
  o.total_amount,
  o.estimated_completion_at,
  o.created_at,
  count(i.id) as item_count,
  coalesce(sum(i.weight_kg), 0) as total_weight_kg,
  string_agg(i.service_name_snapshot, ', ' order by i.created_at) as services
from public.orders o
left join public.profiles p on p.id = o.customer_id
left join public.order_items i on i.order_id = o.id
where o.status <> 'diambil'
group by o.id, p.id;

-- RPC: pelanggan menghapus akun & data pribadinya sendiri secara permanen
-- (memenuhi kebijakan Google Play Account Deletion).
-- Pesanan selesai (diambil) otomatis dianonimkan (customer_id = null).
create or replace function public.sp_delete_my_account()
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid := auth.uid();
begin
  if v_uid is null then
    raise exception 'Silakan login terlebih dahulu' using errcode = '42501';
  end if;

  if public.is_admin() then
    raise exception 'Akun admin tidak dapat dihapus melalui aplikasi'
      using errcode = '42501', hint = 'admin_cannot_self_delete';
  end if;

  perform 1 from public.profiles where id = v_uid and role = 'customer' for update;
  if not found then
    raise exception 'Akun tidak ditemukan' using errcode = 'PT404', hint = 'customer_not_found';
  end if;

  -- tolak jika masih ada cucian yang belum diambil agar proses operasional tidak terputus
  if exists (
    select 1 from public.orders
    where customer_id = v_uid and status <> 'diambil'
  ) then
    raise exception 'Akun tidak dapat dihapus karena masih ada cucian yang sedang berlangsung. Ambil semua cucian terlebih dahulu.'
      using errcode = 'PT409', hint = 'has_active_orders';
  end if;

  -- profiles & auth.identities ikut terhapus (ON DELETE CASCADE),
  -- sedangkan orders yang sudah selesai otomatis teranonimkan (ON DELETE SET NULL)
  delete from auth.users where id = v_uid;

  return jsonb_build_object('id', v_uid, 'deleted', true);
end;
$$;

revoke execute on function public.sp_delete_my_account() from public, anon;
grant execute on function public.sp_delete_my_account() to authenticated;

-- 3. sp_pickup_order: sertakan zona waktu WIB pada teks & ISO-8601 UTC pada DETAIL
--    agar aplikasi klien dapat menampilkan waktu sesuai zona waktu lokal perangkat
create or replace function public.sp_pickup_order(p_token text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_order public.orders;
begin
  if not public.is_admin() then
    raise exception 'Hanya admin yang dapat memproses pengambilan' using errcode = '42501';
  end if;

  if p_token is null or length(trim(p_token)) = 0 then
    raise exception 'Token QR kosong' using errcode = '22023', hint = 'empty_token';
  end if;

  -- request kedua menunggu di sini sampai request pertama selesai (commit)
  select * into v_order from public.orders where pickup_token = trim(p_token) for update;
  if not found then
    raise exception 'QR tidak dikenali' using errcode = 'PT404', hint = 'token_not_found';
  end if;

  if v_order.pickup_token_used_at is not null then
    raise exception 'QR sudah pernah dipakai pada % WIB',
      to_char(v_order.pickup_token_used_at at time zone 'Asia/Jakarta', 'DD-MM-YYYY HH24:MI')
      using errcode = 'PT409',
            hint = 'token_used',
            detail = to_char(v_order.pickup_token_used_at at time zone 'UTC', 'YYYY-MM-DD"T"HH24:MI:SS"Z"');
  end if;

  if v_order.status <> 'siap_diambil' then
    raise exception 'Cucian belum siap diambil (status: %)', v_order.status
      using errcode = 'PT409', hint = 'not_ready';
  end if;

  update public.orders
  set status = 'diambil',
      pickup_token_used_at = now(),
      picked_up_by = auth.uid()
  where id = v_order.id
  returning * into v_order;

  return public.fn_order_public_json(v_order);
end;
$$;
