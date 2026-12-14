create table public.strike_events (
  id bigint generated always as identity primary key,
  user_id uuid not null references auth.users (id) on delete cascade,
  created_at timestamptz not null default now()
);

create index strike_events_user_created_idx on public.strike_events (user_id, created_at desc);

alter table public.strike_events enable row level security;

-- StrikeTracker와 같은 규칙: 5분 안에 3번 막히면 2분 쿨다운, 10분 안에 막힌 적 있으면 출력 검사
create function public.strike_status(p_user_id uuid)
returns table (cooldown_seconds int, watching boolean)
language sql
stable
set search_path = ''
as $$
  with recent as (
    select created_at
    from public.strike_events
    where user_id = p_user_id
      and created_at > now() - interval '10 minutes'
  )
  select
    coalesce((
      select ceil(extract(epoch from max(s.created_at) + interval '2 minutes' - now()))::int
      from recent s
      where s.created_at > now() - interval '2 minutes'
        and (
          select count(*)
          from recent r
          where r.created_at > s.created_at - interval '5 minutes'
            and r.created_at <= s.created_at
        ) >= 3
    ), 0),
    exists (select 1 from recent);
$$;

create function public.record_strike(p_user_id uuid)
returns void
language sql
set search_path = ''
as $$
  insert into public.strike_events (user_id) values (p_user_id);
$$;

revoke all on function public.strike_status(uuid) from public, anon, authenticated;
revoke all on function public.record_strike(uuid) from public, anon, authenticated;
grant execute on function public.strike_status(uuid) to service_role;
grant execute on function public.record_strike(uuid) to service_role;

comment on table public.strike_events is '주제 밖 질문이나 정보 유출로 막힌 메시지 기록. chat 함수만 읽고 씀';
comment on function public.strike_status(uuid) is '사용자의 남은 쿨다운(초, 없으면 0)과 출력 검사 필요 여부';
comment on function public.record_strike(uuid) is '막힌 메시지 한 건 기록';
