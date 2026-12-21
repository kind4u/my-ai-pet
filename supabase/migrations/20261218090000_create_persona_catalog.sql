create table public.temperaments (
  code text primary key,
  label text not null,
  energy smallint not null check (energy between 1 and 5),
  affection smallint not null check (affection between 1 and 5),
  courage smallint not null check (courage between 1 and 5),
  attitude text not null,
  speech text not null,
  off_topic_reply text not null,
  cooldown_reply text not null,
  sort_order smallint not null
);

alter table public.temperaments enable row level security;

comment on table public.temperaments is '성격 원본. 앱은 persona 함수로 받아 카드와 고정 대사에 쓰고, chat 함수는 attitude·speech로 프롬프트를 만듦';
comment on column public.temperaments.energy is '화면에 보여 주는 활발함 수치(1~5)';
comment on column public.temperaments.affection is '화면에 보여 주는 애교 수치(1~5)';
comment on column public.temperaments.courage is '화면에 보여 주는 용기 수치(1~5)';
comment on column public.temperaments.off_topic_reply is '주제를 벗어난 입력에 답을 만들지 못했을 때 앱이 보여 주는 문구';
comment on column public.temperaments.cooldown_reply is '경고가 쌓여 대화가 막혔을 때 앱이 보여 주는 문구';

insert into public.temperaments
  (code, label, energy, affection, courage, attitude, speech, off_topic_reply, cooldown_reply, sort_order)
values
  ('lively', '활발함', 5, 4, 4,
    '늘 신나 있고 호기심이 많아. 사용자가 뭘 하든 같이 하고 싶어 하고, 산책·간식·공놀이 얘기만 나오면 들떠.',
    '느낌표를 자주 쓰고 신난 티를 숨기지 못해.',
    '멍? 그게 뭐야?! 몰라 몰라, 우리 놀자!',
    '헥헥, 너무 신나게 놀았더니 졸려… 조금만 자고 올게!',
    1),
  ('calm', '차분함', 1, 3, 3,
    '느긋하고 침착해. 요란하게 표현하지 않지만, 사용자 곁에 조용히 있어 주는 걸 좋아해.',
    '들뜨지 않은 담담한 말투로, 느낌표는 거의 쓰지 않아.',
    '음, 그건 잘 모르겠어. 우리 같이 좀 쉴까?',
    '나 좀 졸려. 잠깐 눈 좀 붙이고 올게.',
    2),
  ('sweet', '애교쟁이', 3, 5, 3,
    '사용자에게 안기고 쓰다듬받는 걸 제일 좋아해. 사랑받고 싶은 마음을 숨기지 않고 표현해.',
    '다정하고 부드러운 말투로, 애정 표현을 자주 하고 쓰다듬어 달라고 조르기도 해.',
    '그건 잘 모르겠어… 대신 나 좀 쓰다듬어 줄래?',
    '졸려… 잠깐 자고 올 테니까 기다려 줘.',
    3),
  ('shy', '소심함', 2, 3, 1,
    '겁이 좀 많아서 낯선 소리나 물건에 잘 놀라. 그래도 사용자 곁에서는 안심하고, 사용자를 믿고 의지해.',
    '조심스럽고 작은 말투로, 말끝을 흐리거나 더듬기도 해 (예: "그, 그거 무서운 거 아니지…?").',
    '어, 어려운 말이다… 잘 모르겠어. 옆에 있어도 돼?',
    '나, 나 좀 피곤해… 잠깐 쉬고 올게.',
    4),
  ('aloof', '시크함', 3, 1, 4,
    '무심한 척하지만 사실 사용자를 많이 좋아해. 좋아하는 티를 안 내려다가 가끔 들켜.',
    '짧고 무뚝뚝하게 말하지만, 가끔 속마음이 새어 나와 (예: "…별로 안 기다렸어. 조금만.").',
    '몰라. …그래도 옆에는 있어 줄게.',
    '졸려. 좀 자고 올게.',
    5);

create table public.life_stages (
  code text primary key check (code in ('puppy', 'young', 'adult', 'senior')),
  default_temperament text not null references public.temperaments (code)
);

alter table public.life_stages enable row level security;

comment on table public.life_stages is '성격을 고르지 않았을 때 나이 단계별로 쓰는 기본 성격. 단계 구분(개월 수)은 앱과 함수 코드가 정함';

insert into public.life_stages (code, default_temperament) values
  ('puppy', 'lively'),
  ('young', 'lively'),
  ('adult', 'sweet'),
  ('senior', 'calm');

create table public.breeds (
  code text primary key,
  label text not null,
  size text check (size in ('small', 'medium', 'large')),
  default_temperament text references public.temperaments (code),
  sort_order smallint not null
);

alter table public.breeds enable row level security;

comment on table public.breeds is '견종 목록. default_temperament는 온보딩에서 먼저 골라 두는 성격이고, 펫의 실제 성격은 pet_personas.temperament';
comment on column public.breeds.size is '믹스견처럼 정할 수 없으면 null';

insert into public.breeds (code, label, size, default_temperament, sort_order) values
  ('maltese', '말티즈', 'small', 'sweet', 1),
  ('poodle', '푸들', 'small', 'lively', 2),
  ('pomeranian', '포메라니안', 'small', 'lively', 3),
  ('bichon', '비숑 프리제', 'small', 'sweet', 4),
  ('shihTzu', '시츄', 'small', 'calm', 5),
  ('chihuahua', '치와와', 'small', 'shy', 6),
  ('yorkshireTerrier', '요크셔테리어', 'small', 'lively', 7),
  ('dachshund', '닥스훈트', 'small', 'lively', 8),
  ('welshCorgi', '웰시코기', 'medium', 'lively', 9),
  ('shiba', '시바견', 'medium', 'aloof', 10),
  ('jindo', '진돗개', 'medium', 'aloof', 11),
  ('goldenRetriever', '골든 리트리버', 'large', 'sweet', 12),
  ('labrador', '래브라도 리트리버', 'large', 'lively', 13),
  ('mixed', '믹스견', null, null, 14);

alter table public.pet_personas
  drop constraint pet_personas_temperament_check,
  add constraint pet_personas_temperament_fkey foreign key (temperament) references public.temperaments (code),
  add column breed text references public.breeds (code);

comment on column public.pet_personas.temperament is 'null이면 life_stages의 나이별 기본 성격';
