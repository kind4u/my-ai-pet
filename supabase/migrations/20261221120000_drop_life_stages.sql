update public.pet_personas p
set temperament = coalesce(
  (select t.temperament from public.breed_temperaments t where t.breed = p.breed order by random() limit 1),
  (select t.code from public.temperaments t order by random() limit 1)
)
where p.temperament is null;

update public.adoption_candidates c
set temperament = coalesce(
  (select t.temperament from public.breed_temperaments t where t.breed = c.breed order by random() limit 1),
  (select t.code from public.temperaments t order by random() limit 1)
)
where c.temperament is null;

alter table public.pet_personas alter column temperament set not null;
alter table public.adoption_candidates alter column temperament set not null;

comment on column public.pet_personas.temperament is '입양한 후보의 성격';
comment on column public.adoption_candidates.temperament is 'breed_temperaments에서 같은 확률로 뽑은 성격. 견종에 성격이 하나도 없으면 후보를 만들 수 없음';

drop table public.life_stages;
