-- 사진함: 폰에서 보낸 매물 사진이 저장하기 전까지 머무는 곳 (2026-12)
-- 더하기만 한다. 기존 표와 보관함은 바꾸지 않는다.
-- 가리기 전 사진이 들어가므로 보관함은 비공개이고, 허용된 본인만 읽고 쓴다 (관리자·팀장·팀원도 불가).
-- 허용할 계정은 photo_box_access에 서버에서 직접 넣는다. 저장소가 공개이므로 계정 정보는 여기에 적지 않는다.

CREATE TABLE public.photo_box_access (
  user_id    uuid PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
  created_at timestamptz NOT NULL DEFAULT now()
);
ALTER TABLE public.photo_box_access ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.photo_box_access FROM PUBLIC, anon, authenticated;

CREATE FUNCTION public.photo_box_allowed() RETURNS boolean
LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public', 'pg_temp' AS $$
  SELECT EXISTS (SELECT 1 FROM photo_box_access WHERE user_id = auth.uid());
$$;
REVOKE ALL ON FUNCTION public.photo_box_allowed() FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.photo_box_allowed() TO authenticated;

-- 사진 1장에 1줄. id는 폰이 정한다 (전송이 끊겨 다시 보내도 두 장이 되지 않게)
CREATE TABLE public.photo_box (
  id            uuid PRIMARY KEY,
  user_id       uuid NOT NULL DEFAULT auth.uid() REFERENCES auth.users(id) ON DELETE CASCADE,
  storage_path  text NOT NULL,
  file_size     integer NOT NULL CHECK (file_size > 0),
  taken_at      timestamptz NOT NULL,             -- 찍은 시각 (모르면 보낸 시각)
  group_id      uuid NOT NULL,                    -- 같은 매물로 묶인 사진
  group_name    text NOT NULL DEFAULT '' CHECK (length(group_name) <= 200),
  display_order integer NOT NULL DEFAULT 0,
  edits         jsonb NOT NULL DEFAULT '{}' CHECK (pg_column_size(edits) <= 200000),  -- 밝기·수평·가리기
  created_at    timestamptz NOT NULL DEFAULT now(),
  CHECK (storage_path = user_id::text || '/' || id::text || '.jpg')
);
CREATE INDEX photo_box_user ON public.photo_box (user_id, taken_at);
ALTER TABLE public.photo_box ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.photo_box FROM PUBLIC, anon, authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON public.photo_box TO authenticated;
CREATE POLICY "photo box is private to its allowed owner" ON public.photo_box
  FOR ALL TO authenticated
  USING (user_id = (SELECT auth.uid()) AND (SELECT public.photo_box_allowed()))
  WITH CHECK (user_id = (SELECT auth.uid()) AND (SELECT public.photo_box_allowed()));

-- 비공개 보관함. 폰에서 줄여 보내므로 1장 5MB, JPG만
INSERT INTO storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
VALUES ('photo-box', 'photo-box', false, 5242880, ARRAY['image/jpeg']);
CREATE POLICY "photo box owner reads own files" ON storage.objects FOR SELECT TO authenticated
  USING (bucket_id = 'photo-box' AND (storage.foldername(name))[1] = (SELECT auth.uid())::text AND (SELECT public.photo_box_allowed()));
CREATE POLICY "photo box owner adds own files" ON storage.objects FOR INSERT TO authenticated
  WITH CHECK (bucket_id = 'photo-box' AND (storage.foldername(name))[1] = (SELECT auth.uid())::text AND (SELECT public.photo_box_allowed()));
CREATE POLICY "photo box owner deletes own files" ON storage.objects FOR DELETE TO authenticated
  USING (bucket_id = 'photo-box' AND (storage.foldername(name))[1] = (SELECT auth.uid())::text AND (SELECT public.photo_box_allowed()));
