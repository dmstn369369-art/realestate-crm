-- 관리자 화면 "오늘·회원"용: 회원별 건수와 날짜, 서버 용량, 탈퇴 이유만 돌려준다
-- 손님 이름·전화번호·메모·일정 내용·금액·주소는 돌려주지 않는다. 관리자가 아니면 거절. 기존 자료는 바꾸지 않는다
-- operator_access.sql 을 먼저 적용한 뒤에 적용한다. 새 화면이 올라간 뒤 쓰지 않게 된 admin_member_counts() 를 지운다:
--   drop function public.admin_member_counts();

-- 1. 회원별 사용 현황 (날짜는 모두 한국 날짜, 시각은 돌려주지 않는다)
create function public.admin_member_usage()
returns table (
  user_id uuid, is_operator boolean, joined date, last_used date, save_days_14 int,
  clients int, events int, contracts int, properties int,
  first_client date, first_event date, first_property date,
  ai_count int, photo_bytes bigint)
language plpgsql stable security definer set search_path = ''
as $$
#variable_conflict use_column
begin
  if not public.is_admin() then
    raise exception 'admin only' using errcode = '42501';
  end if;
  return query
  with r as (
    select t.user_id as uid, 'c' as k, t.created_at as c, t.updated_at as u from public.clients t
    union all select t.user_id, 'e', t.created_at, t.updated_at from public.events t
    union all select t.user_id, 'k', t.created_at, t.updated_at from public.contracts t
    union all select t.user_id, 'p', t.created_at, t.updated_at from public.properties t
    union all select t.user_id, 'l', t.created_at, t.updated_at from public.client_logs t
    union all select t.user_id, 'y', t.created_at, t.updated_at from public.payments t
  ), agg as (
    select r.uid,
      count(*) filter (where r.k = 'c')::int as nc, count(*) filter (where r.k = 'e')::int as ne,
      count(*) filter (where r.k = 'k')::int as nk, count(*) filter (where r.k = 'p')::int as np,
      min(r.c) filter (where r.k = 'c') as fc, min(r.c) filter (where r.k = 'e') as fe,
      min(r.c) filter (where r.k = 'p') as fp, max(greatest(r.c, r.u)) as lastsave
    from r group by r.uid
  ), days as (
    select d.uid, count(distinct d.day)::int as n
    from (select r.uid, (x.t at time zone 'Asia/Seoul')::date as day
            from r cross join lateral (values (r.c), (r.u)) x(t)) d
    where d.day > (now() at time zone 'Asia/Seoul')::date - 14
    group by d.uid
  ), ses as (
    select s.user_id as uid, max(greatest(s.created_at, s.refreshed_at at time zone 'UTC')) as t
    from auth.sessions s group by s.user_id
  ), ph as (
    select z.uid, sum(z.b)::bigint as b
    from (select t.user_id as uid, t.file_size::bigint as b from public.property_photos t
          union all select t.user_id, t.file_size::bigint from public.photo_box t) z group by z.uid
  ), ai as (
    select t.user_id as uid, sum(t.count)::int as n from public.ai_usage t group by t.user_id
  )
  select p.id, exists (select 1 from public.admin_users a where a.user_id = p.id),
    (p.created_at at time zone 'Asia/Seoul')::date,
    (greatest(p.created_at, u.last_sign_in_at, ses.t, agg.lastsave) at time zone 'Asia/Seoul')::date,
    coalesce(days.n, 0),
    coalesce(agg.nc, 0), coalesce(agg.ne, 0), coalesce(agg.nk, 0), coalesce(agg.np, 0),
    (agg.fc at time zone 'Asia/Seoul')::date, (agg.fe at time zone 'Asia/Seoul')::date,
    (agg.fp at time zone 'Asia/Seoul')::date,
    coalesce(ai.n, 0), coalesce(ph.b, 0)
  from public.profiles p
  left join auth.users u on u.id = p.id
  left join agg on agg.uid = p.id
  left join days on days.uid = p.id
  left join ses on ses.uid = p.id
  left join ph on ph.uid = p.id
  left join ai on ai.uid = p.id;
end $$;

-- 2. 서버 용량과 탈퇴 이유 (누가 탈퇴했는지는 저장되어 있지 않다. 날짜 대신 달만 돌려준다)
create function public.admin_service_status()
returns jsonb
language plpgsql stable security definer set search_path = ''
as $$
begin
  if not public.is_admin() then
    raise exception 'admin only' using errcode = '42501';
  end if;
  return jsonb_build_object(
    'storage_bytes', (select coalesce(sum((o.metadata->>'size')::bigint), 0) from storage.objects o),
    'db_bytes', pg_database_size(current_database()),
    'left', (select coalesce(jsonb_agg(jsonb_build_object('month', x.m, 'reason', x.reason) order by x.deleted_at desc), '[]'::jsonb)
             from (select to_char(d.deleted_at at time zone 'Asia/Seoul', 'YYYY-MM') as m, d.reason, d.deleted_at
                     from public.deletion_logs d order by d.deleted_at desc limit 20) x));
end $$;

revoke execute on function public.admin_member_usage(), public.admin_service_status() from public, anon;
grant execute on function public.admin_member_usage(), public.admin_service_status() to authenticated;
