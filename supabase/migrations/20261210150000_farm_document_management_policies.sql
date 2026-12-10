-- Repair private document storage authorization and allow metadata editing.
-- The first path segment must match a farm owned by the authenticated profile.

alter table public.farm_documents
  add column if not exists description text not null default 'Tanpa keterangan';

do $$
begin
  if not exists (
    select 1 from pg_constraint
    where conname = 'farm_documents_description_check'
      and conrelid = 'public.farm_documents'::regclass
  ) then
    alter table public.farm_documents
      add constraint farm_documents_description_check
      check (char_length(btrim(description)) between 1 and 500);
  end if;
end $$;

alter table public.farm_documents enable row level security;
revoke update on public.farm_documents from anon, authenticated;
grant update (title, description, category, storage_path)
  on public.farm_documents to authenticated;

drop policy if exists "Farm owners can read their farm documents"
  on public.farm_documents;
create policy "Farm owners can read their farm documents"
  on public.farm_documents for select to authenticated
  using (exists (
    select 1 from public.farms farm
    where farm.id = farm_documents.farm_id
      and farm.owner_id = (select auth.uid())
  ));

drop policy if exists "Farm owners can upload their farm documents"
  on public.farm_documents;
create policy "Farm owners can upload their farm documents"
  on public.farm_documents for insert to authenticated
  with check (
    uploaded_by = (select auth.uid())
    and exists (
      select 1 from public.farms farm
      where farm.id = farm_documents.farm_id
        and farm.owner_id = (select auth.uid())
    )
  );

drop policy if exists "Farm owners can edit their farm documents"
  on public.farm_documents;
create policy "Farm owners can edit their farm documents"
  on public.farm_documents for update to authenticated
  using (exists (
    select 1 from public.farms farm
    where farm.id = farm_documents.farm_id
      and farm.owner_id = (select auth.uid())
  ))
  with check (exists (
    select 1 from public.farms farm
    where farm.id = farm_documents.farm_id
      and farm.owner_id = (select auth.uid())
  ));

drop policy if exists "Farm owners can delete their farm documents"
  on public.farm_documents;
create policy "Farm owners can delete their farm documents"
  on public.farm_documents for delete to authenticated
  using (exists (
    select 1 from public.farms farm
    where farm.id = farm_documents.farm_id
      and farm.owner_id = (select auth.uid())
  ));

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values (
  'farm-private-documents',
  'farm-private-documents',
  false,
  15728640,
  array['application/pdf', 'image/jpeg', 'image/png', 'image/webp']
)
on conflict (id) do update set
  public = false,
  file_size_limit = excluded.file_size_limit,
  allowed_mime_types = excluded.allowed_mime_types;

drop policy if exists "Farm owners can read private farm document objects"
  on storage.objects;
create policy "Farm owners can read private farm document objects"
  on storage.objects for select to authenticated
  using (
    bucket_id = 'farm-private-documents'
    and exists (
      select 1 from public.farms farm
      where farm.id::text = split_part(storage.objects.name, '/', 1)
        and farm.owner_id = (select auth.uid())
    )
  );

drop policy if exists "Farm owners can upload private farm document objects"
  on storage.objects;
create policy "Farm owners can upload private farm document objects"
  on storage.objects for insert to authenticated
  with check (
    bucket_id = 'farm-private-documents'
    and exists (
      select 1 from public.farms farm
      where farm.id::text = split_part(storage.objects.name, '/', 1)
        and farm.owner_id = (select auth.uid())
    )
  );

drop policy if exists "Farm owners can delete private farm document objects"
  on storage.objects;
create policy "Farm owners can delete private farm document objects"
  on storage.objects for delete to authenticated
  using (
    bucket_id = 'farm-private-documents'
    and exists (
      select 1 from public.farms farm
      where farm.id::text = split_part(storage.objects.name, '/', 1)
        and farm.owner_id = (select auth.uid())
    )
  );
