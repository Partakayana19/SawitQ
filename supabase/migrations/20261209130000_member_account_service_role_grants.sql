-- The create-organization-member Edge Function uses the Supabase service-role
-- client for the privileged member/Auth link workflow. Keep these grants
-- limited to the exact tables and operations it needs.

grant select, insert, update, delete
  on table public.organization_members
  to service_role;

grant select on table public.profiles to service_role;
grant update (role) on table public.profiles to service_role;