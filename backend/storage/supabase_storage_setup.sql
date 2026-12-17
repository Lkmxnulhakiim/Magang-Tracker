-- Bersihkan policy lama
drop policy if exists "User can upload to own folder" on storage.objects;
drop policy if exists "User can read own folder" on storage.objects;
drop policy if exists "PT baca CV pelamar" on storage.objects;
drop policy if exists "User can update own folder" on storage.objects;
drop policy if exists "User can delete own folder" on storage.objects;

-- Mahasiswa upload ke folder sendiri
create policy "User can upload to own folder"
on storage.objects for insert to authenticated
with check (
  bucket_id = 'dokumen-magang'
  and (storage.foldername(name))[1] = (auth.jwt() ->> 'sub')
);

-- Pemilik baca folder sendiri
create policy "User can read own folder"
on storage.objects for select to authenticated
using (
  bucket_id = 'dokumen-magang'
  and (storage.foldername(name))[1] = (auth.jwt() ->> 'sub')
);

-- Demo: PT dapat membaca CV di folder applications.
-- Path aplikasi saat ini: <student_uid>/applications/<application_id>/cv_<ts>.pdf
create policy "PT baca CV pelamar"
on storage.objects for select to authenticated
using ( bucket_id = 'dokumen-magang' );

-- Pemilik update file sendiri
create policy "User can update own folder"
on storage.objects for update to authenticated
using (
  bucket_id = 'dokumen-magang'
  and (storage.foldername(name))[1] = (auth.jwt() ->> 'sub')
)
with check (
  bucket_id = 'dokumen-magang'
  and (storage.foldername(name))[1] = (auth.jwt() ->> 'sub')
);

-- Pemilik hapus file sendiri
create policy "User can delete own folder"
on storage.objects for delete to authenticated
using (
  bucket_id = 'dokumen-magang'
  and (storage.foldername(name))[1] = (auth.jwt() ->> 'sub')
);