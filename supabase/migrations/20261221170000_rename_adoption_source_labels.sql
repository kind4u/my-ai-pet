update public.adoption_sources set label = case code
  when 'shelter' then '테피 보호센터'
  when 'petShop' then '테피샵'
  else label
end;

update public.adoption_sources set description = case code
  when 'shelter' then '희귀 테피를 만날 확률이 켄넬 다음으로 높고, 나이대가 가장 다양해요. 대신 파양할 수 없어요.'
  when 'petShop' then '고를 수 있는 테피가 가장 많고 가장 어린 강아지를 만나요. 대신 희귀 테피는 거의 없어요.'
  when 'kennel' then '희귀 테피를 만날 확률이 가장 높아요. 대신 고를 수 있는 테피가 적고 한두 살이에요.'
  else description
end;
