-- Add a searchable, human-readable description to each private farm document.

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

comment on column public.farm_documents.description is
  'User-provided description of the private farm document, up to 500 characters.';
