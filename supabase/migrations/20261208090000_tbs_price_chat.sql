-- Private, participant-only conversations for TBS price inquiries.

create table if not exists public.tbs_chat_conversations (
  id uuid primary key default gen_random_uuid(),
  buyer_id uuid not null references public.profiles (id) on delete restrict,
  seller_id uuid not null references public.profiles (id) on delete restrict,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint tbs_chat_conversations_buyer_seller_unique unique (buyer_id, seller_id),
  constraint tbs_chat_conversations_distinct_participants check (buyer_id <> seller_id)
);

create table if not exists public.tbs_chat_messages (
  id uuid primary key default gen_random_uuid(),
  conversation_id uuid not null references public.tbs_chat_conversations (id) on delete cascade,
  sender_id uuid not null references public.profiles (id) on delete restrict,
  body text not null check (char_length(btrim(body)) between 1 and 4000),
  created_at timestamptz not null default now()
);

create index if not exists tbs_chat_messages_conversation_created_idx
  on public.tbs_chat_messages (conversation_id, created_at, id);
create index if not exists tbs_chat_conversations_buyer_updated_idx
  on public.tbs_chat_conversations (buyer_id, updated_at desc);
create index if not exists tbs_chat_conversations_seller_updated_idx
  on public.tbs_chat_conversations (seller_id, updated_at desc);

alter table public.tbs_chat_conversations enable row level security;
alter table public.tbs_chat_messages enable row level security;
revoke all on table public.tbs_chat_conversations, public.tbs_chat_messages
  from public, anon, authenticated;
grant select on table public.tbs_chat_messages to authenticated;
grant insert (conversation_id, sender_id, body)
  on table public.tbs_chat_messages to authenticated;

create or replace function public.tbs_chat_is_participant(p_conversation_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from public.tbs_chat_conversations as conversation
    where conversation.id = p_conversation_id
      and (
        conversation.buyer_id = (select auth.uid())
        or conversation.seller_id = (select auth.uid())
      )
  )
$$;

drop policy if exists "Chat participants can read TBS messages" on public.tbs_chat_messages;
create policy "Chat participants can read TBS messages"
  on public.tbs_chat_messages for select to authenticated
  using (public.tbs_chat_is_participant(conversation_id));

drop policy if exists "Participants can send their own TBS messages" on public.tbs_chat_messages;
create policy "Participants can send their own TBS messages"
  on public.tbs_chat_messages for insert to authenticated
  with check (
    sender_id = (select auth.uid())
    and public.tbs_chat_is_participant(conversation_id)
  );

create or replace function public.set_tbs_chat_conversation_updated_at()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  update public.tbs_chat_conversations
  set updated_at = now()
  where id = new.conversation_id;
  return new;
end;
$$;

drop trigger if exists set_tbs_chat_conversation_updated_at on public.tbs_chat_messages;
create trigger set_tbs_chat_conversation_updated_at
  after insert on public.tbs_chat_messages
  for each row execute function public.set_tbs_chat_conversation_updated_at();

create or replace function public.marketplace_start_tbs_chat(p_vendor_id uuid)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  current_user_id uuid := auth.uid();
  current_role text;
  vendor_role text;
  created_conversation_id uuid;
begin
  if current_user_id is null then
    raise exception 'Authentication required';
  end if;

  current_role := public.sawitq_current_role();
  if current_role is null or current_role not in (
    'petani_mandiri', 'kelompok', 'kud'
  ) then
    raise exception 'Only farmer accounts can start a TBS price chat';
  end if;
  if p_vendor_id is null or p_vendor_id = current_user_id then
    raise exception 'Invalid TBS price vendor';
  end if;

  select profile.role::text into vendor_role
  from public.profiles as profile
  where profile.id = p_vendor_id;
  if vendor_role is null or vendor_role not in ('pabrik', 'lapak') then
    raise exception 'The selected account cannot receive TBS price inquiries';
  end if;

  insert into public.tbs_chat_conversations (buyer_id, seller_id)
  values (current_user_id, p_vendor_id)
  on conflict (buyer_id, seller_id) do nothing
  returning id into created_conversation_id;

  if created_conversation_id is null then
    select conversation.id into created_conversation_id
    from public.tbs_chat_conversations as conversation
    where conversation.buyer_id = current_user_id
      and conversation.seller_id = p_vendor_id;
  end if;
  return created_conversation_id;
end;
$$;

create or replace function public.marketplace_list_tbs_chats()
returns table (
  conversation_id uuid,
  buyer_id uuid,
  seller_id uuid,
  other_party_id uuid,
  other_party_name text,
  other_party_role text,
  latest_message text,
  latest_message_sender_id uuid,
  latest_message_at timestamptz,
  created_at timestamptz,
  updated_at timestamptz
)
language sql
stable
security definer
set search_path = ''
as $$
  select
    conversation.id,
    conversation.buyer_id,
    conversation.seller_id,
    case when conversation.buyer_id = (select auth.uid())
      then seller.id else buyer.id end,
    case when conversation.buyer_id = (select auth.uid())
      then seller.full_name else buyer.full_name end,
    case when conversation.buyer_id = (select auth.uid())
      then seller.role::text else buyer.role::text end,
    latest.body,
    latest.sender_id,
    latest.created_at,
    conversation.created_at,
    conversation.updated_at
  from public.tbs_chat_conversations as conversation
  join public.profiles as buyer on buyer.id = conversation.buyer_id
  join public.profiles as seller on seller.id = conversation.seller_id
  left join lateral (
    select message.body, message.sender_id, message.created_at
    from public.tbs_chat_messages as message
    where message.conversation_id = conversation.id
    order by message.created_at desc, message.id desc
    limit 1
  ) as latest on true
  where (select auth.uid()) is not null
    and (
      conversation.buyer_id = (select auth.uid())
      or conversation.seller_id = (select auth.uid())
    )
  order by conversation.updated_at desc, conversation.id
$$;

revoke all on function public.set_tbs_chat_conversation_updated_at() from public, anon, authenticated;
revoke all on function public.marketplace_start_tbs_chat(uuid) from public, anon, authenticated;
revoke all on function public.marketplace_list_tbs_chats() from public, anon, authenticated;
revoke all on function public.tbs_chat_is_participant(uuid) from public, anon, authenticated;
grant execute on function public.marketplace_start_tbs_chat(uuid) to authenticated;
grant execute on function public.marketplace_list_tbs_chats() to authenticated;
grant execute on function public.tbs_chat_is_participant(uuid) to authenticated;

comment on table public.tbs_chat_conversations is
  'TBS price inquiry conversations; participant metadata is exposed only through a guarded RPC.';
comment on table public.tbs_chat_messages is
  'TBS chat messages; participants can read and append messages, with no update/delete access.';
