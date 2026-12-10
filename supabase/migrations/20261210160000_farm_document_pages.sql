-- Store an image document as one metadata row with ordered private file pages.

alter table public.farm_documents
  add column if not exists storage_paths text[] not null default array[]::text[],
  add column if not exists page_content_types text[] not null default array[]::text[],
  add column if not exists page_file_sizes integer[] not null default array[]::integer[];

update public.farm_documents
set storage_paths = array[storage_path],
    page_content_types = array[content_type],
    page_file_sizes = array[file_size]
where cardinality(storage_paths) = 0
   or cardinality(page_content_types) = 0
   or cardinality(page_file_sizes) = 0;

alter table public.farm_documents
  drop constraint if exists farm_documents_file_size_check,
  drop constraint if exists farm_documents_pages_check;

alter table public.farm_documents
  add constraint farm_documents_file_size_check
    check (file_size between 1 and 157286400),
  add constraint farm_documents_pages_check
    check (
      cardinality(storage_paths) between 1 and 10
      and storage_path = storage_paths[1]
      and cardinality(page_content_types) = cardinality(storage_paths)
      and cardinality(page_file_sizes) = cardinality(storage_paths)
      and page_content_types <@ array[
        'application/pdf', 'image/jpeg', 'image/png', 'image/webp'
      ]::text[]
      and 0 < all(page_file_sizes)
      and 15728640 >= all(page_file_sizes)
      and (
        content_type <> 'application/pdf'
        or cardinality(storage_paths) = 1
      )
      and (
        cardinality(storage_paths) = 1
        or not ('application/pdf' = any(page_content_types))
      )
    );

grant update (
  title,
  description,
  category,
  storage_path,
  storage_paths,
  page_content_types,
  page_file_sizes
) on public.farm_documents to authenticated;
