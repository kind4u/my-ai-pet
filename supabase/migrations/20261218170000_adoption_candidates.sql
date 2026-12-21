create table public.adoption_candidates (
  user_id uuid not null references auth.users (id) on delete cascade,
  slot smallint not null check (slot >= 1),
  source text not null references public.adoption_sources (code),
  breed text not null references public.breeds (code),
  temperament text references public.temperaments (code),
  age_months smallint not null check (age_months between 0 and 144 and age_months % 3 = 0),
  created_at timestamptz not null default now(),
  primary key (user_id, slot),
  unique (user_id, breed)
);

alter table public.adoption_candidates enable row level security;

comment on table public.adoption_candidates is '사용자에게 뽑아 둔 입양 후보. 사용자당 한 세트만 있고, 입양하면 지움. 다시 뽑기는 없음';
comment on column public.adoption_candidates.temperament is 'breed_temperaments가 비어 있는 견종이면 null(나이별 기본 성격)';

create function public.generate_adoption_candidates(p_user_id uuid, p_source text)
returns setof public.adoption_candidates
language plpgsql
set search_path = ''
as $$
declare
  v_source public.adoption_sources;
  v_breed text;
  v_special boolean;
begin
  perform pg_advisory_xact_lock(hashtext('adoption_candidates:' || p_user_id::text));

  if not exists (select 1 from public.adoption_candidates c where c.user_id = p_user_id) then
    select * into v_source from public.adoption_sources s where s.code = p_source;
    if not found then
      raise exception 'unknown adoption source: %', p_source;
    end if;

    for v_slot in 1..v_source.candidate_count loop
      v_special := random() < v_source.special_rate;

      select b.code into v_breed
      from public.breeds b
      where not exists (
        select 1 from public.adoption_candidates c where c.user_id = p_user_id and c.breed = b.code
      )
      order by (b.is_special = v_special) desc, random()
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

revoke all on function public.generate_adoption_candidates(uuid, text) from public, anon, authenticated;
grant execute on function public.generate_adoption_candidates(uuid, text) to service_role;

comment on function public.generate_adoption_candidates(uuid, text) is '입양 후보를 뽑아 저장하고 돌려줌. 이미 세트가 있으면 장소와 상관없이 그 세트를 그대로 돌려줌. 자리마다 special_rate로 특별 견종을 노리고, 남은 특별 견종이 없으면 일반 견종으로 채움';

alter table public.pet_personas
  add column adoption_source text references public.adoption_sources (code),
  add column adopted_at timestamptz,
  add column adoption_age_months smallint check (adoption_age_months between 0 and 144 and adoption_age_months % 3 = 0),
  add constraint pet_personas_adoption_age_check check ((adopted_at is null) = (adoption_age_months is null));

comment on column public.pet_personas.adoption_source is '입양한 장소. 이 기능 이전에 만든 펫이면 null';
comment on column public.pet_personas.adopted_at is '나이를 세기 시작한 시각. 입양하거나 0개월부터 다시 키울 때 지금으로 바꿈. null이면 아직 age_months·birthday로 나이를 셈';
comment on column public.pet_personas.adoption_age_months is 'adopted_at 시점의 나이. 0개월부터 다시 키우면 0';

create function public.pet_age_months(p_adoption_age_months int, p_adopted_at timestamptz, p_at timestamptz default now())
returns int
language sql
stable
set search_path = ''
as $$
  select least(144, p_adoption_age_months + 3 * floor(greatest(0, extract(epoch from p_at - p_adopted_at)) / 172800)::int)
$$;

revoke all on function public.pet_age_months(int, timestamptz, timestamptz) from public, anon, authenticated;
grant execute on function public.pet_age_months(int, timestamptz, timestamptz) to service_role;

comment on function public.pet_age_months(int, timestamptz, timestamptz) is '게임 나이. adopted_at부터 48시간마다 3개월씩 자라고 144개월(12년)에서 멈춤. 144개월이면 환생 대상';
