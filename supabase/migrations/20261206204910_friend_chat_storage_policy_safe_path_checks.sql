
drop policy if exists "friend chat attachments upload participants" on storage.objects;
create policy "friend chat attachments upload participants" on storage.objects
  for insert to authenticated
  with check (
    bucket_id='deluxe-images'
    and (storage.foldername(name))[1]='friend-chat'
    and (storage.foldername(name))[3]=(select auth.uid())::text
    and exists (
      select 1 from public.friendships f
      where f.user_id=(select auth.uid())
        and f.friend_id::text = case
          when split_part((storage.foldername(name))[2],'_',1)=(select auth.uid())::text
          then split_part((storage.foldername(name))[2],'_',2)
          else split_part((storage.foldername(name))[2],'_',1)
        end
    )
  );

drop policy if exists "friend chat attachments delete participants" on storage.objects;
create policy "friend chat attachments delete participants" on storage.objects
  for delete to authenticated
  using (
    bucket_id='deluxe-images'
    and (storage.foldername(name))[1]='friend-chat'
    and exists (
      select 1 from public.friendships f
      where f.user_id=(select auth.uid())
        and f.friend_id::text = case
          when split_part((storage.foldername(name))[2],'_',1)=(select auth.uid())::text
          then split_part((storage.foldername(name))[2],'_',2)
          else split_part((storage.foldername(name))[2],'_',1)
        end
    )
  );
