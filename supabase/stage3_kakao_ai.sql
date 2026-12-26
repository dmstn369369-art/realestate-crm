-- 3단계: 카톡으로 고객 추가(AI) — 쓸 수 있는 계정과 하루 사용 횟수 (2026-12)
-- 표를 더하기만 한다. 카톡 내용은 저장하지 않는다.
-- 허용할 계정은 ai_access에 서버에서 직접 넣는다. 저장소가 공개이므로 계정 정보는 여기에 적지 않는다.

CREATE TABLE public.ai_access (
  user_id     uuid PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
  daily_limit integer NOT NULL DEFAULT 50 CHECK (daily_limit >= 0),
  created_at  timestamptz NOT NULL DEFAULT now()
);
CREATE TABLE public.ai_usage (
  user_id  uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  used_on  date NOT NULL,          -- 한국 날짜
  count    integer NOT NULL,
  PRIMARY KEY (user_id, used_on)
);

-- 앱에서는 두 표를 직접 읽거나 고칠 수 없다 (아래 함수로만)
ALTER TABLE public.ai_access ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.ai_usage  ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.ai_access, public.ai_usage FROM PUBLIC, anon, authenticated;

-- 화면에 버튼을 보일지 확인
CREATE FUNCTION public.ai_intake_allowed() RETURNS boolean
LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public', 'pg_temp' AS $$
  SELECT EXISTS (SELECT 1 FROM ai_access WHERE user_id = auth.uid());
$$;

-- AI를 부르기 직전에 한 번 센다. 'ok' / 'denied'(허용 안 된 계정) / 'limit'(하루 한도)
CREATE FUNCTION public.ai_intake_begin() RETURNS text
LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public', 'pg_temp' AS $$
DECLARE
  v_limit integer;
  v_day   date := (now() AT TIME ZONE 'Asia/Seoul')::date;
BEGIN
  SELECT daily_limit INTO v_limit FROM ai_access WHERE user_id = auth.uid();
  IF NOT FOUND THEN RETURN 'denied'; END IF;
  IF v_limit = 0 THEN RETURN 'limit'; END IF;
  INSERT INTO ai_usage AS u (user_id, used_on, count) VALUES (auth.uid(), v_day, 1)
  ON CONFLICT (user_id, used_on) DO UPDATE SET count = u.count + 1 WHERE u.count < v_limit;
  RETURN CASE WHEN FOUND THEN 'ok' ELSE 'limit' END;
END $$;

REVOKE ALL ON FUNCTION public.ai_intake_allowed(), public.ai_intake_begin() FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.ai_intake_allowed(), public.ai_intake_begin() TO authenticated;
