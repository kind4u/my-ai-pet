alter table public.adoption_sources rename column special_rate to rare_rate;
alter table public.breeds rename column is_special to is_rare;

comment on table public.adoption_sources is '입양 장소. 장소마다 후보 수, 후보 나이 범위, 희귀 견종 확률, 파양 가능 여부가 다름';
comment on column public.adoption_sources.rare_rate is '후보 한 마리가 희귀 견종일 확률. 체감 목표 T에서 1 - (1 - T)^(1 / candidate_count)로 구함';
comment on table public.breeds is '견종 목록. is_rare이면 입양 후보에 adoption_sources.rare_rate 확률로만 나옴. 희귀는 등장 확률만 다르고 키울 때 차이는 없음';

update public.adoption_sources set description = case code
  when 'shelter' then '희귀 견종을 만날 확률이 켄넬 다음으로 높고, 나이대가 가장 다양해요. 대신 파양할 수 없어요.'
  when 'petShop' then '고를 수 있는 테피가 가장 많고 가장 어린 강아지를 만나요. 대신 희귀 견종은 거의 없어요.'
  when 'kennel' then '희귀 견종을 만날 확률이 가장 높아요. 대신 고를 수 있는 테피가 적고 한두 살이에요.'
  else description
end;

create or replace function public.generate_adoption_candidates(p_user_id uuid, p_source text)
returns setof public.adoption_candidates
language plpgsql
set search_path = ''
as $$
declare
  v_source public.adoption_sources;
  v_breed text;
  v_rare boolean;
begin
  perform pg_advisory_xact_lock(hashtext('adoption_candidates:' || p_user_id::text));

  if not exists (select 1 from public.adoption_candidates c where c.user_id = p_user_id) then
    select * into v_source from public.adoption_sources s where s.code = p_source;
    if not found then
      raise exception 'unknown adoption source: %', p_source;
    end if;

    for v_slot in 1..v_source.candidate_count loop
      v_rare := random() < v_source.rare_rate;

      select b.code into v_breed
      from public.breeds b
      where not exists (
        select 1 from public.adoption_candidates c where c.user_id = p_user_id and c.breed = b.code
      )
      order by (b.is_rare = v_rare) desc, random()
      limit 1;

      insert into public.adoption_candidates (user_id, slot, source, breed, temperament, age_months)
      values (
        p_user_id,
        v_slot,
        v_source.code,
        v_breed,
        (select t.temperament from public.breed_temperaments t where t.breed = v_breed order by random() limit 1),
        v_source.min_age_months
          + 3 * floor(random() * ((v_source.max_age_months - v_source.min_age_months) / 3 + 1))::int
      );
    end loop;
  end if;

  return query
  select * from public.adoption_candidates c where c.user_id = p_user_id order by c.slot;
end;
$$;

comment on function public.generate_adoption_candidates(uuid, text) is '입양 후보를 뽑아 저장하고 돌려줌. 이미 세트가 있으면 장소와 상관없이 그 세트를 그대로 돌려줌. 자리마다 rare_rate로 희귀 견종을 노리고, 남은 희귀 견종이 없으면 일반 견종으로 채움';
