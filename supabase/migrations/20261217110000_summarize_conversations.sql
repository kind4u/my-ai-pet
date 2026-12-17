alter table public.conversations add column summary_lease_until timestamptz;

comment on column public.conversations.summary_lease_until is '요약 중이라고 잡아 둔 시각. 지나면 다른 요약 요청이 다시 가져갈 수 있음';

-- 사용자별로 한 번에 하나의 요약만: 기존 사실을 읽고 통째로 바꾸므로 동시에 돌면 한쪽이 덮어씀
create function public.claim_pending_conversations(p_user_id uuid, p_exclude_id uuid default null)
returns table (id uuid, started_at timestamptz, transcript jsonb)
language plpgsql
set search_path = ''
as $$
#variable_conflict use_column
begin
  perform pg_advisory_xact_lock(hashtextextended('summarize:' || p_user_id::text, 0));

  if exists (
    select 1 from public.conversations c
    where c.user_id = p_user_id and c.summary_lease_until > now()
  ) then
    return;
  end if;

  return query
  update public.conversations c
  set summary_lease_until = now() + interval '2 minutes'
  where c.user_id = p_user_id
    and c.transcript is not null
    and c.id is distinct from p_exclude_id
  returning c.id, c.started_at, c.transcript;
end;
$$;

create function public.release_conversations(p_user_id uuid, p_ids uuid[])
returns void
language sql
set search_path = ''
as $$
  update public.conversations c
  set summary_lease_until = null
  where c.user_id = p_user_id and c.id = any (p_ids);
$$;

-- p_conversations: [{id, count}] 요약에 쓴 앞부분 메시지 수. 그동안 이어진 뒷부분은 원문으로 남김
-- p_events: [{conversation_id, text}], p_facts: 합친 전체 목록이고 null이면 기존 사실을 그대로 둠
create function public.store_memories(
  p_user_id uuid,
  p_conversations jsonb,
  p_events jsonb,
  p_facts text[]
)
returns void
language plpgsql
set search_path = ''
as $$
declare
  v_item jsonb;
begin
  insert into public.pet_memories (user_id, kind, content, happened_at, expires_at)
  select p_user_id, 'event', e ->> 'text', c.started_at, c.started_at + interval '3 days'
  from jsonb_array_elements(p_events) as e
  join public.conversations c
    on c.id = (e ->> 'conversation_id')::uuid and c.user_id = p_user_id
  where c.started_at + interval '3 days' > now();

  if p_facts is not null then
    delete from public.pet_memories m
    where m.user_id = p_user_id and m.kind = 'fact';

    insert into public.pet_memories (user_id, kind, content, happened_at)
    select p_user_id, 'fact', f, now()
    from unnest(p_facts) as f;
  end if;

  for v_item in select * from jsonb_array_elements(p_conversations) loop
    update public.conversations c
    set transcript = nullif((
          select coalesce(jsonb_agg(t.e order by t.i), '[]'::jsonb)
          from jsonb_array_elements(c.transcript) with ordinality as t (e, i)
          where t.i > (v_item ->> 'count')::int
        ), '[]'::jsonb),
        summarized_messages = c.summarized_messages + (v_item ->> 'count')::int,
        summarized_at = now(),
        summary_lease_until = null
    where c.id = (v_item ->> 'id')::uuid
      and c.user_id = p_user_id
      and c.transcript is not null;
  end loop;

  delete from public.pet_memories m
  where m.user_id = p_user_id and m.kind = 'event' and m.expires_at <= now();
end;
$$;

revoke all on function public.claim_pending_conversations(uuid, uuid) from public, anon, authenticated;
revoke all on function public.release_conversations(uuid, uuid[]) from public, anon, authenticated;
revoke all on function public.store_memories(uuid, jsonb, jsonb, text[]) from public, anon, authenticated;
grant execute on function public.claim_pending_conversations(uuid, uuid) to service_role;
grant execute on function public.release_conversations(uuid, uuid[]) to service_role;
grant execute on function public.store_memories(uuid, jsonb, jsonb, text[]) to service_role;

comment on function public.claim_pending_conversations(uuid, uuid) is '요약할 대화를 2분 동안 잡고 원문을 돌려줌. 이미 요약 중이면 빈 결과. p_exclude_id는 지금 진행 중인 대화';
comment on function public.store_memories(uuid, jsonb, jsonb, text[]) is '요약 결과를 저장하고 요약한 원문을 지움. 기간이 지난 사건도 같이 정리';
