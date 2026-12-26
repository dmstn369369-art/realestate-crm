-- 2단계: 고객 조건·진행 단계, 연락/조건 변경 기록, 임대 만기 (2026-12)
-- 칸과 표를 더하기만 한다. 기존 내용은 고치지 않는다.

-- 1) 고객: 찾는 조건(금액은 만원 단위), 회사, 직접 고른 진행 단계(비어 있으면 일정으로 자동 계산)
ALTER TABLE public.clients
  ADD COLUMN company          text,
  ADD COLUMN want_region      text,
  ADD COLUMN want_area_min    numeric CHECK (want_area_min >= 0),
  ADD COLUMN want_area_max    numeric CHECK (want_area_max >= 0),
  ADD COLUMN want_deposit_max bigint  CHECK (want_deposit_max >= 0),
  ADD COLUMN want_rent_max    bigint  CHECK (want_rent_max >= 0),
  ADD COLUMN want_move_in     text,
  ADD COLUMN stage            text    CHECK (stage IN ('문의','추천','미팅','협상','계약','종료'));

-- 2) 계약: 임대 만기일, 만기 연락을 마친 만기일
ALTER TABLE public.contracts
  ADD COLUMN lease_end           date,
  ADD COLUMN lease_contacted_for date;

-- 3) 연락 기록·조건 변경 기록: 본인만 (팀장·관리자도 못 봄)
CREATE TABLE public.client_logs (
  id         uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id    uuid NOT NULL DEFAULT auth.uid() REFERENCES public.profiles(id) ON DELETE CASCADE,
  client_id  uuid NOT NULL REFERENCES public.clients(id) ON DELETE CASCADE,
  kind       text NOT NULL CHECK (kind IN ('contact','change')),
  log_date   date NOT NULL,
  log_time   time,
  done       boolean NOT NULL DEFAULT true,   -- false = 앞으로 할 연락
  reaction   text CHECK (reaction IN ('관심 있음','고민 중','다음에','관심 없음','연락 안 됨')),
  memo       text,                            -- 할 일
  note       text,                            -- 연락한 결과
  detail     jsonb,                           -- 조건 변경: {before, after}
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX client_logs_user_date_idx ON public.client_logs (user_id, log_date);
CREATE INDEX client_logs_client_idx    ON public.client_logs (client_id);

ALTER TABLE public.client_logs ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.client_logs FROM PUBLIC, anon, authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON public.client_logs TO authenticated;

CREATE POLICY "기록 조회: 본인만" ON public.client_logs FOR SELECT TO authenticated
  USING (user_id = (SELECT auth.uid()));
CREATE POLICY "기록 생성: 본인 고객에게만" ON public.client_logs FOR INSERT TO authenticated
  WITH CHECK (user_id = (SELECT auth.uid()) AND EXISTS (
    SELECT 1 FROM public.clients c WHERE c.id = client_id AND c.user_id = (SELECT auth.uid())));
CREATE POLICY "기록 수정: 본인 고객에게만" ON public.client_logs FOR UPDATE TO authenticated
  USING (user_id = (SELECT auth.uid()))
  WITH CHECK (user_id = (SELECT auth.uid()) AND EXISTS (
    SELECT 1 FROM public.clients c WHERE c.id = client_id AND c.user_id = (SELECT auth.uid())));
CREATE POLICY "기록 삭제: 본인만" ON public.client_logs FOR DELETE TO authenticated
  USING (user_id = (SELECT auth.uid()));

-- 4) 조건이 바뀌면 자동으로 "조건 변경" 기록 (처음 채울 때는 남기지 않음)
CREATE FUNCTION public.log_client_condition_change() RETURNS trigger
LANGUAGE plpgsql SECURITY INVOKER SET search_path TO 'public', 'pg_temp' AS $$
DECLARE
  b jsonb := jsonb_strip_nulls(jsonb_build_object('region',OLD.want_region,'areaMin',OLD.want_area_min,'areaMax',OLD.want_area_max,
               'deposit',OLD.want_deposit_max,'rent',OLD.want_rent_max,'moveIn',OLD.want_move_in));
  a jsonb := jsonb_strip_nulls(jsonb_build_object('region',NEW.want_region,'areaMin',NEW.want_area_min,'areaMax',NEW.want_area_max,
               'deposit',NEW.want_deposit_max,'rent',NEW.want_rent_max,'moveIn',NEW.want_move_in));
BEGIN
  IF b <> '{}'::jsonb AND a <> b THEN
    INSERT INTO client_logs (user_id, client_id, kind, log_date, log_time, detail)
    VALUES (NEW.user_id, NEW.id, 'change', (now() AT TIME ZONE 'Asia/Seoul')::date,
            date_trunc('minute', now() AT TIME ZONE 'Asia/Seoul')::time, jsonb_build_object('before', b, 'after', a));
  END IF;
  RETURN NULL;
END $$;
REVOKE ALL ON FUNCTION public.log_client_condition_change() FROM PUBLIC, anon, authenticated;
CREATE TRIGGER log_client_condition_change AFTER UPDATE ON public.clients
  FOR EACH ROW EXECUTE FUNCTION public.log_client_condition_change();

-- 5) 회원 탈퇴 때 기록도 삭제
DO $do$
DECLARE d text := pg_get_functiondef('public.delete_my_account(text)'::regprocedure);
        n text;
BEGIN
  n := replace(d, '  DELETE FROM events     WHERE user_id = v_uid;',
                  E'  DELETE FROM client_logs WHERE user_id = v_uid;\n  DELETE FROM events     WHERE user_id = v_uid;');
  IF n = d THEN RAISE EXCEPTION 'delete_my_account: 바꿀 자리를 찾지 못함'; END IF;
  EXECUTE n;
END $do$;
