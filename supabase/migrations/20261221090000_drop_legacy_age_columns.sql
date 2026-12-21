create or replace function public.adopt_candidate(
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
    user_id, name, temperament, breed, address, favorites, fears,
    adoption_source, adopted_at, adoption_age_months
  )
  select
    p_user_id, p_name, c.temperament, c.breed, p_address, p_favorites, p_fears,
    c.source, now(), c.age_months
  from public.adoption_candidates c
  where c.user_id = p_user_id and c.slot = p_slot;

  if not found then
    raise exception 'no candidate in slot % for this user', p_slot using errcode = 'P0002';
  end if;

  delete from public.adoption_candidates c where c.user_id = p_user_id;
end;
$$;

alter table public.pet_personas
  drop column age_months,
  drop column birthday;
