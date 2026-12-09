insert into storage.buckets(id,name,public,file_size_limit,allowed_mime_types)
values ('deluxe-voting-nominees','deluxe-voting-nominees',true,10485760,array['image/jpeg','image/png','image/webp','image/gif'])
on conflict (id) do update set public=true,file_size_limit=10485760,allowed_mime_types=excluded.allowed_mime_types;
drop policy if exists "Public can view Deluxe voting nominee images" on storage.objects;
create policy "Public can view Deluxe voting nominee images" on storage.objects for select to anon,authenticated using (bucket_id='deluxe-voting-nominees');
drop policy if exists "Admins upload Deluxe voting nominee images" on storage.objects;
create policy "Admins upload Deluxe voting nominee images" on storage.objects for insert to authenticated with check (bucket_id='deluxe-voting-nominees' and (select public.is_admin()));
drop policy if exists "Admins update Deluxe voting nominee images" on storage.objects;
create policy "Admins update Deluxe voting nominee images" on storage.objects for update to authenticated using (bucket_id='deluxe-voting-nominees' and (select public.is_admin())) with check (bucket_id='deluxe-voting-nominees' and (select public.is_admin()));
drop policy if exists "Admins delete Deluxe voting nominee images" on storage.objects;
create policy "Admins delete Deluxe voting nominee images" on storage.objects for delete to authenticated using (bucket_id='deluxe-voting-nominees' and (select public.is_admin()));