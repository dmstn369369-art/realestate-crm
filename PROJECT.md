# 중개사 CRM — 프로젝트 정의서

## 프로젝트 개요

- 부동산 중개사 전용 CRM 및 생산성 도구
- 사용자: 비개발자 현직 5년차 공인중개사
- 목표: 실무에서 즉시 사용 가능한 도구

## 기술 스택

| 항목 | 내용 |
|------|------|
| 파일 구조 | 단일 HTML 파일 (`index.html`) |
| 인증/DB | Supabase (supabase-js v2) |
| 오프라인 | localStorage 백업 |
| 언어 | 바닐라 JS, 외부 라이브러리 없음 (차트는 Chart.js 예외 사용) |

## 비즈니스 모델

- **무료 — 개인 모드**: 혼자 사용, 본인 데이터만
- **유료 — 팀 모드 (추후)**: 대표가 결제, 팀원 초대, 데이터 공유/이관

## 데이터 구조 (Supabase 테이블)

| 테이블 | 설명 |
|--------|------|
| `organizations` | 사무소 (1인 또는 팀) |
| `profiles` | 사용자 (owner / member) |
| `clients` | 고객 (찾는 조건 `want_*`·회사 `company`·진행 단계 `stage` 포함) |
| `client_logs` | 고객 연락 기록·조건 변경 기록 (본인만) |
| `events` | 일정 |
| `contracts` | 계약 (임대 만기 `lease_end`, 만기 연락 완료 `lease_contacted_for` 포함) |
| `payments` | 수수료 |
| `transfers` | 이관 (팀 모드용) — 현재 미사용, 팀 모드 확장 시 사용 예정 (유지) |
| `properties` | 매물 |
| `property_photos` | 매물 사진 (매물 1건당 여러 장, 별도 테이블) |
| `contacts` | 전화번호부 (대량 연락처) |
| `announcements` | 공지사항 (사용 중) |
| `inquiries` | 문의 |
| `admin_users` | 관리자 계정 |
| `deletion_logs` | 삭제 로그 |
| `team_notices` | 팀 공지 |
| `photo_box` | 사진함: 폰에서 보낸 사진이 매물에 들어가기 전까지의 목록 (본인만) |
| `photo_box_access` | 사진함을 쓸 수 있는 계정 (앱에서 접근 불가) |
| `ai_access` | AI 기능을 쓸 수 있는 계정과 하루 한도 (앱에서 접근 불가) |
| `ai_usage` | AI 하루 사용 횟수 (앱에서 접근 불가) |

### properties 테이블 주요 컬럼

| 분류 | 컬럼 | 설명 |
|------|------|------|
| 기본 | `title` | 매물 제목 |
| 기본 | `property_type` | 매물 유형 (`office` / `oneroom` / `commercial` 등) |
| 기본 | `transaction_type` | 거래 유형 (`monthly` 월세 등) |
| 기본 | `address` | 주소 (지번주소 우선 저장) |
| 기본 | `status` | 매물 상태 (진행 중 / 완료 등) |
| 가격 | `price_sale` | 매매가 |
| 가격 | `price_deposit` | 보증금 |
| 가격 | `price_monthly` | 월세 |
| 가격 | `price_management` | 관리비 |
| 정보 | `area_pyeong` | 면적 (평) |
| 정보 | `floor_current` | 현재 층 |
| 정보 | `floor_total` | 건물 전체 층 |
| 정보 | `rooms` | 방 수 |
| 정보 | `bathrooms` | 욕실 수 |
| 정보 | `direction` | 향 |
| 정보 | `move_in_date` | 입주 가능일 |
| 정보 | `move_in_type` | 입주 유형 (즉시 / 협의 등) |
| 주차/엘베 | `parking_type` | 주차 유형 |
| 주차/엘베 | `parking_count` | 주차 가능 대수 |
| 주차/엘베 | `elevator` | 엘리베이터 유무 |
| 공유 | `show_lot` | 지번 노출하기 (기본 꺼짐) |
| 특이사항 | `notes` | 특이사항·메모 |

> `properties` 테이블에 `latitude`, `longitude` 컬럼 있음 (2026-05 추가).
> 매물 저장 시 카카오 지오코딩 좌표를 DB에 저장하며, localStorage(`crm5_prop_coords`)에도 병행 저장.
> 매물소개서 PDF 지도 표시 우선순위: DB 좌표 → localStorage 좌표 → 지도 미표시.
> 기기 간 PDF 지도 표시는 DB 좌표 기준.

---

## 핵심 기능

1. 일정 관리 (달력)
2. 고객 관리 (CRM)
3. 계약/수수료 정산
4. 수수료 비율 설정
5. 팀 일정 탭 (팀 모드, owner 전용)

## 일정 종류·색상 (중요 — 혼동 주의)

| event_type | 명칭 | 색상 |
|-----------|------|------|
| `inip` | 고객인입 | 회색 |
| `meeting` | 미팅 | 파란색 |
| `deposit` | **계약금** | **노란색** (금색) |
| `sign` | **계약서** | **주황색** |
| `balance` | 잔금 | 초록색 |
| `general` | 일반일정 | — |

- **계약서(`sign`)**: 계약 체결일 (주황색)
- **계약금(`deposit`)**: 계약금 받은 날 (노란색) — 계약서와 별개 항목
- 상단 카운트 집계: 고객인입·미팅·계약서·잔금 4종. **계약금은 카운트 제외**

---

## 데이터 흐름 원칙

- **로그인 상태** → Supabase 우선 저장 + localStorage 백업
- **비로그인 상태** → localStorage만 사용
- 데이터 추가/수정/삭제 시 양쪽 동기화
- **ID 타입**: Supabase = UUID 문자열, 로컬 = 숫자 (`uid.c++`)

### canUseCloud 판단 패턴 (표준)

```js
const canUseCloud = (
  typeof supabaseClient !== 'undefined' && supabaseClient !== null &&
  typeof currentUser !== 'undefined' && currentUser !== null &&
  typeof currentOrganization !== 'undefined' && currentOrganization !== null
);
```

---

## 데이터 소유·조회 기준 (중요)

### 조회 기준 요약

| 테이블 | 소유 성격 | SELECT 기준 |
|--------|----------|------------|
| `clients` | 개인 소유 | `user_id = currentUser.id` |
| `events` | 개인 소유 | `user_id = currentUser.id` |
| `contracts` | 개인 소유 | `user_id = currentUser.id` |
| `payments` | 개인 소유 | `user_id = currentUser.id` |
| `contacts` | 개인 소유 | `user_id = currentUser.id` |
| `client_logs` | 개인 소유 | `user_id = currentUser.id` (팀장·관리자도 조회 불가) |
| `properties` | **팀 공유** | `organization_id = currentOrganization.id` |

### 이유

- 조직 소속(`organization_id`)은 합류·내보내기로 언제든 변경됨
- 개인 데이터를 `organization_id`로 조회하면 **소속 변경 시 화면에서 사라짐** (데이터 유실이 아닌 조회 누락)
- 매물만 팀 공유 대상이므로 `organization_id` 기준 유지

### events 조회 권한(RLS)

| 조건 | 설명 |
|------|------|
| `user_id = auth.uid()` | 본인 일정 조회 (기본) |
| `am_i_owner()` + `profiles.organization_id = my_org_id()` | 팀장이 같은 사무소 팀원 일정 조회 (2026-11 추가) |

### 운영자(관리자) 권한 (2026-12-30, `supabase/operator_access.sql`)

- 관리자 계정도 **다른 회원의 고객·일정·계약·수수료·매물 내용은 볼 수 없다**. 이 표들에 `is_admin()` 조회 규칙을 다시 넣지 말 것
- 관리자가 보는 것: 회원 정보(`profiles`), 사무소, 문의, 공지, 회원별 **건수와 날짜**(`admin_member_usage()`), 서버 용량과 탈퇴 이유(`admin_service_status()`). 둘 다 `supabase/admin_member_usage.sql`, 관리자가 아니면 거절
- 자료를 못 불러오면 0으로 보여주지 않고 "불러오지 못했어요"와 다시 시도 버튼을 보여준다

### 관리자 화면 "오늘"과 "회원"

- 목적은 숫자 구경이 아니라 "누구에게 왜 연락할지". 새 항목은 보고 할 행동이 있을 때만 넣는다
- 손님 이름·전화번호·메모·일정 내용·주소·금액, 접속 시각은 서버 함수에서도 돌려주지 않는다. 날짜(하루 단위)와 건수만
- 회원 상태 기준은 `index.html`의 `ADM`에 모여 있다(추측으로 정한 시작값). 오래 안 씀(코드 이름 `left`, 30일 넘게 안 씀) → 새로 시작(고객 3명도 일정 3건도 안 됨) → 식어감(7일 넘게 안 씀, 또는 가입 14일이 지났는데 최근 14일 중 저장한 날이 4일 미만) → 잘 씀 순서로 처음 맞는 것 하나
- 오래 안 쓴 회원은 안 쓴 지 31~45일 사이에만 "오늘 챙길 회원"에 나온다. 운영자 본인과 탈퇴 대기 회원은 모든 집계에서 뺀다
- `profiles.updated_at`은 아무도 갱신하지 않으므로 활동 날짜로 쓰지 말 것. 마지막으로 쓴 날은 로그인·저장 기록에서 서버가 계산한다
- 저장한 날 수는 각 자료의 만든 날과 마지막 수정일로 세므로, 화면을 보기만 한 날은 빠진다
- Supabase 관리 화면의 소유자는 여전히 자료를 볼 수 있다. "운영자도 볼 수 없다"고 단정해서 안내하지 말 것

