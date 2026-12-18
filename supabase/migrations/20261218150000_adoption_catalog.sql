create table public.adoption_sources (
  code text primary key,
  label text not null,
  candidate_count smallint not null check (candidate_count > 0),
  min_age_months smallint not null check (min_age_months >= 0 and min_age_months % 3 = 0),
  max_age_months smallint not null check (max_age_months % 3 = 0),
  special_rate numeric(5, 4) not null check (special_rate between 0 and 1),
  rehomable boolean not null,
  sort_order smallint not null,
  check (min_age_months <= max_age_months)
);

alter table public.adoption_sources enable row level security;

comment on table public.adoption_sources is '입양 장소. 장소마다 후보 수, 후보 나이 범위, 특별 견종 확률, 파양 가능 여부가 다름';
comment on column public.adoption_sources.special_rate is '후보 한 마리가 특별 견종일 확률. 체감 목표 T에서 1 - (1 - T)^(1 / candidate_count)로 구함';

insert into public.adoption_sources (code, label, candidate_count, min_age_months, max_age_months, special_rate, rehomable, sort_order) values
  ('home', '가정집', 3, 3, 12, 0.0417, true, 1),
  ('shelter', '유기견 보호소', 5, 6, 60, 0.0559, false, 2),
  ('petShop', '펫샵', 7, 3, 6, 0.0103, true, 3),
  ('kennel', '전문 켄넬', 2, 12, 24, 0.2254, true, 4);

update public.pet_personas set breed = null where breed = 'mixed';
delete from public.breeds where code = 'mixed';

alter table public.breeds
  drop column sort_order,
  add column is_special boolean not null default false;

update public.breeds set label = '시바이누', is_special = true where code = 'shiba';

insert into public.breeds (code, label, size, is_special) values
  ('pug', '퍼그', 'small', false),
  ('bostonTerrier', '보스턴테리어', 'small', false),
  ('schnauzer', '슈나우저', 'small', false),
  ('spitz', '스피츠', 'medium', false),
  ('samoyed', '사모예드', 'medium', true),
  ('siberianHusky', '시베리안 허스키', 'medium', true),
  ('greatPyrenees', '그레이트 피레니즈', 'large', true);

alter table public.breeds
  alter column size set not null,
  drop column default_temperament;

comment on table public.breeds is '견종 목록. is_special이면 입양 후보에 adoption_sources.special_rate 확률로만 나옴';

create table public.breed_temperaments (
  breed text not null references public.breeds (code) on delete cascade,
  temperament text not null references public.temperaments (code),
  primary key (breed, temperament)
);

alter table public.breed_temperaments enable row level security;

comment on table public.breed_temperaments is '견종마다 나올 수 있는 성격. 입양 후보를 만들 때 이 중 하나를 같은 확률로 뽑음';

insert into public.breed_temperaments (breed, temperament) values
  ('maltese', 'sweet'), ('maltese', 'shy'),
  ('poodle', 'lively'), ('poodle', 'sweet'),
  ('pomeranian', 'lively'), ('pomeranian', 'aloof'),
  ('bichon', 'sweet'), ('bichon', 'lively'),
  ('shihTzu', 'calm'), ('shihTzu', 'sweet'),
  ('chihuahua', 'shy'), ('chihuahua', 'lively'),
  ('yorkshireTerrier', 'lively'), ('yorkshireTerrier', 'aloof'),
  ('dachshund', 'lively'), ('dachshund', 'aloof'),
  ('pug', 'sweet'), ('pug', 'calm'),
  ('bostonTerrier', 'lively'), ('bostonTerrier', 'sweet'),
  ('schnauzer', 'lively'), ('schnauzer', 'aloof'),
  ('spitz', 'lively'), ('spitz', 'shy'),
  ('welshCorgi', 'lively'), ('welshCorgi', 'sweet'),
  ('jindo', 'aloof'), ('jindo', 'calm'),
  ('goldenRetriever', 'sweet'), ('goldenRetriever', 'calm'),
  ('labrador', 'lively'), ('labrador', 'sweet'),
  ('shiba', 'aloof'), ('shiba', 'lively'),
  ('samoyed', 'sweet'), ('samoyed', 'lively'),
  ('siberianHusky', 'lively'), ('siberianHusky', 'aloof'),
  ('greatPyrenees', 'calm'), ('greatPyrenees', 'aloof');
