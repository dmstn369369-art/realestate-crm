-- 매물마다 "지번 노출하기" (2026-12)
-- 끄면(기본) 공유 링크를 연 사람에게 주소는 동까지만, 제목 속 지번은 뺀 값만 보낸다.
-- 화면이 아니라 서버에서 빼므로 링크를 연 사람이 지번을 알아낼 수 없다. 저장된 주소와 제목은 바꾸지 않는다.

ALTER TABLE public.properties ADD COLUMN show_lot boolean NOT NULL DEFAULT false;

-- '서울특별시 강남구 논현동 10-20, 302호' → '서울특별시 강남구 논현동' (index.html의 _maskAddr와 같은 규칙)
CREATE FUNCTION public.mask_lot_address(a text) RETURNS text
LANGUAGE sql IMMUTABLE SET search_path TO '' AS $$
  SELECT CASE WHEN a IS NULL THEN NULL ELSE pg_catalog.btrim(COALESCE(
    pg_catalog.substring(a, '^((?:\S+\s+)*?\S*(?:[동읍면리]|[동로]\d+가))(?:\s|$|(?=산?\d)(?!\d+가))'),
    pg_catalog.regexp_replace(pg_catalog.array_to_string((pg_catalog.regexp_split_to_array(pg_catalog.btrim(a), '\s+'))[1:3], ' '), '\s산?\s*\d.*$', '')
  )) END;
$$;

-- '논현동10-20 3층전체' → '논현동 3층전체' (index.html의 _maskLot과 같은 규칙). 층·호·평 앞 숫자는 그대로 둔다
CREATE FUNCTION public.mask_lot_title(t text) RETURNS text
LANGUAGE sql IMMUTABLE SET search_path TO '' AS $$
  SELECT pg_catalog.btrim(pg_catalog.regexp_replace(pg_catalog.regexp_replace(pg_catalog.regexp_replace(t,
    '([가-힣]\d*(?:동|리|읍|면|로|길)(?:\s*\d+가)?)\s*(?:산\s*)?(?:\d+-\d+|\d+(?=번지|[\s,()]|$)|\d{3,}(?![\d.,/층호평만억]))(?:번지)?(?![\d\-.,/]|\s*[층호평만억])', '\1 ', 'g'),
    '(^|[^\d\-.])\d{1,4}-\d{1,4}(?:번지)?(?![\d\-.]|\s*[층호평])', '\1', 'g'),
    '\s+', ' ', 'g'));
$$;
REVOKE ALL ON FUNCTION public.mask_lot_address(text), public.mask_lot_title(text) FROM PUBLIC, anon, authenticated;

-- 제목, 주소, show_lot 세 줄만 달라졌고 나머지는 이전과 같다
CREATE OR REPLACE FUNCTION public.get_shared_property(p_id uuid)
 RETURNS jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  SELECT jsonb_build_object(
    'property', jsonb_build_object(
      'id', p.id,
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