### organizations 조회 권한(RLS)

| 정책 | 조건 | 설명 |
|------|------|------|
| 같은 사무소 구성원 | `organization_id = my_org_id()` | 소속 사무소 정보 열람 |
| 본인 소유 | `owner_id = auth.uid()` | 본인이 owner인 사무소 |
| 팀장이 소속 팀원의 개인 사무소 | `am_i_owner()` + 팀원 `owner_id` 조건 | 내보내기 시 팀원 개인 사무소 접근 |
| 관리자 전체 | `is_admin()` | 전 사무소 열람 |

**삭제된 정책 — 절대 복구 금지**: `invite_code IS NOT NULL`
- 비로그인 포함 모든 사용자가 전체 사무소·초대코드를 조회할 수 있던 보안 구멍
- 대체 방식: `join_team()` DB 함수 (코드 확인과 합류를 한 번에 처리, invite_code 값은 미노출)

**교훈**: 팀원 소속(`organization_id`)을 클라이언트에서 직접 UPDATE하면, 변경된 행이 팀장의 SELECT 정책에서 사라져 RLS 403으로 막힘 → 소속 변경은 반드시 `SECURITY DEFINER` DB 함수로 처리

### organizations 관련 DB 함수

| 함수 | 역할 | anon 허용 |
|------|------|----------|
| `join_team(p_code text)` | 팀 합류: 코드 확인 · 소속 이동 · role=member · 매물 이전 | ✕ |
| `get_shared_link(p_token uuid)` | 공유링크(`/?s=`): 기간 안이면 매물 1건 + 사진 + 사무소명 + 담당자 명함 반환 | ✓ |
| `get_shared_property(p_id uuid)` | 예전 공유링크(`/?p=`), 2027-01-25까지 | ✓ |
| `delete_my_account(p_reason text)` | 바로 탈퇴: 본인 계정·데이터를 한 번에 삭제 (전부 성공 또는 전부 취소) | ✕ |
| `request_account_deletion(p_reason text)` · `cancel_account_deletion()` | 30일 뒤 삭제 신청 · 되살리기 | ✕ |
| `join_by_invite_code(code text)` | (미사용 — 실행 권한 회수, `join_team`으로 대체) | ✕ |
| `get_org_name(org_id uuid)` | (미사용 — 실행 권한 회수, `get_shared_property`로 대체) | ✕ |
| `separate_member_to_personal_org(target_member_id uuid)` | 내보내기(팀장)·팀 나가기(팀원 본인): 개인 사무소 조회/생성 · 소속 이동 · 매물 이전 | ✕ |

모두 `SECURITY DEFINER`(RLS 우회). `get_shared_property` 외에는 `authenticated` 역할만 호출 가능.

### profiles 소속·권한 보호 (2026-12 추가 — 절대 제거 금지)

- 트리거 `guard_profile_org_role`: 앱에서 `profiles.organization_id`·`role`을 직접 INSERT/UPDATE하면 거부
- 이유: 가입자가 스스로 남의 사무소 팀장이 될 수 있던 보안 구멍
- 소속·권한 변경은 반드시 `join_team()` / `separate_member_to_personal_org()`로만 처리
- 유일한 예외: 소속이 비어 있는 본인이 본인 소유 사무소를 처음 연결 (`createDefaultOrganization`)
- 트리거 함수의 `search_path`는 `public` 유지 (비우면 `my_org_id()` 등이 실패해 프로필 저장이 막힘)

### 사무소·탈퇴 기록·사진 보관함 보호 (2026-12-28 추가, `supabase/security_fixes_20261228.sql`)

- `organizations`: 앱에서는 이름·사업자번호·주소·전화·초대코드·updated_at만 수정 가능. `plan`·`max_members`·`owner_id`는 서버에서만 바꾼다. 생성은 본인 소유의 무료·1인 사무소만
- `organizations`에 앱이 고치는 칸을 새로 추가하면 `grant update (칸) ... to authenticated`도 필요
- `deletion_logs`는 `delete_my_account()`만 기록. 옛 `delete_user()`는 앱에서 호출 불가
- `property-photos`는 20MB, `avatars`는 5MB까지, 사진 형식만 허용
- 외부 프로그램(supabase-js 2.121.0, chart.js 4.4.0)은 CDN 대신 `lib/`의 고정된 파일을 쓴다. 올릴 때는 npm의 새 파일을 넣고 로그인·저장을 시험할 것

### properties 공개 조회 (2026-12 변경)

- **삭제된 정책 — 절대 복구 금지**: `anyone can view properties for sharing` (비로그인 사용자가 전체 매물 조회 가능)
- 공유링크는 `get_shared_property()`로 해당 매물 1건만 조회

### 사진 접근 규칙 (2026-12 변경)

- `property_photos` SELECT: 본인 사진 또는 본인이 볼 수 있는 매물의 사진만 (비로그인·타 사무소 조회 불가)
- Storage `property-photos`·`avatars`: 업로드·파일 목록 조회·아바타 수정/삭제는 본인 폴더(`{user_id}/...`)만
- **업로드 경로는 반드시 `{user_id}/`로 시작할 것** (아니면 업로드 거부)
- 버킷은 공개 상태 — 파일 주소를 아는 사람은 열람 가능 (공유링크 사진 표시에 필요)
- `property_photos` INSERT/UPDATE: **본인이 등록한 매물에만** 사진 추가·이동 가능 (같은 팀 팀원도 불가)

### 회원 탈퇴 (`deleteAccount`, 2026-12-30 변경, `supabase/account_deletion_grace.sql`)

- 회원이 고른다: **30일 뒤 삭제**(기본) 또는 **지금 바로 삭제**. 30일 보관은 회원이 고른 때만 한다(약관·처리방침에도 같은 내용이 있어야 함)
- 30일 뒤 삭제: 비밀번호 확인 → `request_account_deletion()` → 모든 기기 로그아웃. 자료는 그대로 두고 `account_deletions`에 1줄만 넣는다
  - 대기 중에 로그인하면 `checkPendingDel()`이 되살리기 화면(`#pendingDel`)을 띄우고 자료를 불러오지 않는다. 되살리기는 `cancel_account_deletion()`
  - 대기 중에는 매물 공유 링크가 닫힌다(`shared_property_json`). 되살리면 다시 열린다. 사무소 초대코드는 비워지고 돌아오지 않는다
  - 팀원은 먼저 "팀 나가기", 팀원이 있는 팀장은 먼저 내보내기를 해야 신청할 수 있다
  - 매일 04:17(한국 시간) 예약이 서버 기능 `purge-accounts`를 불러 기한이 지난 회원의 사진 파일 → 자료·계정 순서로 지운다. 실패하면 다음 날 다시 하고, 이틀 넘게 남으면 관리자 화면에 빨간 안내가 나온다. 예약은 공개 anon 키(legacy JWT)로 부르므로, 그 키를 끌 때는 예약도 고칠 것
- 바로 삭제: 비밀번호 확인 → 사진 경로 확보 → `delete_my_account()` → 사진 파일 삭제 → 로그아웃
- 자료를 지우는 코드는 `delete_member_data()` 한 곳뿐이다. **새 테이블에 회원 데이터를 저장하게 되면 여기에도 삭제를 추가할 것.** 새 보관함의 파일은 이름을 `{user_id}/`로 시작하게 하면 자동 삭제에 포함된다
- 관리자는 `admin_pending_deletions()`로 누가 언제 지워지는지만 본다. 탈퇴 이유는 이름과 함께 보여주지 않는다
### 저장·로그아웃 원칙 (2026-12 변경)

- 계약·수수료 저장(`_saveContract`)은 하나라도 실패하면 예외 → 창을 닫지 않고 실패 안내. **실패를 console에만 남기고 성공 메시지를 띄우지 말 것**
- 일정·고객 저장과 삭제도 서버에서 성공한 뒤에만 화면에 반영한다(`_insertEvent`·`_deleteRows`). 실패했을 때 PC에만 저장하지 말 것 (새로고침하면 서버 내용으로 바뀌어 사라짐)
- 고객 "모두 삭제"는 고객 → 계약 순서 (중간에 실패해도 계약·수수료가 먼저 사라지지 않게)
- 잔금 일정을 고치면 `_saveLeaseFromEvent`가 계약의 잔금일·고객·만기일을 서버에 함께 저장한다
- 로그아웃(`handleSignedOut`) 시 고객·일정·계약·매물·전화번호부와 `brokid_local_only`를 전부 PC에서 제거. 새 localStorage 데이터를 추가하면 여기에도 추가할 것
- 백업 파일은 일정·연락 기록·매물·전화번호부 포함. 하나라도 읽기에 실패하면 파일을 만들지 않고 실패로 안내한다 (불러오기 `importData`는 고객·일정·계약만 복원)

### team_notices 수정 규칙 (2026-12 변경)

- `updated_at` 컬럼 추가 (누락으로 공지 수정이 실패하던 문제 해결)
- UPDATE: 현재 팀장이 자기 사무소 공지만 가능, 다른 사무소로 이동 불가

### INSERT 규칙

- **개인 데이터** INSERT 시 반드시 `user_id: currentUser.id` 포함
- `properties` INSERT 시 `user_id`(등록자) + `organization_id`(팀 식별) 모두 포함

### 팀 통계 집계 기준

