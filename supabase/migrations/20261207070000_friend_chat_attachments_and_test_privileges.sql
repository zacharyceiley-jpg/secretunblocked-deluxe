-- Friend chat image attachments, per-conversation Test Privileges, and attachment cleanup.
alter table public.friend_messages
  add column if not exists image_url text,
  add column if not exists attachment_path text;

create table if not exists public.friend_chat_settings (
  user_a uuid not null references auth.users(id) on delete cascade,
  user_b uuid not null references auth.users(id) on delete cascade,
  test_privileges_enabled boolean not null default false,
  updated_by uuid references auth.users(id) on delete set null,
  updated_at timestamptz not null default now(),
  primary key (user_a,user_b),
  constraint friend_chat_settings_ordered check (user_a < user_b),
  constraint friend_chat_settings_distinct check (user_a <> user_b)
);
alter table public.friend_chat_settings enable row level security;
grant select,insert,update on public.friend_chat_settings to authenticated;
create policy friend_chat_settings_read_involved on public.friend_chat_settings
  for select to authenticated
  using ((select auth.uid()) in (user_a,user_b) or public.is_admin());
create policy friend_chat_settings_admin_insert on public.friend_chat_settings
  for insert to authenticated with check (public.is_admin() and updated_by=(select auth.uid()));
create policy friend_chat_settings_admin_update on public.friend_chat_settings
  for update to authenticated using (public.is_admin())
  with check (public.is_admin() and updated_by=(select auth.uid()));

create policy friend_messages_admin_read on public.friend_messages
  for select to authenticated using (public.is_admin());

create table if not exists public.friend_message_attachment_cleanup (
  path text primary key,
  user_a uuid not null,
  user_b uuid not null,
  queued_at timestamptz not null default now(),
  constraint friend_message_attachment_cleanup_ordered check (user_a < user_b)
);
alter table public.friend_message_attachment_cleanup enable row level security;
grant select,delete on public.friend_message_attachment_cleanup to authenticated;
create policy friend_message_attachment_cleanup_read_participants on public.friend_message_attachment_cleanup
  for select to authenticated using ((select auth.uid()) in (user_a,user_b));
create policy friend_message_attachment_cleanup_delete_participants on public.friend_message_attachment_cleanup
  for delete to authenticated using ((select auth.uid()) in (user_a,user_b));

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

create or replace function public.deluxe_trim_friend_message_history()
returns trigger
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  a uuid;
  b uuid;
begin
  a := least(new.sender_id::text,new.recipient_id::text)::uuid;
  b := greatest(new.sender_id::text,new.recipient_id::text)::uuid;

  perform pg_advisory_xact_lock(hashtextextended(a::text || ':' || b::text, 0));

  insert into public.friend_message_attachment_cleanup(path,user_a,user_b)
  select attachment_path,a,b
  from public.friend_messages
  where attachment_path is not null
    and ((sender_id=new.sender_id and recipient_id=new.recipient_id)
      or (sender_id=new.recipient_id and recipient_id=new.sender_id))
  order by created_at desc,id desc
  offset 100
  on conflict (path) do nothing;

  delete from public.friend_messages
  where id in (
    select id
    from public.friend_messages
    where (sender_id=new.sender_id and recipient_id=new.recipient_id)
       or (sender_id=new.recipient_id and recipient_id=new.sender_id)
    order by created_at desc,id desc
    offset 100
  );
  return new;
end;
$$;

create policy "friend chat attachments upload participants" on storage.objects
  for insert to authenticated
  with check (
    bucket_id='deluxe-images'
    and (storage.foldername(name))[1]='friend-chat'
    and (storage.foldername(name))[3]=(select auth.uid())::text
    and exists (
      select 1 from public.friendships f
      where f.user_id=(select auth.uid())
        and f.friend_id = case
          when split_part((storage.foldername(name))[2],'_',1)=(select auth.uid())::text
          then split_part((storage.foldername(name))[2],'_',2)::uuid
          else split_part((storage.foldername(name))[2],'_',1)::uuid
        end
    )
  );
create policy "friend chat attachments delete participants" on storage.objects
  for delete to authenticated
  using (
    bucket_id='deluxe-images'
    and (storage.foldername(name))[1]='friend-chat'
    and exists (
      select 1 from public.friendships f
      where f.user_id=(select auth.uid())
        and f.friend_id = case
          when split_part((storage.foldername(name))[2],'_',1)=(select auth.uid())::text
          then split_part((storage.foldername(name))[2],'_',2)::uuid
          else split_part((storage.foldername(name))[2],'_',1)::uuid
        end
    )
  );
