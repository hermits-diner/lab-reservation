-- 배정미래고 실습실 예약 - 데이터베이스 설계
-- 로그인 없이 쓰는 앱이라 브라우저는 공개용 키(anon 역할)로 접속한다.
-- anon에게는 "읽기, 예약 넣기, 예약 지우기"만 허용하고 수정은 막는다.

-- 1) 실습실
create table public.labs (
  id         smallint primary key,
  name       text not null unique,
  sort_order smallint not null
);

insert into public.labs (id, name, sort_order) values
  (1, '헤어 실습실',     1),
  (2, '피부 실습실',     2),
  (3, '네일 실습실',     3),
  (4, '메이크업 실습실', 4),
  (5, '기초디자인실',    5),
  (6, '응용디자인실',    6),
  (7, '시각디자인실',    7),
  (8, '제품디자인실',    8),
  (9, '간호 실습실',     9);

-- 2) 예약
create table public.reservations (
  id           uuid primary key default gen_random_uuid(),
  lab_id       smallint not null references public.labs (id),
  use_date     date not null,
  period       smallint not null check (period between 1 and 7),
  teacher_name text not null check (char_length(btrim(teacher_name)) between 1 and 20),
  purpose      text not null check (char_length(btrim(purpose)) between 1 and 100),
  created_at   timestamptz not null default now(),
  -- 같은 실습실·날짜·교시는 한 번만
  constraint reservations_one_per_slot unique (lab_id, use_date, period)
);

create index reservations_use_date_idx on public.reservations (use_date);

-- 3) 보안 규칙(RLS): 켜 두고 필요한 것만 연다
alter table public.labs enable row level security;
alter table public.reservations enable row level security;

create policy "누구나 실습실 목록 읽기"
  on public.labs for select
  to anon, authenticated
  using (true);

create policy "누구나 예약 읽기"
  on public.reservations for select
  to anon, authenticated
  using (true);

-- 오늘(한국 시각)부터 180일 뒤까지만 새 예약 허용
create policy "오늘부터 180일 안의 예약 넣기"
  on public.reservations for insert
  to anon, authenticated
  with check (
    use_date >= (now() at time zone 'Asia/Seoul')::date
    and use_date <= (now() at time zone 'Asia/Seoul')::date + 180
  );

create policy "누구나 예약 취소"
  on public.reservations for delete
  to anon, authenticated
  using (true);

-- 수정(update) 정책은 만들지 않는다 → 바꾸려면 취소 후 다시 예약

-- 4) 테이블 권한도 최소로
revoke all on public.labs from anon, authenticated;
grant select on public.labs to anon, authenticated;

revoke all on public.reservations from anon, authenticated;
grant select, delete on public.reservations to anon, authenticated;
-- id, created_at은 브라우저가 정하지 못하게 열 단위로만 insert 허용
grant insert (lab_id, use_date, period, teacher_name, purpose)
  on public.reservations to anon, authenticated;

-- 5) 다른 창의 변경을 바로 받도록 실시간 알림에 추가
alter publication supabase_realtime add table public.reservations;