- `profiles WHERE organization_id = 현재조직` → 현재 소속 팀원 `user_id` 목록 추출
- `events WHERE user_id IN (팀원목록)` 으로 집계
- 내보낸 팀원은 `profiles`에서 빠지므로 통계에서 **자동 제외** (별도 처리 불필요)

### role 규칙

| 상황 | role 설정 |
|------|---------|
| 초대코드 합류 (`joinTeam`) | `member` |
| 내보내기 후 개인 조직 (`kickTeamMember`) | `owner` |
| 자진 탈퇴 후 개인 조직 (`leaveTeam`) | `owner` |
| 팀 내 일반 팀원 | `member` |

**owner 전용 기능**: 팀원관리 탭(`ttab-members`), 팀 일정 탭(`ttab-schedule`), 내보내기 버튼(`canKick`), `loadTeamMembers()`, `kickTeamMember()` — 모두 `role==='owner'` 가드

### 팀 일정 탭 (owner 전용)

- 팀장이 팀 전체 일정을 달력으로 확인하는 뷰 (`ttab-schedule`)
- **접근 가드 3중**: `switchTeamTab` → `renderTeamPage` → `loadTeamSchedule` 내부 각각 `!isOwner` 체크
- **조회 기준**: `profiles WHERE organization_id = 현재조직` → 팀원 `user_id` 목록 → `events WHERE user_id IN (목록)` (개인 데이터 규칙 준수)
- **표시 정보**: 시간·종류·담당자 이름만. 고객명·메모 등 상세는 **비공개** (select에 `event_time`, `event_type`, `user_id`만 포함)
- **필터**: 담당자 드롭다운 + 종류 드롭다운 — 두 필터 동시 적용, `_teamMemberMap`에서 팀원 목록 구성
- **달력 아래 박스 2개**
  - 당일 일정: 날짜 클릭 시 해당 날 일정 목록 (시간순, 건수 카운트, 필터 연동)
  - 당월 계약서·잔금: 현재 월의 `sign`·`balance`만 날짜순, 건수 카운트, 필터 연동

### 합류·내보내기 시 데이터 이전 범위

- **이전 대상**: `properties`(매물) organization_id만 새 조직으로 변경
- **이전 제외**: `clients`, `events`, `contracts`, `payments`, `contacts` — user_id 기준 조회이므로 이전 불필요

### 팀 합류·탈퇴 규칙

| 상황 | 합류 코드 입력창 | 합류 로직 |
|------|----------------|---------|
| `member` | 숨김 | 거부 |
| `owner` + 타 멤버 ≥ 1 | 숨김 | 거부 |
| `owner` + 혼자 (멤버 0) | 표시 (기존 동작) | 허용 |

- 멤버 수 판단: `profiles WHERE organization_id = 현재조직 AND id ≠ 본인` count
- UI(`renderJoinTeamSection`)와 로직(`joinTeam`) 양쪽에 이중 가드 적용
- `member`는 설정 화면 "팀 나가기" 버튼(`leaveTeam`)으로만 이탈 가능

### 자진 탈퇴 (`leaveTeam`)

- 팀원이 설정 > "팀 나가기" → 확인창 1번 → 탈퇴
- 결과는 `kickTeamMember`와 동일: 개인조직 분리, `role='owner'`, 매물만 분리
- 공통 함수 `_separateMemberToPersonalOrg(userId, userName)` 을 `kickTeamMember`·`leaveTeam` 양쪽에서 호출 (중복 구현 없음)

### 빈 조직 자동 정리 (`_cleanupEmptyOrg`)

- `joinTeam`(재합류) 직후 이전 조직이 완전히 비면 자동 삭제
- **삭제 조건 (모두 0일 때만)**: `profiles`·`properties`·`clients`·`events`·`contracts`·`contacts`·`inquiries` 전부 0건
- 하나라도 0 초과 → 삭제 안 함 (데이터 있는 조직은 자동 제외)
- 7개 테이블 `Promise.all` 동시 COUNT — 컬럼 없는 테이블의 쿼리 오류는 FK 없음으로 간주해 건너뜀
- `await` 없이 호출(best-effort) — 실패해도 합류·탈퇴 본 흐름 방해 없음

### 정산관리 개인 현황판

- 정산관리 탭에 "개인 현황판" 서브탭 추가 — 기존 정산 표는 유지하고 병렬 탭으로 분리
- **데이터 기준**: `events` 로컬 배열 (이미 `user_id = currentUser.id` 필터 적용 상태) — Supabase 재조회 없음
- **구성**
  - 기간 선택 버튼 (이번 달 / 올해 / 전체 / 연도·월 커스텀)
  - 요약 카드 5종: 고객인입·미팅·계약금·계약서·잔금
  - 월별 추이 막대 차트 (`personalBarCanvas`)
  - 계약 비중 도넛 차트 (`personalDonutCanvas`)
  - 전환 퍼널 (`personalFunnelWrap`)
- 팀 현황판(`renderTeamStats`)과 완전히 독립된 함수 — `renderPersonalStats`, `_drawPersonalBarChart`, `_drawPersonalDonutChart`

### 전환 퍼널 (`_renderFunnelHTML`)

- 고객인입 → 미팅 → 계약서 → 잔금 4단계 건수 + 단계 간 전환율(%)
- 분모가 0이면 전환율을 `'-'`로 표시 (0 나누기 방지)
- 공유 순수함수 `_renderFunnelHTML(inip, meeting, sign, balance)` — 개인(`renderPersonalStats`)·팀(`renderTeamStats`) 양쪽에서 호출
- **계약금(`deposit`)은 퍼널 4단계에서 제외** — 계약서(`sign`)와 별개 항목, 흐름 단계 아님
- **팀원관리 탭 퍼널 연동**: 담당자 드롭다운(`barChartMemberSel`) 변경 시 `_updateTeamFunnel(userId)` 호출 → 선택 팀원 기준으로 재계산. "전체" 선택 시 팀 합산 수치 사용

---

## 배포 / 인프라

| 항목 | 내용 |
|------|------|
| 호스팅 | GitHub Pages — 저장소 `dmstn369369-art/realestate-crm` |
| 도메인 | `brokid.kr` (CNAME 파일로 연결) |
| 배포 트리거 | `main` 브랜치에 push 시 자동 배포 (GitHub 내부 dynamic 워크플로우) |
| 빌드 설정 | Settings → Pages → Source: Deploy from a branch / main / /(root) |

### 배포 안 될 때 점검 순서

1. `githubstatus.com` — GitHub 전체 장애 여부 확인
2. Settings → Pages — 발행 상태(Source 설정) 확인. 이상 없으면 Source를 "None"으로 저장 후 다시 원복하면 트리거 재등록됨
3. Actions 탭 — `pages build and deployment` 워크플로우 실행 기록 확인
4. 계정 사용량(`github.com/settings/billing`) — 무료 계정의 경우 월별 빌드/대역폭 한도 확인

---

## 외부 연동

### 도로명주소 검색 API (행정안전부)
- 엔드포인트: `https://business.juso.go.kr/addrlink/addrLinkApi.do`
- 인증: 승인키 (`JUSO_API_KEY` 상수) — 값은 소스에만 보관, 문서에 기재 금지
- 용도: 주소 검색 결과에서 `admCd`, `lnbrMnnm`, `lnbrSlno` 등 건축물대장 조회용 코드 추출

### 건축물대장 조회 (Supabase Edge Function)
- Function 이름: `building-info` (코드 `supabase/functions/building-info/index.ts`). 코드를 고치면 Supabase에 따로 배포해야 한다
- **로그인한 회원만** 쓸 수 있다(그 밖에는 401). 대장 조회에는 하루 한도가 있어 남이 쓰면 회원이 못 쓰게 된다. 숫자가 아닌 코드는 거절한다(400)
- `only: 'title'`을 보내면 표제부만 조회한다(매물 창 자동 기입). 없으면 다섯 가지를 모두 조회한다(주소검색)
- 호출: `supabaseClient.functions.invoke('building-info', { body: { sigunguCd, bjdongCd, bun, ji } })`
- 인증: Supabase Secret `BLD_API_KEY` — Edge Function 내부에서만 사용, 클라이언트에 노출 금지
- 응답 형태: `{ title, recap, floor, expos, area }`
- **매물 창 자동 기입**(`_fillPropBldg`): 매물 창에서 주소를 고르면(사진함에서 자동으로 골라진 경우 포함) 표제부의 지상 층수를 총 층에, 승용+비상용 승강기 수로 엘리베이터 유·무를 채운다
  - 빈 칸만 채운다. 직접 넣은 값과 이미 저장된 값은 덮지 않는다. 주소를 바꾸면 자동으로 채운 값만 지우고 다시 찾는다
  - 부속건축물은 빼고, 한 지번에 건물이 여럿이고 값이 다르면 그 칸은 비워 둔다. 산 번지와 일반 번지를 구분한다(`mtYn`, `platGbCd`)
  - 실패하거나 20초가 넘으면 안내만 하고 매물 저장은 막지 않는다

