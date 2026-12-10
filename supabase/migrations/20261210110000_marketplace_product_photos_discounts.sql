-- Optional marketplace listing photos and discounted/list price display.

alter table public.products
  add column if not exists image_url text,
  add column if not exists original_price numeric(14, 2);

do $$
begin
  if not exists (
    select 1
    from pg_constraint
    where conname = 'products_original_price_check'
      and conrelid = 'public.products'::regclass
  ) then
    alter table public.products
      add constraint products_original_price_check
      check (original_price is null or original_price > price);
  end if;

  if not exists (
    select 1
    from pg_constraint
    where conname = 'products_image_url_length_check'
      and conrelid = 'public.products'::regclass
  ) then
    alter table public.products
      add constraint products_image_url_length_check
      check (image_url is null or char_length(image_url) <= 2048);
  end if;
end;
$$;

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values (
  'marketplace-product-images',
  'marketplace-product-images',
  true,
  5242880,
  array['image/jpeg', 'image/png', 'image/webp']
)
on conflict (id) do update set
  public = excluded.public,
  file_size_limit = excluded.file_size_limit,
  allowed_mime_types = excluded.allowed_mime_types;

drop policy if exists "Public can view marketplace product images" on storage.objects;
create policy "Public can view marketplace product images"
  on storage.objects for select to public
  using (bucket_id = 'marketplace-product-images');

drop policy if exists "Sellers upload marketplace product images" on storage.objects;
create policy "Sellers upload marketplace product images"
  on storage.objects for insert to authenticated
  with check (
    bucket_id = 'marketplace-product-images'
    and (storage.foldername(name))[1] = (select auth.uid())::text
    and (select public.sawitq_current_role()) in ('petani_mandiri', 'kelompok', 'kud')
  );

drop policy if exists "Sellers update marketplace product images" on storage.objects;
create policy "Sellers update marketplace product images"
  on storage.objects for update to authenticated
  using (
    bucket_id = 'marketplace-product-images'
    and (storage.foldername(name))[1] = (select auth.uid())::text
    and (select public.sawitq_current_role()) in ('petani_mandiri', 'kelompok', 'kud')
  )
  with check (
    bucket_id = 'marketplace-product-images'
    and (storage.foldername(name))[1] = (select auth.uid())::text
    and (select public.sawitq_current_role()) in ('petani_mandiri', 'kelompok', 'kud')
  );

drop policy if exists "Sellers delete marketplace product images" on storage.objects;
create policy "Sellers delete marketplace product images"
  on storage.objects for delete to authenticated
  using (
    bucket_id = 'marketplace-product-images'
    and (storage.foldername(name))[1] = (select auth.uid())::text
    and (select public.sawitq_current_role()) in ('petani_mandiri', 'kelompok', 'kud')
  );
