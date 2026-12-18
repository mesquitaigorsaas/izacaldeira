-- =====================================================================
-- Banco do site da Iza Caldeira: imóveis, fotos e quem pode cadastrar.
-- Colar inteiro no SQL Editor do Supabase e clicar em Run.
-- Pode rodar de novo sem perder nada.
-- =====================================================================

-- ---------- Quem pode administrar ----------
-- Fica num schema fora da API. Ter login não basta: precisa estar nesta lista.
create schema if not exists privado;
revoke all on schema privado from public, anon;
grant usage on schema privado to authenticated;

create table if not exists privado.admins (
  user_id uuid primary key references auth.users (id) on delete cascade
);
alter table privado.admins enable row level security;
revoke all on privado.admins from public, anon, authenticated;

create or replace function privado.eh_admin() returns boolean
language sql stable security definer set search_path = ''
as $$ select exists (select 1 from privado.admins where user_id = (select auth.uid())) $$;
revoke all on function privado.eh_admin() from public, anon;
grant execute on function privado.eh_admin() to authenticated;

-- A tela do Admin pergunta por aqui se o login está autorizado.
create or replace function public.sou_admin() returns boolean
language sql stable set search_path = ''
as $$ select privado.eh_admin() $$;
revoke all on function public.sou_admin() from public, anon;
grant execute on function public.sou_admin() to authenticated;

-- ---------- Imóveis ----------
create table if not exists public.imoveis (
  id            uuid primary key default gen_random_uuid(),
  nome          text not null check (char_length(btrim(nome)) between 1 and 120),
  tipo          text not null check (tipo in ('planta', 'lancamento', 'pronto', 'casa')),
  selo          text check (char_length(selo) <= 40),
  local         text not null check (char_length(btrim(local)) between 1 and 120),
  descricao     text not null default '' check (char_length(descricao) <= 600),
  quartos       smallint check (quartos between 0 and 50),
  suites        smallint check (suites between 0 and 50),
  vagas         smallint check (vagas between 0 and 50),
  area          numeric(9, 2) check (area > 0),
  preco         numeric(12, 2) check (preco > 0),
  a_partir_de   boolean not null default false,
  fotos         text[] not null default '{}' check (cardinality(fotos) <= 10),
  publicado     boolean not null default false,
  destaque      boolean not null default false,
  criado_em     timestamptz not null default now(),
  atualizado_em timestamptz not null default now()
);

create or replace function privado.marca_atualizacao() returns trigger
language plpgsql set search_path = ''
as $$ begin new.atualizado_em := now(); return new; end $$;
drop trigger if exists imoveis_atualizado on public.imoveis;
create trigger imoveis_atualizado before update on public.imoveis
  for each row execute function privado.marca_atualizacao();

alter table public.imoveis enable row level security;
revoke all on public.imoveis from public, anon, authenticated;
grant select on public.imoveis to anon;
grant select, insert, update, delete on public.imoveis to authenticated;

drop policy if exists "visitante ve publicados" on public.imoveis;
create policy "visitante ve publicados" on public.imoveis
  for select to anon using (publicado);
drop policy if exists "logado ve publicados, admin ve tudo" on public.imoveis;
create policy "logado ve publicados, admin ve tudo" on public.imoveis
  for select to authenticated using (publicado or (select privado.eh_admin()));
drop policy if exists "admin cadastra" on public.imoveis;
create policy "admin cadastra" on public.imoveis
  for insert to authenticated with check ((select privado.eh_admin()));
drop policy if exists "admin altera" on public.imoveis;
create policy "admin altera" on public.imoveis
  for update to authenticated using ((select privado.eh_admin())) with check ((select privado.eh_admin()));
drop policy if exists "admin exclui" on public.imoveis;
create policy "admin exclui" on public.imoveis
  for delete to authenticated using ((select privado.eh_admin()));

-- ---------- Fotos ----------
-- Pasta pública para leitura (as fotos aparecem no site), até 5 MB por foto.
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('imoveis', 'imoveis', true, 5242880, array['image/jpeg', 'image/png', 'image/webp'])
on conflict (id) do update set public = excluded.public,
  file_size_limit = excluded.file_size_limit, allowed_mime_types = excluded.allowed_mime_types;

drop policy if exists "admin lista fotos de imoveis" on storage.objects;
create policy "admin lista fotos de imoveis" on storage.objects
  for select to authenticated using (bucket_id = 'imoveis' and (select privado.eh_admin()));
drop policy if exists "admin envia fotos de imoveis" on storage.objects;
create policy "admin envia fotos de imoveis" on storage.objects
  for insert to authenticated with check (bucket_id = 'imoveis' and (select privado.eh_admin()));
drop policy if exists "admin apaga fotos de imoveis" on storage.objects;
create policy "admin apaga fotos de imoveis" on storage.objects
  for delete to authenticated using (bucket_id = 'imoveis' and (select privado.eh_admin()));