### 카톡으로 고객 추가 (Supabase Edge Function + Claude API, 2026-12 추가, 3단계)
- Function 이름: `kakao-intake` (코드 `supabase/functions/kakao-intake/`, DB `supabase/stage3_kakao_ai.sql`). 코드를 고치면 Supabase에 따로 배포해야 한다 (`main` 반영으로는 바뀌지 않음)
- 모델: `claude-haiku-5-5`. 비밀 키는 Supabase Secret `ANTHROPIC_API_KEY`에만 보관
- **쓸 수 있는 사람**: `ai_access`에 등록된 계정만. 다른 계정·비로그인은 서버에서 거절(`ai_intake_allowed`). 버튼 숨김(`ai-on`)은 보기용일 뿐이다
- **하루 한도**: `ai_access.daily_limit`(기본 50, 한국 날짜 기준). AI를 부르기 직전에 `ai_intake_begin()`이 세고, AI가 실패해도 1회로 센다
- 새 고객을 저장하면(카톡으로 추가·직접 추가 모두) 달력에 `inip`(고객인입) 일정을 함께 만든다 (`_saveInipEvent`). 날짜는 창의 인입일 칸(`kk-inDate`·`c-inDate`, 기본 오늘, 미래 불가)을 따르고 `inquiry_date`와 이름 앞 날짜도 같다
- **저장하지 않는 것**: 카톡 원문은 DB·로그·localStorage 어디에도 남기지 않는다. 로그에는 글자량(토큰 수)과 오류 종류만 남긴다
- AI 결과는 제안일 뿐이고 `saveKakao()`에서 사람이 저장을 눌러야 등록된다. 노란 칸은 저장을 막지 않는다 (이름·전화번호가 비었을 때만 막음)
- **이름 앞에 붙일 말**(`datedName`·`showDatedName`, `.name-pre`): 카톡으로 추가(`kk`)·직접 추가(`c`)·일정 추가의 고객인입(`inip`)이 함께 쓴다. 날짜(인입일 6자리, 기본, 붙여 씀)와 직접 입력(한 칸 띄움, 비우면 안 붙음) 둘 중에 고른다(은수님 결정). 이름이 이미 날짜(5~6자리)나 같은 말로 시작하면 붙이지 않는다. 고른 것은 `brokid_name_pre`에 계정 id와 함께 이 브라우저에만 기억한다(손님 정보는 넣지 않음). 기존 고객 수정에는 없다. **이 칸 때문에 창이 길어지지 않게 한 줄을 지킬 것**(은수님 기준). 달력 칸에서는 `calName`이 날짜와 "N월손님"·"손님"을 빼고 보여준다
- 저장소가 공개이므로 지시문 예시에 실제 손님 정보를 넣지 말 것
- 다른 회원에게 열기 전에 개인정보처리방침부터 정리할 것

### 입력 창 (2026-12 추가)

- 고객·일정·계약·연락처·매물 창은 바깥 클릭·Esc·✕·취소로 닫을 때 `askClose(창 id)`를 쓴다. 연 뒤에 바뀐 내용이 있으면 "저장하지 않고 닫을까요?"를 묻는다. 저장·삭제가 끝난 뒤에는 `close…Modal()`을 바로 부른다
- 창을 열며 자동으로 채우는 값은 `_markForm(창 id)` **전에** 넣을 것. 뒤에 넣으면 바꾼 게 없어도 묻는다
- 계약 창은 적는 즉시 `contracts`를 바꾸므로, 저장하지 않고 닫으면 `_restoreContract()`가 되돌린다
- 새 일정의 시간은 빈칸이 기본이고 비우면 "종일"이다. 시간 없는 고객인입은 오늘 것도 지난 일로 본다 (`isPastEvent`)
- **전화번호 칸**은 `<input type="tel" data-phone>`로 만든다. 치거나 붙여넣는 동안 `phoneFmt`가 하이픈을 넣는다(02·지역번호·1588·0507 포함). 번호 두 개, 내선, 해외 번호는 적은 그대로 둔다
- 저장된 번호를 보여줄 때는 `telHtml`이나 `phoneText`를 쓴다. 하이픈 없이 저장된 번호도 하이픈을 넣어 보여주고, 저장된 값은 바꾸지 않는다. 고객 수정 창도 번호를 고치지 않았으면 원래 값으로 저장한다. 비교와 검색은 `_phoneKey`(숫자만)로 한다
- 일정·고객·연락처 창은 PC에서 한 줄 칸의 Enter로 저장한다(`ENTER_SAVE`). 메모 줄바꿈, 한글 조합 중, 손님 검색 칸, 휴대폰은 뺀다. 빠진 칸은 `needInput(칸 id, 안내)`로 알리고 그 칸으로 커서를 옮긴다
- 같은 전화번호 알림은 `showPhoneDup()` 하나를 직접 추가·고객인입·카톡으로 추가가 함께 쓴다. 알리기만 하고 저장은 막지 않는다
- 매물 저장(`saveProperty`)은 사진까지 올린 뒤 끝난다. 그동안 `_propSaving`으로 다시 저장·닫기·삭제를 막는다
- 새 사진을 일부 올리지 못하면(`uploadAllPhotos`가 실패한 수를 돌려줌) 알리고 창을 열어 둔다. 다시 저장하면 못 올린 사진만 올린다

### 사진함 (2026-12 추가)

- 폰 갤러리의 공유로 보낸 사진이 매물에 들어가기 전까지 머무는 곳. DB·보관함은 `supabase/photo_box.sql`, 화면은 `index.html`의 "사진함" 구역
- **쓸 수 있는 사람**: `photo_box_access`에 등록된 계정만, 자기 사진만. 다른 계정·팀장·팀원·관리자·비로그인은 서버(RLS)에서 거절한다. 메뉴 숨김(`box-on`)은 보기용일 뿐이다
- **보관함 `photo-box`는 비공개 유지 — 공개로 바꾸지 말 것.** 가리기 전 사진이 들어간다. 화면에는 1시간만 열리는 주소로 보여준다. 매물 사진 `property-photos`는 주소를 알면 누구나 볼 수 있으므로 사진함 용도로 쓰지 말 것
- **공유로 받기**: `app.webmanifest`의 `share_target` → `sw.js`가 기기(IndexedDB `brokid_photo_send`)에 넣고 `/?box=장수`를 연다 → `checkPhotoBox()`가 이어서 보낸다. 두 파일은 허용된 계정에서만 연결한다(`_pbInstallReady`)
- `sw.js`는 `/share-photos` 말고는 아무것도 건드리지 않는다. **화면이나 자료를 캐시하지 말 것** (main 반영이 늦게 보이게 됨)
- 보낼 때 긴 쪽 1920px JPG로 줄이고 사진 속 위치 기록은 빠진다. 찍은 시각이 1분 30초 넘게 벌어지면 다른 묶음으로 나눈다
- 사진 id는 기기가 정한다. 끊긴 뒤 다시 보내도 두 장이 되지 않는다
- 사진함에서 비우는 것은 매물에 저장된 것을 확인한 사진만(`_pbRemove`). 파일을 먼저 지우고 목록에서 뺀다
- 사진함은 최대 300MB(`PB_LIMIT`), 한 번에 100장(`PB_ONCE`, 넘으면 먼저 찍은 100장만. 안내 문구 `.pb-once`도 이 값을 따른다), 매물은 20장(`PB_MAX`, 매물 등록 창도 같은 값). 주간 사진 백업에는 들어가지 않는다

**편집창과 내 PC 저장** (`#photoEdit`, `_pe`, `_pix*`)
- 배치와 밝기·모자이크·크리스탈·수평 계산은 기존 PC 프로그램(매물사진정리)과 같다. 숫자(`_pixY`, `_pixPower`, `_pixCell`)를 바꾸면 예전 사진과 느낌이 달라진다
- **원본은 바꾸지 않는다.** 편집은 `photo_box.edits`에 기록(`br`, `ang`, `ops`, `flip`, `rot`)만 남기고, 저장할 때 `_pbFinal`이 새 사진을 만든다. 매물에 넣는 모든 길은 `_pbFinal`을 거쳐야 가리기가 빠지지 않는다
- **돌리기·반전**(`peTurn`, `_pixTurn`): 밝기 → 가리기 → 수평 → 좌우 반전(`flip`) → 90도 돌리기(`rot`) 순서로 맨 끝에 한다. 가리기 좌표는 늘 원본 기준이라 돌려도 바꾸지 않고, 마우스 자리만 `_peToBase`가 거꾸로 셈한다. 상하 반전은 반전과 180도 돌리기로 기록한다. 고른 사진이 여러 장이면 모두 돌린다
- 바꾼 내용은 `_peSync`가 1초쯤 뒤 서버에 남긴다. 편집창에서 지운 사진은 감춰 두었다가 닫거나 저장할 때 `_pePurge`가 지운다(그 전에는 "한 단계"로 되살림)
- 내 PC 저장은 크롬·엣지의 PC에서만 된다(`_pePcOk`). 폴더는 그 PC의 IndexedDB `brokid_photo_dir`에, 설정은 localStorage `brokid_photo_edit`에 둔다
- PC 폴더 모양: 고른 폴더 / 날짜(12.26) / 이름 / `01_날짜_시각.jpg`, 그 안에 `원본`(가리기 전 사진과 `brokid.json` 편집 기록), 두 크기를 다 고르면 `큰사진`. "다시 열기"는 `brokid.json`이 있는 폴더만 연다
- **순서는 PC 저장(크기 확인) → 매물 저장 → 사진함에서 비우기.** 하나라도 실패하면 그 사진은 사진함에 남긴다. "새로 바꾸기"는 전에 브로키드가 저장한 파일만 지운다
- 매물에 넣을 때 같은 파일이 이미 있으면 **지금 편집한 모습으로 덮어쓴다**. 건너뛰면 끊긴 전송이 남긴 가리기 전 사진이 공개될 수 있다
- 사진함 목록과 크게 보기는 편집한 모습을 보여준다(`_pbLook`). 비공개 주소는 50분이 지나면 새로 받는다(`_pbSign`)
- 휴대폰 일정관리 맨 위의 "사진 올리기"(`.btn-photo`)는 사진함이 허용된 계정(`body.box-on`)에만 보인다. 고르면 `addToPhotoBox`가 사진함으로 옮겨 진행을 보여준다
- **PC(769px부터)는 목록 없이 편집창이 사진함 화면 안에 바로 나온다**(`_pePlace`, `.pe-in`). 폰은 목록이 나오고 "편집창 열기"로 연다. `#photoEdit`은 하나뿐이고 자리만 옮긴다
- 다른 메뉴로 가면 `leavePhotoBox`가 고친 것을 남기고 지운 사진을 실제로 지운다. 편집 중에도 20초마다 다른 기기의 변경을 읽되, 그사이 고친 것이 있으면(`_pb.rev`) 새 사진만 더한다
- 사진함에서 새 매물로 등록하면 폴더 이름의 지번(`_pbLot`)으로 주소를 바로 조회한다. 결과가 하나일 때만 자동으로 고른다(같은 동 이름이 여러 구에 있음). `3000.280.20`은 보증금·월세·관리비(만원, `_pbPrice`), `2층`은 해당 층(`_pbFloor`)에 넣는다. 날짜로 보이는 숫자와 지하층은 넣지 않는다
- 여러 장 고르기: 폰은 꾹 누른 채(0.35초), PC는 바로 끌기(`_pbDrag*`). 한 묶음 안에서만 고른다
- 편집창 사진 줄(`#peStrip`)의 양옆 버튼은 보이는 만큼 넘기기만 하고 고른 사진은 바꾸지 않는다. 더 볼 사진이 없는 쪽과 끌어 옮기는 동안에는 숨긴다

