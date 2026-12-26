-- 매물 공유 링크마다 보는 기간 (2026-12)
-- 링크 1개에 1줄. 기간이 지나면 서버가 매물을 돌려주지 않는다. 주소는 /?s=<token>
-- 기간은 보낸 날부터 세고 마지막 날 밤 12시(한국 시간)에 끝난다. days가 비어 있으면 제한 없음.

CREATE TABLE public.property_share_links (
  token       uuid PRIMARY KEY,
  property_id uuid NOT NULL REFERENCES public.properties(id) ON DELETE CASCADE,
  user_id     uuid NOT NULL DEFAULT auth.uid() REFERENCES auth.users(id) ON DELETE CASCADE,
  days        smallint CHECK (days IN (3, 10, 30)),
  created_at  timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX property_share_links_property_idx ON public.property_share_links(property_id);
CREATE INDEX property_share_links_user_idx ON public.property_share_links(user_id);
ALTER TABLE public.property_share_links ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.property_share_links FROM PUBLIC, anon, authenticated;
-- 만든 날은 서버가 정한다(기간을 속일 수 없게). 만든 뒤에는 고치거나 볼 수 없다
GRANT INSERT (token, property_id, days) ON public.property_share_links TO authenticated;
-- 내가 볼 수 있는 매물(내 매물, 같은 사무소 매물)의 링크만 만든다. 안쪽 조회에 properties의 읽기 규칙이 적용된다
CREATE POLICY "create links for visible properties" ON public.property_share_links
  FOR INSERT TO authenticated
  WITH CHECK (user_id = (SELECT auth.uid()) AND EXISTS (SELECT 1 FROM public.properties p WHERE p.id = property_id));

-- 손님에게 보내는 매물 내용. 아래 두 함수만 부른다
CREATE FUNCTION public.shared_property_json(p_id uuid)
 RETURNS jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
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
  WHERE p.id = p_id;
$function$;
REVOKE ALL ON FUNCTION public.shared_property_json(uuid) FROM PUBLIC, anon, authenticated;

-- 새 링크(/?s=). 없는 링크는 null, 기간이 지난 링크는 {"expired": true}만 돌려준다
CREATE FUNCTION public.get_shared_link(p_token uuid)
 RETURNS jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  SELECT CASE WHEN x.last_day < (now() AT TIME ZONE 'Asia/Seoul')::date
    THEN jsonb_build_object('expired', true)
    ELSE public.shared_property_json(x.property_id) || jsonb_build_object('until', x.last_day)
  END
  FROM (
    SELECT l.property_id, (l.created_at AT TIME ZONE 'Asia/Seoul')::date + l.days AS last_day
      FROM public.property_share_links l WHERE l.token = p_token
  ) x;
$function$;
REVOKE ALL ON FUNCTION public.get_shared_link(uuid) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.get_shared_link(uuid) TO anon, authenticated;

-- 예전 링크(/?p=). 이미 보낸 것만 2027-01-25까지 열리고 그 뒤에는 닫힌다.
-- 매물 번호는 사진 주소에도 들어 있어, 계속 열어 두면 기간이 지난 링크를 돌아서 볼 수 있다
CREATE OR REPLACE FUNCTION public.get_shared_property(p_id uuid)
 RETURNS jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  SELECT CASE WHEN now() < timestamptz '2027-01-26 00:00+09'
    THEN public.shared_property_json(p.id) || jsonb_build_object('until', date '2027-01-25')
    ELSE jsonb_build_object('expired', true)
  END
  FROM public.properties p
  WHERE p.id = p_id AND p.created_at < timestamptz '2026-12-27 00:00+09';
$function$;
