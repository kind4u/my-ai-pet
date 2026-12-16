create table public.pet_personas (
  user_id uuid primary key references auth.users (id) on delete cascade,
  name text not null check (char_length(name) between 1 and 10),
  age_months int not null check (age_months between 0 and 240),
  birthday date,
  temperament text check (temperament in ('lively', 'calm', 'sweet', 'shy', 'aloof')),
  address text check (address in (
    'mom', 'dad', 'olderSisterF', 'olderBrotherF', 'olderSisterM', 'olderBrotherM'
  )),
  favorites text[] not null default '{}' check (
    favorites <@ array['walk', 'ball', 'treats', 'tug', 'sniffing', 'nap', 'cuddle', 'drive', 'water', 'friends']
  ),
  fears text[] not null default '{}' check (
    fears <@ array['thunder', 'vacuum', 'vet', 'bath', 'nailTrim', 'dryer', 'strangers', 'alone', 'fireworks', 'cars']
  ),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

alter table public.pet_personas enable row level security;

comment on table public.pet_personas is '사용자별 펫 페르소나. persona 함수가 검증 후 쓰고, chat 함수가 읽어 프롬프트를 만듦';
comment on column public.pet_personas.age_months is '생일을 모를 때 쓰는 나이. 생일이 있으면 서버가 오늘 기준으로 다시 계산';