### 퀵 카메라 "매물 찍기" (2026-12-31 추가)

- `/?cam=1`로 열거나 첫 화면·사진함의 "매물 찍기"를 누르면 카메라가 열린다. 코드는 `index.html`의 "퀵 카메라" 구역(`_cam`, `#cam`). DB와 서버 규칙은 바꾸지 않았다
- **화면(은수님이 고른 배치)**: 위에 닫기·매물 번호, 사진 위 3x3 격자, 아래에 격자 켜고 끄기, 배율(.6·1·2·3), 밝기, 왼쪽 동그란 사진은 "오늘 찍은 매물", 오른쪽 동그라미는 "다음". 버튼을 늘리지 말 것
- **번호**는 카메라를 열 때마다 1부터 센다. 묶음은 번호가 아니라 `group_id`로 나뉘므로 섞이지 않는다. "오늘 찍은 매물"(`_camDay`)은 오늘 찍어 사진함에 있거나 아직 보내는 중인 묶음을 시각으로 보여주고, "이어 찍기"(`camContinue`)는 그 묶음에 더한다. PC에서 비운 묶음은 사라진다. 줄은 처음 찍은 시각이 늦은 것부터 보이고, 오른쪽 위 "사진함"(`camToBox`)은 카메라를 닫고 사진함을 연다. 이때 `history.state.camList`를 남겨 사진함에서 뒤로가기하면 찍은 내역으로 돌아오고, 찍던 매물과 번호도 이어진다. **카메라 아이콘으로 켰으면**(`_cam.icon`: `?cam=1`인데 `history.state.brokid`가 없음) 뒤로·앞으로의 붙잡는 칸을 만들지 않아, 카메라에서 뒤로가기하면 앱이 꺼진다. 내역이나 큰 사진을 볼 때만 한 칸을 둔다(`_camHold`). ✕를 누르면 `_camIn`이 보통 상태로 되돌린다. 첫 화면의 "매물 찍기"는 맨 위 "사진 올리기" 옆에 있다
- **찍는 방식**: `ImageCapture.takePhoto`(`_camStill`)를 먼저 쓴다. 영상 장면(`createImageBitmap(video)`)보다 어두운 곳이 덜 거칠다. 안 되면 미리 잡아 둔 영상 장면을 쓰고, 두 번 이어서 안 되면 닫을 때까지 영상 장면만 쓴다. 찍는 동안 미리보기가 멈추므로 새 장면이 나온 뒤에(`_camFresh`) 다시 찍을 수 있다
- **배율과 밝기**(`_camSet`): 폰 카메라가 줌을 받으면 그것을 쓰고, 못 받으면 화면에서 키우고 저장할 때 같은 만큼 자른다(`_cam.soft`). 밝기는 `exposureCompensation`을 알려주는 폰에서만 버튼이 보인다. 배율 단추는 정해진 배율(.6·1·2·3)로만 간다. 세부 배율은 사진 화면을 두 손가락으로 벌리거나 오므려 0.1배씩 바꾸고(최대 10배), 바꾸는 동안 눈금(`#camDial`, 끌 수도 있음)과 노란 숫자가 보이고 2초 뒤 사라진다. 정해진 배율이 아니면 숫자는 작게 남는다. 다른 렌즈로 넘어가는 것은 손을 뗀 뒤에 하고, 앞 렌즈를 꺼야 다음 렌즈가 켜지므로 그 사이는 마지막 장면(`#camHold`, `_camFreeze`)으로 덮는다. 끄기 전 배율과 밝기는 `brokid_cam_set`에 기억해 다음에 그대로 켠다(번호와 묶음은 이어지지 않음)
- 쓸 수 있는 사람은 사진함과 같다(`_pbOn`). 로그인 전이면 로그인 창을 띄우고, 로그인하면 카메라로 이어진다. 카메라가 열려 있는 동안 주소에 `?cam=1`을 남겨, 폰이 화면을 새로 열어도 카메라로 돌아온다
- `app.webmanifest`의 `shortcuts`가 아이콘 꾹 누르기 메뉴를 만든다. 아이콘은 `icon-cam-96·192·512.png`. `id`·`start_url`·`scope`는 바꾸지 말 것(이미 설치한 폰과 갤러리 공유가 끊길 수 있음)
- **새 업로드 코드를 만들지 말 것.** 찍은 사진은 `_pbShrink`로 줄여 `raw:true`와 `group`·`order`·`taken`을 미리 정해 `_pb.queue`에 넣는다. `group`이 있으면 `_pbGroup`(1분 30초 나누기)이 건드리지 않는다. `raw` 사진은 `_pbCap`에 걸리지 않으므로 100장 한도는 `camShot`이 "아직 못 보낸 사진" 수로 센다. 20장이 넘으면 알리기만 한다
- 방금 찍은 사진 지우기: 아직 전송 목록에 있으면 `kill` 표시만 하고, `sendPhotoBox`가 서버에 남았을지 모르는 파일과 줄까지 지운다
- 전송이 실패하면 5·15·30·60초 간격으로 스스로 다시 보낸다(`_pb.retry`, 사진함이 가득 찼을 때는 빼고). 한 장이 90초 넘게 멈추면 끊고 다시 보낸다
- 카메라로 찍은 사진은 폰 갤러리에 남지 않는다. 보내기 전에 로그아웃하면 지워진다. 캐시가 없으므로 인터넷 없이 새로 열 수는 없다
- 화면을 닫거나 다른 앱으로 가면 카메라를 끄고, 돌아오면 다시 켠다. 폰 회전을 잠그고 눕혀 찍어도 `_camTurn`이 돌려서 저장한다
- **렌즈**(`_camBacks`): 안드로이드 크롬은 번호가 큰 렌즈부터 알려줘서 `facingMode`로 켜면 갤럭시에서 광각이 켜진다. 1배는 뒤쪽 렌즈 중 번호가 가장 작은 것, .6은 그다음 것으로 고정한다. 렌즈 이름은 카메라를 허락한 뒤에만 보이므로 처음 한 번은 켠 뒤에 바꿔 켤 수 있다
- **격자와 수평계**는 한 버튼으로 켜고 끄며 `brokid_cam_grid`에 기억한다. 수평계는 `devicemotion`으로 그리고(`_camTilt`) 1도 안이면 초록색, 폰이 바닥을 향하면 숨긴다
- **가로로 들기**: 폰 회전을 잠근 채 옆으로 들면 `#cam[data-turn]`이 바뀌어 버튼 그림과 글자가 돌고, 밝기 막대와 안내가 든 사람이 보는 아래쪽으로 간다. 회전을 안 잠갔으면 가로 배치(미디어 쿼리)를 쓴다
- **눌러서 초점**(`_cam.aim`, `_camPoint`): `pointsOfInterest`로 초점과 밝기를 맞출 곳을 준다. 크롬은 좌표를 센서 방향으로 받아서 안드로이드에서는 돌려서 준다. 한 장 찍으면 자동 초점으로 돌아간다. 못 받는 폰이면 알려주고 자동 초점만 쓴다
- **묶음 이름**은 카메라가 정하지 않는다(빈칸). 폰의 층·가격 입력은 은수님 요청으로 없앴다. 층·가격은 PC 편집창 이름 칸에 적으면 `_pbFloor`·`_pbPrice`가 읽어 새 매물에 넣는다. 이어 찍으면 그 묶음의 이름을 새 사진에도 쓴다
- **자동 보정**(`edits.au`, `_pixTone`): 카메라로 찍은 사진만 `au:1`로 들어간다. 갤러리에서 보낸 사진은 꺼져 있다. 원본 파일은 그대로이고 보여주거나 저장할 때 계산하므로 PC 편집창의 "자동 보정"에서 매물마다 끄고 켤 수 있다. 자동 보정한 사진에는 마지막에 쓴 밝기를 자동으로 넣지 않는다(두 번 밝아짐)
- **기본 밝기**: `_camSet`이 밝기 막대 값에서 0.3을 빼고 찍는다. 창밖이 덜 날아가게 하려는 것이고, 막대는 0이 가운데다
- **근처 주소 추천과 PC "주소 확인"은 없앴다**(2026-12-31 은수님). 위치를 묻지 않는다. 그 전에 `논현동 20-10 근처`가 붙은 묶음이 남아 있을 수 있어, `_pbLot`은 `근처`가 붙은 지번을 주소로 읽지 않는다
- **정리는 대부분 사무실 PC에서 한다(은수님).** 새 정리 기능은 폰이 아니라 PC 편집창에 먼저 넣을 것

