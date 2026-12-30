-- 회원 탈퇴 30일 보관: 탈퇴 신청 → 30일 안에 로그인하면 되살리기 → 30일 뒤 자동 삭제
-- 적용 순서: 1) 이 파일의 1~6 → 2) purge-accounts 함수 배포(verify_jwt 켬) → 3) 이 파일의 7(예약) → 4) 화면 반영

-- 1. 탈퇴 대기 명단. 신청한 본인만 자기 줄을 볼 수 있고, 넣기·지우기는 아래 함수로만 한다
create table public.account_deletions (
  user_id uuid primary key references public.profiles(id) on delete cascade,
  requested_at timestamptz not null default now(),
  delete_after timestamptz not null default now() + interval '30 days',
  reason text,
  purging_at timestamptz
);
alter table public.account_deletions enable row level security;
revoke all on public.account_deletions from public, anon, authenticated;
grant select (user_id, requested_at, delete_after, purging_at) on public.account_deletions to authenticated;
create policy "own pending deletion" on public.account_deletions
  for select to authenticated using (user_id = (select auth.uid()));

-- 2. 회원 자료 지우기 (예전 delete_my_account 의 내용 그대로). 앱에서는 직접 부를 수 없다
create function public.delete_member_data(p_uid uuid, p_reason text)
returns void language plpgsql security definer set search_path = 'public', 'pg_temp'
as $$
begin
  perform 1 from organizations o where o.owner_id = p_uid for update;
  if exists (select 1 from profiles p join organizations o on o.id = p.organization_id
              where o.owner_id = p_uid and p.id <> p_uid) then
    raise exception 'team members remain';
  end if;

  delete from payments    where user_id = p_uid;
  delete from contracts   where user_id = p_uid;
  delete from client_logs where user_id = p_uid;
  delete from events      where user_id = p_uid;
  delete from clients     where user_id = p_uid;
  delete from contacts    where user_id = p_uid;
  delete from inquiries   where user_id = p_uid;
  delete from properties  where user_id = p_uid;

  -- 다른 사람의 데이터는 남기고 연결만 해제
  update announcements set author_id = null where author_id = p_uid;
  update contacts  set organization_id = null
   where organization_id in (select id from organizations where owner_id = p_uid);
  update inquiries set organization_id = null
   where organization_id in (select id from organizations where owner_id = p_uid);
  delete from organizations where owner_id = p_uid;

  insert into deletion_logs(reason)
  values (left(coalesce(nullif(btrim(p_reason), ''), '사용자 직접 탈퇴'), 200));

  delete from auth.users where id = p_uid;  -- profiles 등은 함께 삭제됨
end $$;

-- 바로 삭제 (하는 일은 예전과 같다)
create or replace function public.delete_my_account(p_reason text default null)
returns void language plpgsql security definer set search_path = 'public', 'pg_temp'
as $$
begin
  if auth.uid() is null then raise exception 'authentication required'; end if;
  perform public.delete_member_data(auth.uid(), p_reason);
end $$;

-- 3. 30일 뒤 삭제 신청. 팀에 묶여 있으면 거절한다 (대기 중에 팀이 자료를 보거나 막히지 않게)
create function public.request_account_deletion(p_reason text default null)
returns timestamptz language plpgsql security definer set search_path = ''
as $$
declare v_uid uuid := auth.uid(); v_at timestamptz;
begin
  if v_uid is null then raise exception 'authentication required'; end if;
  perform 1 from public.organizations o where o.owner_id = v_uid for update;
  if exists (select 1 from public.profiles p join public.organizations o on o.id = p.organization_id
              where o.owner_id = v_uid and p.id <> v_uid) then
    raise exception 'team members remain';
  end if;
  if exists (select 1 from public.profiles p where p.id = v_uid and p.role = 'member') then
    raise exception 'leave team first';
  end if;
  -- 대기 중에 새 팀원이 들어오지 못하게 초대코드를 비운다
  update public.organizations set invite_code = null where owner_id = v_uid;
  insert into public.account_deletions(user_id, reason) values (v_uid, left(nullif(btrim(p_reason), ''), 200))
    on conflict (user_id) do nothing;
  select d.delete_after into v_at from public.account_deletions d where d.user_id = v_uid;
  return v_at;
end $$;

-- 4. 되살리기. 삭제가 이미 시작됐으면 false
create function public.cancel_account_deletion()
returns boolean language plpgsql security definer set search_path = ''
as $$
begin
  if auth.uid() is null then raise exception 'authentication required'; end if;
  delete from public.account_deletions where user_id = auth.uid() and purging_at is null;
  return found or not exists (select 1 from public.account_deletions where user_id = auth.uid());
end $$;

