-- ALÉVÉ + FB Boxing: migración v2.
-- Ejecutar UNA sola vez en el SQL Editor del proyecto Supabase que ya existe.

-- 1) Disciplina en los planes y el plan de FB Boxing
alter table plans add column if not exists discipline text not null default 'cycling' check (discipline in ('cycling','boxeo'));
insert into plans(name, price, days, description, discipline)
select 'FB Boxing mensual', 120, 30, '12 clases al mes. Desde los 5 años.', 'boxeo'
where not exists (select 1 from plans where discipline = 'boxeo');

-- 2) Horarios reales de ALÉVÉ (reemplazan los de ejemplo)
delete from schedule;
insert into schedule(dow, at, kind, coach)
select d, t::time, 'cycling', 'Ale Mendoza' from generate_series(1,5) d, unnest(array['07:00','09:00','18:30','20:30']) t;
insert into schedule(dow, at, kind, coach) values (6,'07:00','cycling','Ale Mendoza'),(6,'09:00','cycling','Ale Mendoza');

-- 3) Noticias (imágenes y videos que se muestran en la web)
create table if not exists news(
  id serial primary key,
  title text not null,
  body text,
  image_url text,
  video_url text,
  published boolean not null default true,
  created_at timestamptz not null default now(),
  created_by uuid default auth.uid()
);
alter table news enable row level security;
drop policy if exists news_public on news;
drop policy if exists news_auth_sel on news;
drop policy if exists news_staff_ins on news;
drop policy if exists news_staff_upd on news;
drop policy if exists news_staff_del on news;
create policy news_public on news for select to anon using (published);
create policy news_auth_sel on news for select to authenticated using (published or is_staff());
create policy news_staff_ins on news for insert to authenticated with check (is_staff());
create policy news_staff_upd on news for update to authenticated using (is_staff()) with check (is_staff());
create policy news_staff_del on news for delete to authenticated using (is_staff());

-- 4) Carpeta pública para esas imágenes y videos
insert into storage.buckets(id, name, public) values ('news', 'news', true) on conflict (id) do nothing;
drop policy if exists news_files_read on storage.objects;
drop policy if exists news_files_ins on storage.objects;
drop policy if exists news_files_del on storage.objects;
create policy news_files_read on storage.objects for select to public using (bucket_id = 'news');
create policy news_files_ins on storage.objects for insert to authenticated with check (bucket_id = 'news' and is_staff());
create policy news_files_del on storage.objects for delete to authenticated using (bucket_id = 'news' and is_staff());