### 매물 공유와 지번 노출 (2026-12 추가)
- **지번 노출하기**(`properties.show_lot`, 기본 꺼짐, DB `supabase/property_show_lot.sql`): 매물 창과 공유 창의 체크란이 같은 값이다. 공유 창에서는 누르는 즉시 저장하고, 매물을 올린 사람만 바꿀 수 있다
- 꺼져 있으면 손님에게 주소는 동까지만, 제목 속 지번은 빼고 보인다. **링크를 연 화면은 서버(`get_shared_property`)에서 빼고 보낸다**. 화면에서만 가리면 손님이 지번을 알아낼 수 있다. 규칙은 서버의 `mask_lot_address`·`mask_lot_title`과 화면의 `_maskAddr`·`_maskLot`이 같아야 한다
- 제목 속 금액(3000.280.20)은 체크와 상관없이 손님 화면에서 뺀다. 저장된 제목과 주소는 바꾸지 않는다. 특이사항에 직접 적은 지번은 가리지 않는다
- 지번을 숨기면 지도는 핀 없이 동네만 보인다
- **링크 보는 기간**(`property_share_links`, DB `supabase/property_share_links.sql`): 공유 창에서 3일·10일·30일·제한 없음을 고른다. 창을 열거나 기간을 바꿀 때마다 새 링크(`/?s=토큰`)가 1줄 생기고, 서버가 만든 날부터 세어 마지막 날 밤 12시(한국 시간)에 닫는다(`get_shared_link`). 같은 매물이라도 링크마다 기간이 따로다
- 링크 표는 회원이 넣기만 할 수 있고 읽거나 고칠 수 없다. 내가 볼 수 있는 매물의 링크만 만들 수 있다
- 예전 링크(`/?p=매물번호`)는 이미 보낸 것만 2027-01-25까지 열린다(`get_shared_property`). 매물 번호는 사진 주소에도 들어 있으므로 이 길을 다시 열면 기간이 뚫린다
- 손님에게 보내는 칸을 늘리거나 줄일 때는 `shared_property_json` 한 곳만 고친다
- 매물소개서 PDF도 같은 체크를 따른다. 지번을 숨긴 PDF에는 정확한 좌표를 넣지 않는다(약 1km 단위로 뭉갬)
- **카톡으로 보내기**(`shareKakao`): 카카오 공유 SDK 2.8.4의 피드 카드. 사진은 `display_order`가 가장 앞인 대표사진, 사진이 없으면 글만 보낸다. 표는 5줄까지. 창을 열 때 SDK와 사진을 미리 준비한다(누른 뒤에 기다리면 브라우저가 카톡 창을 막는다)
- 카카오 개발자 콘솔에 `https://brokid.kr`이 JavaScript SDK 도메인과 제품 링크 관리의 웹 도메인에 등록돼 있어야 한다

### 카카오 지도 SDK
- SDK URL: `//dapi.kakao.com/v2/maps/sdk.js?appkey=...&libraries=services&autoload=false`
- 인증: JavaScript 키 (`KAKAO_JS_KEY` 상수) — 값은 소스에만 보관, 문서에 기재 금지
- 허용 도메인: `brokid.kr` (카카오 개발자 콘솔에 등록 필요)
- 초기화: `autoload=false` → `kakao.maps.load(callback)` 명시 호출 필요

---

## 주의사항

### ID 타입 혼용 문제
- Supabase UUID(문자열)와 로컬 ID(숫자)는 `===` 비교 시 불일치 발생
- HTML `onclick` 속성에 ID를 넣을 때는 반드시 따옴표로 감쌀 것: `onclick="fn('${c.id}')"`
- 함수 진입부에서 ID 정규화 처리 필요 (UUID면 문자열 유지, 숫자형 문자열이면 parseInt)

### 함수 연관성
수정 시 반드시 연관 함수 동반 확인:

```
saveClient ↔ openClientModal ↔ deleteClientFromModal
saveEvent  ↔ (고객인입 시 clients에도 저장)
일정 / 계약 / 수수료 → 모두 clients.id로 연결됨
```

### 지도-건축물대장 네트워크 경합
- 카카오 SDK 로드·지오코딩 요청과 건축물대장 Edge Function 호출이 동시에 발생하면 대장 조회가 10초 이상 지연되는 현상 확인 (2026-05)
- 해결 패턴: 주소 선택 시 지도 렌더링을 2.5초 타이머로 지연 예약 → 건축물대장 조회 버튼 클릭 시 타이머 즉시 취소 → 조회 완료 후(`finally`) 지도 렌더링 순서로 분리
- 추가로 주소검색 페이지 진입 시 SDK를 미리 조용히 사전 로딩(`_loadKakaoSdk(() => {})`)해 실사용 시점의 경합을 최소화
- 관련 함수: `_scheduleMapRender()`, `renderJusoMap()`, `_loadKakaoSdk()`, `fetchBuildingInfo()`

### 매물 데이터 누락 주의
- 매물 모달에서 데이터를 불러올 때 **모든 컬럼을 명시적으로 누락 없이 읽을 것**
  - 과거 `parking_type`, `parking_count`, `elevator` 등이 빠진 채 저장/표시된 사례 있음
  - 매물소개서 PDF 생성 시에도 위 컬럼이 전부 포함되는지 반드시 확인
- 매물소개서 지도(PDF 내 카카오 지도): DB(`properties.latitude/longitude`) 우선 → 없으면 localStorage(`_loadPropCoords`) → 없으면 지도 미표시
  - 관련 함수: `_savePropCoords()`, `_loadPropCoords()`, `_deletePropCoords()`

### 개인 일정관리 달력 표시

- 달력 칸 라벨 형식: `"종류 고객명"` (종류만 색 글자, 고객 연결 없으면 종류만, 고객인입은 `"인입"`으로 줄임)
- 고객명 앞에 붙은 인입일(`261203홍길동`)은 달력 칸에서만 뺀다(`calName`). 저장된 이름, 목록, 상세, 마우스를 올렸을 때의 설명에는 그대로 보인다
- **일반일정(`general`)**: 제목(`title`)만 표시, 비어 있으면 `"일반일정"`
- 폰(768px까지)에서는 날짜를 눌러도 일정 추가 창(`quickPop`)을 띄우지 않는다. 달력 아래 칸이 그날 일정으로 바뀌고 추가는 그 칸의 "+ 추가"로 한다. PC는 창을 띄운다
- **공휴일**: `holidayName(ds)`가 계산(2023~2040년, DB·외부 조회 없음). 개인·팀 달력 모두 날짜를 빨갛게 표시. 임시공휴일·선거일은 발표되면 `EXTRA_HOLIDAYS`에 한 줄 추가
- 이 규칙은 개인 달력(`drawCal`)에만 적용. 팀 일정 달력은 별도 규칙 사용

### 화면 디자인 (2026-12 새 디자인)

- 색은 `index.html` 맨 위 `:root` 변수로만 정한다. `--gold` 계열은 이름만 옛것이고 실제로는 강조색(파란색)이다
- 일정 색은 세 가지: `--c-종류`(글자), `--c-종류-dim`(배경), `--c-종류-dot`(점·막대)
- 글꼴은 `var(--font)`(Pretendard). 모양은 스타일 끝부분 "새 디자인" 구역, PC 전용은 `@media(min-width:769px)`
- 입체감(버튼 두께, 떠 있는 카드)은 스타일 맨 끝 "입체감" 구역에만 있다. 이 구역을 지우면 평평한 화면으로 돌아간다
- 휴대폰(768px 이하)은 고객 목록과 전화번호부만 새 배치이고 나머지는 색·글꼴만 바뀐 예전 배치. 매물소개서 PDF(`generatePropertyPDF`)는 옛 디자인 유지
- 화면에 이름·메모 등 입력값을 넣을 때는 반드시 `escHtml()`을 거칠 것

- **전화번호부**(`_contactRowHtml`): 표 하나를 PC는 그대로, 휴대폰은 CSS로 이름·구분 / 번호 / 메모와 전화 버튼(`.ct-call`)으로 바꿔 보여준다. 휴대폰에서는 메뉴를 "매일 쓰는 메뉴"로 올리고(`order`) 파일 등록 버튼(`.ct-file`)을 숨긴다
- 메뉴를 옮기면 새 화면은 맨 위부터 보인다(`go`). 휴대폰의 고객·매물·정산·전화번호부 검색칸은 한 줄을 다 쓴다

### 작게 보기 (2026-12 추가)

