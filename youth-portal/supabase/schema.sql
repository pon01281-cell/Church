-- 광양교회 청년회 통합 관리 웹앱 (Supabase PostgreSQL + RLS)
-- 생성일: 2026-12-11

-- 1. 역할(Role) 타입: treasurer(총무/회계), executive(회장단), leader(부서장), member(일반)
create type public.app_role as enum ('treasurer', 'executive', 'leader', 'member');

-- 2. 로그인 사용자 프로필 & 권한 매핑
create table public.user_roles (
  user_id uuid primary key references auth.users(id) on delete cascade,
  email text not null unique,
  name text not null,
  role public.app_role not null default 'member',
  department text, -- 부서장일 경우 담당 소속 코드 (예: '청년회(33)')
  created_at timestamptz not null default now()
);

-- 3. 회원 명단 (43명)
create table public.members (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  gender text check (gender in ('형제', '자매')),
  affiliation text not null, -- 예: 청년회(33), 대학부(11)
  phone text,
  position text, -- 직책 (청년회장, 청년회 총무, 부서장 등)
  birth_year int,
  salvation_date text,
  ministry text, -- 봉사
  marital_status text, -- 혼인 여부/배우자
  workplace text,
  address text,
  status text not null default '활동',
  created_at timestamptz not null default now()
);

-- 4. 일정 (52건)
create table public.schedules (
  id uuid primary key default gen_random_uuid(),
  start_date date not null,
  end_date date,
  start_time text,
  title text not null,
  category text not null, -- 예배, 모임, 집회/선교/수양회, 교회학교, 전국행사, 교회·봉사회·어머니회·청년회
  location text,
  manager text,
  memo text,
  created_at timestamptz not null default now()
);

-- 5. 출석 기록
create table public.attendances (
  id uuid primary key default gen_random_uuid(),
  meeting_date date not null,
  meeting_type text not null default '주일 청년부 모임',
  member_id uuid not null references public.members(id) on delete cascade,
  status text not null check (status in ('출석', '결석', '사유')),
  note text,
  recorded_by uuid references auth.users(id),
  created_at timestamptz not null default now(),
  unique (meeting_date, meeting_type, member_id)
);

-- 6. 회계 장부
create table public.finances (
  id uuid primary key default gen_random_uuid(),
  tx_date date not null,
  tx_type text not null check (tx_type in ('수입', '지출')),
  category text not null,
  amount int not null check (amount >= 0),
  description text,
  receipt_url text,
  created_by uuid references auth.users(id),
  created_at timestamptz not null default now()
);

-- 7. 심방 기록
create table public.visitations (
  id uuid primary key default gen_random_uuid(),
  visit_date date not null,
  target_name text not null,
  visit_type text not null default '안부 연락',
  status text not null default '예정',
  memo text,
  created_at timestamptz not null default now()
);

-- 8. 직무 매뉴얼 (회장/총무/회계)
create table public.manuals (
  id uuid primary key default gen_random_uuid(),
  role_title text not null,
  summary text not null,
  content text,
  updated_at timestamptz not null default now()
);

-- ============================================================
-- RLS (Row Level Security) 활성화 및 기본 권한 정책
-- ============================================================
alter table public.user_roles enable row level security;
alter table public.members enable row level security;
alter table public.schedules enable row level security;
alter table public.attendances enable row level security;
alter table public.finances enable row level security;
alter table public.visitations enable row level security;
alter table public.manuals enable row level security;

-- 헬퍼 함수: 현재 로그인 사용자의 role 및 담당 소속 조회
create or replace function public.current_app_role()
returns public.app_role
language sql
stable
security definer
as $$
  select role from public.user_roles where user_id = auth.uid();
$$;

create or replace function public.current_user_department()
returns text
language sql
stable
security definer
as $$
  select department from public.user_roles where user_id = auth.uid();
$$;

-- 명단: 총무·회장단은 전체 조회, 부서장은 자기 담당 소속만 조회
create policy "총무·회장단 전체 명단 조회" on public.members
  for select to authenticated
  using (public.current_app_role() in ('treasurer', 'executive'));

create policy "부서장 자기 부서 명단 조회" on public.members
  for select to authenticated
  using (
    public.current_app_role() = 'leader'
    and affiliation = public.current_user_department()
  );

create policy "총무 명단 수정" on public.members
  for all to authenticated
  using (public.current_app_role() = 'treasurer')
  with check (public.current_app_role() = 'treasurer');

create policy "회계 총무·회장단 조회" on public.finances
  for select to authenticated
  using (public.current_app_role() in ('treasurer', 'executive'));

create policy "회계 총무·회계 입력" on public.finances
  for all to authenticated
  using (public.current_app_role() = 'treasurer')
  with check (public.current_app_role() = 'treasurer');

create policy "일정·매뉴얼 임원 조회" on public.schedules
  for select to authenticated
  using (public.current_app_role() in ('treasurer', 'executive', 'leader'));

create policy "일정 총무·회장단 관리" on public.schedules
  for all to authenticated
  using (public.current_app_role() in ('treasurer', 'executive'))
  with check (public.current_app_role() in ('treasurer', 'executive'));

create policy "심방 임원 조회·관리" on public.visitations
  for all to authenticated
  using (public.current_app_role() in ('treasurer', 'executive', 'leader'))
  with check (public.current_app_role() in ('treasurer', 'executive', 'leader'));

create policy "매뉴얼 임원 조회" on public.manuals
  for select to authenticated
  using (public.current_app_role() in ('treasurer', 'executive', 'leader'));

create policy "본인 권한 조회" on public.user_roles
  for select to authenticated
  using (user_id = auth.uid() or public.current_app_role() = 'treasurer');

-- 출석: 총무·회장단은 전체, 부서장은 자기 소속 회원만 기록/조회
create policy "총무·회장단 출석 관리" on public.attendances
  for all to authenticated
  using (public.current_app_role() in ('treasurer', 'executive'))
  with check (public.current_app_role() in ('treasurer', 'executive'));

create policy "부서장 자기 부서 출석 관리" on public.attendances
  for all to authenticated
  using (
    public.current_app_role() = 'leader'
    and exists (
      select 1 from public.members m
      where m.id = attendances.member_id
        and m.affiliation = public.current_user_department()
    )
  )
  with check (
    public.current_app_role() = 'leader'
    and exists (
      select 1 from public.members m
      where m.id = attendances.member_id
        and m.affiliation = public.current_user_department()
    )
  );