-- 5. 관리자 화면: 누가 언제 지워지는지만. 탈퇴 이유는 이름과 함께 보여주지 않는다
create function public.admin_pending_deletions()
returns table (user_id uuid, requested_on date, delete_on date)
language plpgsql stable security definer set search_path = ''
as $$
begin
  if not public.is_admin() then raise exception 'admin only' using errcode = '42501'; end if;
  return query select d.user_id, (d.requested_at at time zone 'Asia/Seoul')::date,
                      (d.delete_after at time zone 'Asia/Seoul')::date
    from public.account_deletions d order by d.delete_after;
end $$;

-- 대기 중인 회원의 매물 공유 링크는 열리지 않는다 (되살리면 다시 열린다)
create or replace function public.shared_property_json(p_id uuid)
 returns jsonb language sql stable security definer set search_path to ''
as $function$
  SELECT jsonb_build_object(
    'property', jsonb_build_object(
      'title', CASE WHEN p.show_lot THEN p.title ELSE public.mask_lot_title(p.title) END,
      'address', CASE WHEN p.show_lot THEN p.address ELSE public.mask_lot_address(p.address) END,
      'show_lot', p.show_lot,
      'property_type', p.property_type, 'transaction_type', p.transaction_type,
      'price_sale', p.price_sale, 'price_deposit', p.price_deposit,
      'price_monthly', p.price_monthly, 'price_management', p.price_management,
      'area_pyeong', p.area_pyeong, 'floor_current', p.floor_current,
      'floor_total', p.floor_total, 'rooms', p.rooms, 'bathrooms', p.bathrooms,
      'direction', p.direction, 'elevator', p.elevator, 'status', p.status,
      'parking_type', p.parking_type, 'parking_count', p.parking_count,
      'move_in_type', p.move_in_type, 'move_in_date', p.move_in_date,
      'notes', p.notes
    ),
    'photos', COALESCE((
      SELECT jsonb_agg(ph.photo_url ORDER BY ph.display_order)
        FROM public.property_photos ph WHERE ph.property_id = p.id
    ), '[]'::jsonb),
    'org_name', (SELECT o.name FROM public.organizations o WHERE o.id = p.organization_id),
    'agent', (
      SELECT jsonb_build_object('name', pr.name, 'job_title', pr.job_title,
                                'phone', pr.phone, 'avatar_url', pr.avatar_url)
        FROM public.profiles pr WHERE pr.id = p.user_id
    )
  )
  FROM public.properties p
  WHERE p.id = p_id
    AND NOT EXISTS (SELECT 1 FROM public.account_deletions d WHERE d.user_id = p.user_id);
$function$;

-- 6. 자동 삭제용. 서버 프로그램(purge-accounts)만 부를 수 있다
-- 기한이 지난 회원을 "삭제 중"으로 표시하고, 지울 사진 파일 목록과 함께 돌려준다
create function public.claim_due_deletions()
returns table (user_id uuid, files jsonb)
language plpgsql security definer set search_path = ''
as $$
#variable_conflict use_column
begin
  update public.account_deletions d set purging_at = now() where d.delete_after <= now() and d.purging_at is null;
  return query
    select d.user_id, coalesce((select jsonb_agg(jsonb_build_object('bucket', o.bucket_id, 'name', o.name))
                                  from storage.objects o where o.name like d.user_id::text || '/%'), '[]'::jsonb)
      from public.account_deletions d where d.purging_at is not null and d.delete_after <= now()
     order by d.delete_after limit 20;
end $$;

create function public.purge_claimed_member(p_uid uuid)
returns boolean language plpgsql security definer set search_path = ''
as $$
declare v_reason text;
begin
  select d.reason into v_reason from public.account_deletions d
   where d.user_id = p_uid and d.purging_at is not null and d.delete_after <= now() for update;
  if not found then return false; end if;
  perform public.delete_member_data(p_uid, v_reason);
  return true;
end $$;

revoke execute on function public.delete_member_data(uuid, text), public.claim_due_deletions(), public.purge_claimed_member(uuid)
  from public, anon, authenticated;
grant execute on function public.claim_due_deletions(), public.purge_claimed_member(uuid) to service_role;
revoke execute on function public.request_account_deletion(text), public.cancel_account_deletion(), public.admin_pending_deletions()
  from public, anon;
grant execute on function public.request_account_deletion(text), public.cancel_account_deletion(), public.admin_pending_deletions()
  to authenticated;

-- 7. 예약: 매일 새벽 4시 17분(한국 시간). purge-accounts 를 배포한 뒤에 실행한다
-- <공개 anon 키>는 Supabase 화면의 legacy anon 키(JWT). 이 키를 끄면 예약도 새 방식으로 바꿔야 한다
-- create extension if not exists pg_cron;
-- create extension if not exists pg_net;
-- select cron.schedule('purge-accounts', '17 19 * * *', $$
--   select net.http_post(url := 'https://ofligfzilhmnxdgnodrr.supabase.co/functions/v1/purge-accounts',
--     headers := '{"Content-Type":"application/json","Authorization":"Bearer <공개 anon 키>"}'::jsonb,
--     body := '{}'::jsonb, timeout_milliseconds := 120000) $$);