- 설정 맨 위 스위치로 켜고 끈다. 기본은 꺼짐. 켜짐 여부는 그 브라우저의 localStorage `brokid_compact`에만 저장(DB·계정과 무관)
- 켜면 `<html>`에 `compact` 클래스가 붙는다. 모양은 스타일 맨 끝 "작게 보기" 구역에만 있고, 769px 이상에서만 적용. 휴대폰 배치·매물 공유 페이지·매물소개서 PDF는 그대로
- 너비 최대 1280px(넓은 모니터는 가운데에 창처럼 표시), 1020px 이하에서는 메뉴가 아이콘 위주로 줄어듦
- 새 화면이나 창을 만들면 작게 보기를 켠 상태에서도 확인할 것

### 오늘 할 일 화면 (2026-12 추가)

- 일정관리 오른쪽(`renderSide`): 연락할 손님 → 그날 일정 → 임대 만기 → 이달 계약·잔금(접힘). 오늘은 지난 일정을 접고, 다음 약속에 남은 시간을 표시. 연락은 위 목록에 있으므로 오늘 일정에서는 뺀다
- 창 너비 1081px 이상(작게 보기는 769px 이상)에서 달력이 화면 아래까지 찬다. `drawCal`이 칸 높이에 들어가는 만큼만 일정을 보여주고 나머지는 `+N건`. 너비 기준은 스타일과 `_calFills()`가 같아야 함
- 달력의 일정을 누르면 `openEventDetail(id)`(보기·삭제·연락함), 빈칸을 누르면 일정 추가. 휴대폰은 예전 배치이고 카드를 누르면 상세
- **되돌리기**(`showUndo`): 일정·연락·고객 삭제는 화면에서 먼저 감추고 7초 뒤에 서버에서 지운다. 그 전에 창을 닫거나 로그아웃하면 지워지지 않고 남는다. 서버 삭제가 실패하면 다시 보여준다. 지운 뒤 복구하는 방식은 쓰지 말 것 (고객을 지우면 DB가 연락 기록도 함께 지움)
- 감춘 항목과 이어진 내용을 저장하는 함수는 먼저 `commitUndo()`를 부른다 (`saveEvent`, `saveContractFromModal`)
- 단계 변경은 바로 저장하고, 되돌리면 이전 값(비어 있으면 "자동")으로 다시 저장한다
- 전화번호는 `telHtml(번호)`로 표시한다. 휴대폰은 전화 걸기, PC는 복사
- **연락처 저장**(`saveContactHtml`→`saveToPhone`): 고객 상세와 일정 상세의 번호 옆에만 둔다(목록에는 넣지 않음). 폰은 연락처 파일(`vCard`) 받기, PC는 폰으로 비추는 QR(`#mQr`). 이름과 번호만 담고 메모·조건은 넣지 않는다. 숫자가 9자리보다 적으면 버튼이 없다. QR은 `qrMatrix()`가 이 화면 안에서 만든다. 손님 번호를 바깥 QR 서비스로 보내지 말 것

### 화면 다듬기 (2026-12 추가)

- **금액 단위**: 입력과 표시는 모두 만원이다. 저장 단위는 그대로 다르다. `contracts`(보증금·월세·관리비)와 `payments.amount`는 **원**, `clients.want_*`와 `properties.price_*`는 **만원** 정수
  - 계약·수수료 칸(`data-money="won"`)은 `wonToMan`으로 보여주고 `manToWon`으로 저장한다. 만원으로 나누어떨어지지 않으면 소수(123.4567)로 보여줘 1원도 바뀌지 않는다
  - 고객·매물 칸(`data-money="man"`)은 소수점이 있으면 `moneyOk`가 저장을 막는다
  - 화면 표시는 원 단위 값이면 `wonText`, 만원 단위 값이면 `manText`. 매물 카드와 소개서는 예전 `formatKoreanPrice` 그대로
  - 엑셀용 백업 파일의 계약·수수료 금액은 원 단위 그대로이고 제목에도 (원)으로 적는다
- **파란 버튼**(`btn-gold`)은 화면과 창마다 하나만. 고른 기간·분류는 `btn-on`(진한 회색), 연락 버튼은 `btn-done`(초록 테두리)
- 메뉴는 매일 쓰는 것(일정·고객·매물·알림)과 가끔 쓰는 것으로 나눈다. 로그아웃은 왼쪽 아래 이름 옆(`#sfLogout`, 휴대폰은 ☰ 메뉴 안)
- 일정 색은 왼쪽 띠와 종류 이름에만 쓴다. 배경은 색을 넣지 않는다
- 안내(`toast`)는 글 길이에 따라 4~7초. 서버 오류는 `errText(err)`로 쉬운 말로 바꾸고 원문은 console에 남긴다. 로그인·가입 안내는 예전 그대로
- 일정 추가 창의 손님 검색(`filterClientDropdown`): 최근에 들어왔거나 일정·연락을 등록한(`at`) 손님이 먼저, 검색하면 이름 → 전화번호 → 메모 순, 끝난 손님은 맨 아래. 맞는지는 `clientMatch`가 정하고 고객 목록 검색도 함께 쓴다

### 중개보수 계산 (2026-12-29 추가)

- 정산관리의 "중개보수계산" 탭(`renderFeeCalc`), 계약 창의 "중개보수 참고"(`renderContractFee`), 계약 목록의 한 줄(`contractRateHtml`)이 같은 계산(`feeBase`·`feeLimit`·`feeAmount`)을 쓴다
- **보기만 하는 값이다**(은수님 결정). 요율과 계산 결과를 계약·수수료·내 정산에 넣거나 저장하지 않는다. 계약 창의 이 칸은 `_formState`에서 빼서 닫을 때 묻지 않는다
- 요율표는 `FEE_HOME`(주택)·`FEE_FLAT`(업무용·상가, 주거용 오피스텔), 조례 목록은 `FEE_ORD`, 확인한 날짜는 `FEE_CHECKED`. 공인중개사법 시행규칙 제20조·별표 1·2와 16개 시·도 조례를 국가법령정보센터에서 확인했고 주택 요율은 모두 같았다. 법이나 조례가 바뀌면 네 가지를 함께 고칠 것
- 목록은 고객 유형으로 종류를 정한다(사무실·상가 → 업무용, 주거 → 주택). 고객 유형이 매매이거나 고객이 없으면 목록에 보여주지 않는다. 주거용 오피스텔은 계약 창에서 직접 골라야 한다
- 매매 계약은 보증금 칸의 금액을 매매가로 본다. 받은 수수료는 부가세 별도 금액으로 보고 비교한다
- 한도를 넘는 금액은 문구 복사를 막는다
- **부가세 계산**(`renderVat`): 뺀 금액과 포함 금액 중 한쪽을 적으면 다른 쪽을 채운다. 저장하지 않는다
- **만원/원 버튼**(2026-12-31, 은수님 결정): 계약 창(`setContractUnit`)과 부가세 계산(`setVatUnit`)에만 있다. 보여주는 단위만 바꾸고 값은 늘 원이다. 열 때는 늘 만원. 이 칸들은 `readMoney`·`showMoney`로만 읽고 쓴다(`manToWon`을 바로 쓰면 원 단위일 때 1만 배가 된다)
- **원천징수**(`settings.withhold`, 내 정산 비율 창): 켜면 `calcMyShare(수령 내역)`이 모든 화면의 내 정산에서 뺀다. 세율은 받은 날로 정한다: 2026년까지 3.3%, 2027년부터 2.2%(`isNewTax`). 합계 금액만 넘기지 말고 날짜와 함께 넘길 것
- 정산 비율, 원천징수, 알림 설정은 브라우저에 계정마다 따로 저장한다(`saveSettings`, `crm5_settings_계정id`). `KEY.settings`에 바로 쓰지 말 것

### 불러오기 실패 안내 (2026-12 추가)

- `loadDataFromSupabase(keys)`는 7가지(`LOAD_KEYS`)를 따로 읽는다. 하나가 실패해도 나머지는 반영하고, 못 읽은 것은 `_loadFail`에 적어 화면 위 안내 띠(`#loadNotice`)로 알린다. **실패를 console에만 남기고 "불러왔어요"라고 안내하지 말 것**
- **1,000건 한도**: 서버는 한 번에 1,000건까지만 주고 `.limit(10000)`으로도 늘어나지 않는다. 계속 쌓이는 목록은 `_fetchAll`로 끝까지 읽고 순서 끝에 `.order('id')`를 붙일 것. 일정이 잘리면 앞으로의 약속이 안 보이고 계약과 잔금 일정의 연결도 끊긴다
- 못 읽은 목록은 화면과 PC 저장본을 그대로 둔다. 빈 목록으로 덮어쓰지 말 것. 불러오는 동안 새로 저장한 항목도 남긴다
- 로그인 직후 프로필·사무소 조회가 실패하면 `office`로 적고 `handleSignedIn`부터 다시 한다
- 다시 불러오기(`retryLoad`)는 못 읽은 것만 다시 읽는다. 자동은 5초·15초·45초 뒤와 인터넷이 다시 연결될 때. 저장 중이거나 삭제 되돌리기를 기다리는 동안에는 미룬다. 30초 동안 답이 없으면 실패로 본다
- 목록이 비었을 때의 문구는 `_emptyText(키, 문구)`를 거친다
- **계약 보호**(`contractBlock`): 계약·일정·수수료 중 하나라도 못 읽었거나 읽는 중이면 계약 창 열기·저장, 잔금 일정 저장, 고객 삭제, `syncContractsFromEvents`를 막는다. 안 막으면 같은 계약이 또 생기거나 잔금 일정과의 연결이 서버에서 끊긴다
- 고객 목록을 못 읽은 동안 새 손님 저장은 `_okNewClient()`로 한 번 물어본다 (같은 번호 알림이 동작하지 않으므로)

