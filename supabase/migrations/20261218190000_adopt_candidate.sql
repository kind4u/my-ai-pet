alter table public.adoption_sources add column description text not null default '';

update public.adoption_sources set description = case code
  when 'home' then '모든 면에서 무난해요. 어린 강아지부터 한 살까지 만날 수 있어요.'
  when 'shelter' then '특별한 견종을 만날 확률이 켄넬 다음으로 높고, 나이대가 가장 다양해요. 대신 파양할 수 없어요.'
  when 'petShop' then '고를 수 있는 아이가 가장 많고 가장 어린 강아지를 만나요. 대신 특별한 견종은 거의 없어요.'
  when 'kennel' then '특별한 견종을 만날 확률이 가장 높아요. 대신 고를 수 있는 아이가 적고 한두 살이에요.'
end;

update public.pet_personas
set adopted_at = now(), adoption_age_months = least(144, age_months - age_months % 3)
where adopted_at is null;

alter table public.pet_personas
  alter column adopted_at set not null,
  alter column adoption_age_months set not null;

comment on column public.pet_personas.adopted_at is '나이를 세기 시작한 시각. 입양하거나 0개월부터 다시 키울 때 지금으로 바꿈';
comment on column public.pet_personas.age_months is '더 이상 읽지 않음. 나이는 adopted_at과 adoption_age_months로 셈';

create function public.adopt_candidate(
  p_user_id uuid,
  p_slot int,
  p_name text,
  p_address text,
  p_favorites text[],
  p_fears text[]
)
returns void
language plpgsql
set search_path = ''
as $$
begin
  perform pg_advisory_xact_lock(hashtext('adoption_candidates:' || p_user_id::text));

  insert into public.pet_personas (
    user_id, name, age_months, temperament, breed, address, favorites, fears,
    adoption_source, adopted_at, adoption_age_months
  )
  select
    p_user_id, p_name, c.age_months, c.temperament, c.breed, p_address, p_favorites, p_fears,
    c.source, now(), c.age_months
  from public.adoption_candidates c
  where c.user_id = p_user_id and c.slot = p_slot;

  if not found then
    raise exception 'no candidate in slot % for this user', p_slot using errcode = 'P0002';
  end if;

  delete from public.adoption_candidates c where c.user_id = p_user_id;
end;
$$;

revoke all on function public.adopt_candidate(uuid, int, text, text, text[], text[]) from public, anon, authenticated;
grant execute on function public.adopt_candidate(uuid, int, text, text, text[], text[]) to service_role;

comment on function public.adopt_candidate(uuid, int, text, text, text[], text[]) is '고른 후보로 펫을 만들고 후보 세트를 지움. 후보가 없으면 P0002, 이미 펫이 있으면 pet_personas 기본 키 충돌(23505)';
