create or replace function public.apply_mood_event(p_user_id uuid, p_kind text)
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
  v_mood := least(100, greatest(0, v_mood + v_absence));
  v_mood := least(100, greatest(0, v_mood + v_delta));

  update public.pet_states s
  set mood = v_mood, last_active_at = now()
  where s.user_id = p_user_id;

  return query select v_mood, v_absence;
end;
$$;

drop table public.mood_events;