### 뒤로·앞으로 버튼과 로그인 문구 (2026-12-30 추가)

- 브라우저의 뒤로·앞으로는 본 메뉴를 오간다(`_nav`, `go()`의 `_navPush`). 주소는 바꾸지 않고 `history.state.brokid`(칸 번호)만 쓴다. `replaceState`를 쓸 때는 `history.state`를 그대로 넘길 것 (null을 넣으면 칸 번호가 사라짐)
- 0번 칸은 나가기 전에 한 번 붙잡는 자리: "한 번 더 누르면 나갑니다"를 알리고, 4초가 지나거나 화면을 누르면 다시 붙잡는다. 사이트를 연 뒤 아무것도 누르지 않았으면 브라우저 규칙 때문에 바로 나갈 수 있다
- 열린 창이 있으면 창부터 닫는다(`_closeTop(true)`). Esc도 같은 함수를 쓰므로 새 창을 만들면 여기에 넣을 것. `FORMS`에 없는 창은 `okLeave`가 손댄 칸이 있을 때 물어본다
- 새로고침하면 일정관리가 열리고 기록은 이어진다. 로그아웃하면 맨 앞으로 돌아간다(`_navStop`). 로그인 전 화면과 매물 공유 화면에는 적용하지 않는다
- 로그인하면 "로그인되었습니다"만, 새로고침하면(`_hadSession`) 아무 문구도 띄우지 않는다(은수님 결정). 실패 안내와, 실패했다가 다시 불러온 뒤의 "자료를 모두 불러왔어요"는 띄운다

### 고객 목록·히스토리 (2026-12 추가)

- 목록은 `renderClients` 하나가 만들고 줄 모양만 다르다 (`_clientRowPc`, `_clientRowPhone`). 상세·히스토리는 `_renderClientDetail`이 그리며 PC는 오른쪽 `#clientDetail`, 휴대폰은 아래에서 올라오는 `#mClientView`
- 급한 순서(`_clientRow`의 `group`): 연락 날짜 지남 → 오늘 연락·약속 → 협상 → 그 밖(인입일 최신순) → 잔금 완료 → 끝난 손님
- **끝난 손님**은 직접 종료한 손님만, **잔금 완료**는 계약하고 잔금 시각까지 지난 손님(은수님 결정). 둘 다 앞으로 잡힌 연락·일정이 있으면 진행 중으로 본다. "진행 중" 목록에서는 기본으로 숨기고(맨 아래 버튼으로 펼침), 잔금 완료는 "계약" 칸 아래쪽에 모인다. 검색하면 모두 나온다
- 다른 화면에서 손님을 열 때는 `showClient(id)`(히스토리), 정보를 고칠 때만 `openClientModal(id)`. 수정 창에는 히스토리와 삭제를 넣지 않는다
- 줄 전체를 누르는 곳은 투명 버튼 `.under`를 깔고, 그 위의 전화번호·단계·버튼은 따로 눌리게 한다
- 진행 상태(`clientProgress`)와 히스토리(`clientHistory`)는 본인 `events`·`contracts`·`logs` 배열로 **그때그때 계산만** 한다
- 일정으로 계산한 상태(목록 오른쪽 메모와 자동 단계에 사용): 문의 → 미팅 예정 → 미팅함 → 계약금 → 계약 → 잔금 완료. 지난 미팅이 있으면 다음 미팅이 있어도 "미팅함"이고, 다음 일정은 옆에 표시
- 잔금 이후 새 인입·계약이 있거나 30일 넘어 다시 미팅하면 새 거래로 보고 처음부터 계산
- 시간 없이 저장된 일정은 불러올 때 `time`이 12:00으로 채워지므로 `noTime`으로 구분. 표시할 때는 `evTime(e)` 사용
- 오늘 날짜는 `todayStr()`(현지 시간)만 사용. `toISOString()`은 UTC라 오전 9시 전에 어제가 된다

### 기록 창: 연락·미팅 후·종료 (2026-12-28 추가)

- `openContactDone` 하나를 셋이 함께 쓴다. `client_logs`에 `kind='contact'`로 저장하고, 남긴 때는 `detail.from`(`meeting`, `end`, 없으면 연락)으로 구분한다. 미팅 기록은 `detail.ev`에 일정 id (DB 변경 없음, 본인만 볼 수 있음)
- 끝난 미팅은 오늘과 어제 것만 일정관리에서 "어땠나요?"로 묻는다(`meetingsToNote`). 더 지난 미팅은 일정 상세의 "미팅 기록"
- 단계를 "종료"로 바꾸면 이유 창에서 "종료하기"를 눌러야 저장된다. 닫으면 종료되지 않는다. 수정 창에서 종료로 저장한 경우는 이미 종료된 뒤 이유만 묻는다
- "조건이 바뀌었어요"는 고친 칸만 `clients`에 저장하고, `조건 변경` 기록은 DB가 남긴다

### 조건·단계·연락·만기·알림 (2026-12 추가, 2단계)

DB 변경 내용은 `supabase/stage2_conditions_contacts_lease.sql`에 있고 이미 적용됨.

**볼 수 있는 사람**: 고객 조건·단계는 `clients`, 만기는 `contracts`의 기존 규칙을 따른다. `client_logs`는 **본인만** 조회·추가·수정·삭제 (팀장·관리자·비로그인 불가, 남의 고객에 기록 추가도 불가)
- 연락을 `events`에 넣지 말 것: 팀장이 DB 규칙상 팀원 일정을 볼 수 있다

- **조건**: 보증금·월세는 만원 단위. 값이 바뀌면 DB 트리거 `log_client_condition_change`가 "조건 변경"을 기록한다 (앱에서 따로 넣지 않음. 처음 입력은 기록하지 않음)
- **진행 단계**: 문의 / 추천 / 미팅 / 협상 / 계약 / 종료. `stage`가 비어 있으면 일정으로 자동 계산, 직접 고른 뒤에는 미팅·계약 일정을 추가할 때 앞으로만 이동(`advanceStage`)
- **연락**: `client_logs`의 `kind='contact'`. `done=false`가 앞으로 할 연락(`memo`=할 일), `done=true`가 한 연락(`reaction`·`note`). 앞으로 할 연락만 달력에 표시
- **임대 만기**: 잔금일 + n년의 하루 전날(`leaseEndOf`). 매매는 숨기고 저장하지 않음
- **알림**(`alertTick`, 30초마다): 브로키드가 열려 있을 때만 카드 표시. 만기는 90일(`LEASE_DAYS`) 전부터. 휴대폰 푸시 알림이 아님
- `logs`는 메모리에만 두고 localStorage에 저장하지 않는다. 로그아웃 때 `logs`와 `crm5_alert_seen`을 비운다

### 인증 초기화 순서
- `_authInitialized`, `_dataLoaded` 플래그로 `handleSignedIn` 중복 실행 방지
- `updateAuthUI(user)`는 중복 호출과 무관하게 항상 실행
- 로그아웃 시 두 플래그 반드시 리셋

### 테스트 주의

- 관리자 계정은 모든 사무소 데이터가 보여 팀·권한 테스트 결과가 가려짐
- 팀 기능은 관리자가 아닌 새 계정(팀장/팀원)으로 테스트할 것
- 사무소 분리 검증은 `SET LOCAL ROLE authenticated` + `request.jwt.claims` 시뮬레이션 사용
- 비로그인(anon) 조회 허용 여부 확인: Supabase SQL Editor에서 `anon` 역할로 쿼리 후 빈 결과인지 검증

## 기능 추가 시 보안 체크리스트 (필수)

새 기능·테이블·버킷·DB 함수를 만들 때 코드 작성 전에 아래를 검토하고, 만든 뒤 실제로 시험할 것:

- [ ] 비로그인(anon) 사용자가 볼 수 있는 것은 무엇인가? 전체 목록이 열리지 않는가?
- [ ] 다른 사무소 사용자가 조회·수정·삭제할 수 없는가?
- [ ] 같은 팀의 팀원이 팀장 전용 기능을 쓸 수 없는가?
- [ ] 화면에서 버튼을 숨기는 것만으로 막지 않고, DB(RLS·함수)에서도 막는가?
- [ ] `USING (true)` / `WITH CHECK (true)` 정책을 쓰지 않았는가?
- [ ] `SECURITY DEFINER` 함수는 `search_path`를 고정하고, 호출자 권한을 함수 안에서 검사하는가?
- [ ] 비밀 키가 `index.html`에 들어가지 않았는가? (저장소와 사이트 모두 공개)
- [ ] 저장 실패 시 사용자에게 실패로 표시되는가?
- [ ] RLS 변경은 취소되는 연습 실행으로 먼저 시험했는가?

## 수정 시 체크리스트

함수 하나 수정 후 아래 항목 확인:

- [ ] 추가(insert) · 수정(update) · 삭제(delete) 세 방향 모두 동작
- [ ] 로컬 모드 / 클라우드 모드 양쪽 처리
- [ ] ID 타입 일관성 (UUID vs 숫자)
- [ ] UI 갱신 순서: `persist()` → `renderClients()` → `drawCal()`
- [ ] `canUseCloud` 조건이 표준 패턴과 일치하는지
