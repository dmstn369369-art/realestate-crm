-- 운영자(관리자 계정)가 다른 회원의 손님·일정·계약·수수료·매물 내용을 보지 못하게 한다
-- 기존 자료는 바꾸지 않는다. 회원 정보(profiles)·사무소·문의·공지의 관리자 권한은 그대로 둔다

-- 1. 관리자 전체 조회 규칙 제거 (본인 것과 팀장 규칙은 남는다)
drop policy "admins can read all clients"   on public.clients;
drop policy "admins can read all events"    on public.events;
drop policy "admins can read all contracts" on public.contracts;
drop policy "admins can read all payments"  on public.payments;

-- 2. 매물·매물 사진 규칙에서 관리자 예외 제거
alter policy "team members can view team properties" on public.properties
  using (user_id = auth.uid() or organization_id in (select organization_id from public.profiles where id = auth.uid()));
alter policy "users can view own properties"   on public.properties using (user_id = auth.uid());
alter policy "users can update own properties" on public.properties using (user_id = auth.uid());
alter policy "users can delete own properties" on public.properties using (user_id = auth.uid());
alter policy "users can delete own property photos" on public.property_photos using (user_id = auth.uid());
alter policy "users can update own property photos" on public.property_photos
  using (user_id = auth.uid())
  with check (user_id = auth.uid() and exists (
    select 1 from public.properties p where p.id = property_photos.property_id and p.user_id = auth.uid()));

-- 3. 관리자 화면용: 회원별 건수만 돌려준다 (이름·전화번호·금액 없음). 관리자가 아니면 거절
create function public.admin_member_counts()
returns table (user_id uuid, clients bigint, contracts bigint)
language plpgsql stable security definer set search_path = ''
as $$
begin
  if not public.is_admin() then
    raise exception 'admin only' using errcode = '42501';
  end if;
  return query
    select x.uid, sum(x.c)::bigint, sum(x.k)::bigint
      from (select t.user_id as uid, 1 as c, 0 as k from public.clients t
            union all
            select t.user_id, 0, 1 from public.contracts t) x
     group by x.uid;
end $$;
revoke execute on function public.admin_member_counts() from public, anon;
grant execute on function public.admin_member_counts() to authenticated;
