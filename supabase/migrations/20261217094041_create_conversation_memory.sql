create table public.conversations (
  id uuid primary key,
  user_id uuid not null references auth.users (id) on delete cascade,
  transcript jsonb check (transcript is null or jsonb_typeof(transcript) = 'array'),
  summarized_messages int not null default 0 check (summarized_messages >= 0),
  started_at timestamptz not null,
  updated_at timestamptz not null default now(),
  summarized_at timestamptz
);

create index conversations_pending_idx on public.conversations (user_id, updated_at)
  where transcript is not null;

alter table public.conversations enable row level security;

create table public.pet_memories (
  id bigint generated always as identity primary key,
  user_id uuid not null references auth.users (id) on delete cascade,
  kind text not null check (kind in ('event', 'fact')),
  content text not null check (char_length(content) between 1 and 200),
  happened_at timestamptz not null,
  expires_at timestamptz,
  created_at timestamptz not null default now(),
  check ((kind = 'event') = (expires_at is not null))
);

create index pet_memories_user_idx on public.pet_memories (user_id, kind, happened_at desc);

alter table public.pet_memories enable row level security;

-- 앱은 매번 대화 전체를 보내므로, 이미 요약한 앞부분은 버리고 나머지만 원문으로 둠
create function public.save_conversation(
  p_user_id uuid,
  p_id uuid,
  p_started_at timestamptz,
  p_transcript jsonb
)
returns boolean
language plpgsql
set search_path = ''
as $$
declare
  v_owner uuid;
  v_skip int;
begin
  if jsonb_typeof(p_transcript) is distinct from 'array' then
    raise exception 'transcript must be a json array';
  end if;

  insert into public.conversations (id, user_id, started_at, transcript)
  values (p_id, p_user_id, p_started_at, p_transcript)
  on conflict (id) do nothing;
  if found then
    return true;
  end if;

  select c.user_id, c.summarized_messages into v_owner, v_skip
  from public.conversations c
  where c.id = p_id
  for update;

  if v_owner is distinct from p_user_id then
    return false;
  end if;

  update public.conversations c
  set transcript = nullif((
        select coalesce(jsonb_agg(t.e order by t.i), '[]'::jsonb)
        from jsonb_array_elements(p_transcript) with ordinality as t (e, i)
        where t.i > v_skip
      ), '[]'::jsonb),
      updated_at = now()
  where c.id = p_id;

  return true;
end;
$$;

revoke all on function public.save_conversation(uuid, uuid, timestamptz, jsonb) from public, anon, authenticated;
grant execute on function public.save_conversation(uuid, uuid, timestamptz, jsonb) to service_role;

comment on table public.conversations is '대화 단위(앱의 conversationId). transcript는 아직 요약하지 않은 원문이고, 요약하면 바로 null로 지움';
comment on column public.conversations.summarized_messages is '요약을 마친 메시지 수. 같은 대화가 이어지면 이 수만큼 앞부분을 건너뛰고 저장';
comment on table public.pet_memories is '펫의 기억. event는 최근 사건으로 expires_at이 지나면 버리고, fact는 사람·감정·습관에 관한 오래 가는 사실로 요약 때마다 합쳐서 갱신';
comment on function public.save_conversation(uuid, uuid, timestamptz, jsonb) is 'chat 함수가 정상 답변마다 호출. 다른 사용자의 대화 id면 저장하지 않고 false를 돌려줌';
