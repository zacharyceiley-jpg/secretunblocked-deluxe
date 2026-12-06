-- Ensure the word-filter regular expressions use PostgreSQL's word-boundary escapes.
create or replace function public.apply_community_word_filter()
returns trigger
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  blocked_word text;
  a uuid;
  b uuid;
begin
  if new.content is null or new.content = '' then
    return new;
  end if;

  if tg_table_name = 'friend_messages' then
    a := least(new.sender_id::text,new.recipient_id::text)::uuid;
    b := greatest(new.sender_id::text,new.recipient_id::text)::uuid;
    if exists (
      select 1 from public.friend_chat_settings s
      where s.user_a=a and s.user_b=b and s.test_privileges_enabled=true
    ) then
      return new;
    end if;
  end if;

  for blocked_word in
    select word from public.community_word_filter order by char_length(word) desc
  loop
    new.content := regexp_replace(
      new.content,
      E'\\m' || blocked_word || E'\\M',
      '####',
      'gi'
    );
  end loop;
  return new;
end;
$$;
