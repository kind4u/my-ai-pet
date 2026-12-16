create table public.pet_states (
  user_id uuid primary key references auth.users (id) on delete cascade,
  mood int not null check (mood between 0 and 100),
  last_active_at timestamptz not null default now()
);

alter table public.pet_states enable row level security;

create table public.mood_events (
  id bigint generated always as identity primary key,
  user_id uuid not null references auth.users (id) on delete cascade,
  kind text not null check (kind in ('chat', 'absence')),
  delta int not null,
  mood_after int not null,
  created_at timestamptz not null default now()
);

create index mood_events_user_created_idx on public.mood_events (user_id, created_at desc);

alter table public.mood_events enable row level security;

-- 기분 0~100, 처음 50, 대화 한 번에 +1~3, 접속하지 않은 6시간마다 -3 (임시 값)
create function public.apply_mood_event(p_user_id uuid, p_kind text)
returns table (mood int, absence_delta int)
language plpgsql
set search_path = ''
as $$
#variable_conflict use_column
declare
  v_delta int;
  v_mood int;
  v_last_active timestamptz;
  v_absence int;
begin
  v_delta := case p_kind
    when 'chat' then 1 + floor(random() * 3)::int
    when 'visit' then 0
  end;
  if v_delta is null then
    raise exception 'unknown mood event kind: %', p_kind;
  end if;

  insert into public.pet_states (user_id, mood) values (p_user_id, 50)
  on conflict (user_id) do nothing;

  select s.mood, s.last_active_at into v_mood, v_last_active
  from public.pet_states s
  where s.user_id = p_user_id
  for update;

  v_absence := -3 * floor(extract(epoch from now() - v_last_active) / (6 * 3600))::int;
  if v_absence < 0 then
    v_mood := least(100, greatest(0, v_mood + v_absence));
    insert into public.mood_events (user_id, kind, delta, mood_after)
    values (p_user_id, 'absence', v_absence, v_mood);
  end if;

  if v_delta <> 0 then
    v_mood := least(100, greatest(0, v_mood + v_delta));
    insert into public.mood_events (user_id, kind, delta, mood_after)
    values (p_user_id, p_kind, v_delta, v_mood);
  end if;

  update public.pet_states s
  set mood = v_mood, last_active_at = now()
  where s.user_id = p_user_id;

  return query select v_mood, v_absence;
end;
$$;

revoke all on function public.apply_mood_event(uuid, text) from public, anon, authenticated;
grant execute on function public.apply_mood_event(uuid, text) to service_role;

comment on table public.pet_states is '사용자별 펫 상태. 기분의 기준값은 서버가 갖고 apply_mood_event로만 바꿈';
comment on column public.pet_states.last_active_at is '마지막 접속(앱 열기나 대화) 시각. 여기서 6시간이 지날 때마다 기분이 내려감';
comment on table public.mood_events is '기분 변동 기록. delta는 범위 제한 전의 변동폭';
comment on function public.apply_mood_event(uuid, text) is 'visit(앱 열기)이나 chat(대화)을 접속으로 기록. 밀린 미접속 감소와 사건 변동폭을 반영하고 새 기분과 이번에 깎인 양을 돌려줌';
