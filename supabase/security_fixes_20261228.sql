-- 2026-12-28 보안 보완 (기존 자료와 로그인·가입 기능은 바꾸지 않음)

-- 1. 사무소: 회원이 요금제(plan)·인원 제한(max_members)·주인(owner_id)을 직접 바꾸지 못하게
revoke insert, update, truncate, references, trigger on public.organizations from anon, authenticated;
grant insert on public.organizations to authenticated;
grant update (name, business_number, address, phone, invite_code, updated_at) on public.organizations to authenticated;
drop policy "조직 생성: 로그인 사용자" on public.organizations;
create policy "조직 생성: 본인 무료 사무소만" on public.organizations for insert to authenticated
  with check (owner_id = auth.uid() and plan = 'free' and max_members = 1);

-- 2. 탈퇴 기록은 delete_my_account()만 남긴다. 옛 delete_user()는 앱에서 못 부르게
drop policy "anyone can insert deletion log" on public.deletion_logs;
revoke insert, update, delete, truncate, references, trigger on public.deletion_logs from anon, authenticated;
revoke execute on function public.delete_user() from public, anon, authenticated;

-- 권한 확인 함수가 엉뚱한 표를 보지 않게 찾는 위치를 고정
alter function public.am_i_owner()  set search_path = public, pg_temp;
alter function public.is_admin()    set search_path = public, pg_temp;
alter function public.my_org_id()   set search_path = public, pg_temp;
alter function public.delete_user() set search_path = public, pg_temp;

-- 4. 공개 사진 보관함의 크기·형식 제한 (이미 올라간 파일은 그대로)
update storage.buckets set file_size_limit = 20971520,
  allowed_mime_types = array['image/jpeg','image/png','image/webp','image/gif','image/heic','image/heif','image/avif']
  where id = 'property-photos';
update storage.buckets set file_size_limit = 5242880,
  allowed_mime_types = array['image/jpeg','image/png','image/webp','image/gif','image/heic','image/heif','image/avif']
  where id = 'avatars';
