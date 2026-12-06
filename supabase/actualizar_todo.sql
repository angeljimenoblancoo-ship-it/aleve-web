-- ALÉVÉ + FB Boxing: actualización completa (migración v2 + precios oficiales de ALÉVÉ)
-- Ejecutar UNA sola vez en el SQL Editor del proyecto "aleve" después de restaurarlo.

-- 1) Disciplina en planes y plan de FB Boxing
alter table plans add column if not exists discipline text not null default 'cycling' check (discipline in ('cycling','boxeo'));

insert into plans(name, price, days, description, discipline, active, featured)
select 'FB Boxing mensual', 120, 30, '12 clases al mes. Desde los 5 años.', 'boxeo', true, false
where not exists (select 1 from plans where discipline = 'boxeo');

-- 2) Desactivar planes de ejemplo antiguos de ALÉVÉ (sin borrar historial de socios)
update plans
set active = false
where discipline = 'cycling'
  and name in ('Clase suelta', 'Pack 4 clases', 'Pack 8 clases', 'Mensual ilimitado');

-- 3) Insertar o actualizar planes oficiales de ALÉVÉ
insert into plans(name, price, days, description, discipline, active, featured)
select v.name, v.price, v.days, v.description, 'cycling', true, v.featured
from (values
  ('Clase individual', 10, 1, '1 clase. Reserva tu bici y entrena a tu ritmo.', false),
  ('Starter', 69, 30, '7 clases. Ideal para iniciar tu rutina.', false),
  ('Power', 109, 30, '12 clases. Más clases y más energía.', false),
  ('Pro', 179, 30, '20 clases. Constancia y resultados visibles.', true),
  ('Elite', 329, 60, '40 clases. Máxima evolución sin límites.', false)
) as v(name, price, days, description, featured)
where not exists (
  select 1 from plans p where p.name = v.name and p.discipline = 'cycling'
);

-- 4) Horarios reales de ALÉVÉ
delete from schedule;
insert into schedule(dow, at, kind, coach)
select d, t::time, 'cycling', 'Ale Mendoza'
from generate_series(1,5) d, unnest(array['07:00','09:00','18:30','20:30']) t;
insert into schedule(dow, at, kind, coach) values
  (6,'07:00','cycling','Ale Mendoza'),
  (6,'09:00','cycling','Ale Mendoza');

-- 5) Tabla de noticias con RLS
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

-- 6) Bucket público "news" para imágenes y videos
insert into storage.buckets(id, name, public) values ('news', 'news', true) on conflict (id) do nothing;
drop policy if exists news_files_read on storage.objects;
drop policy if exists news_files_ins on storage.objects;
drop policy if exists news_files_upd on storage.objects;
drop policy if exists news_files_del on storage.objects;
create policy news_files_read on storage.objects for select to public using (bucket_id = 'news');
create policy news_files_ins on storage.objects for insert to authenticated with check (bucket_id = 'news' and is_staff());
create policy news_files_upd on storage.objects for update to authenticated using (bucket_id = 'news' and is_staff()) with check (bucket_id = 'news' and is_staff());
create policy news_files_del on storage.objects for delete to authenticated using (bucket_id = 'news' and is_staff());

-- Verificación final: debe mostrar los 5 planes de ALÉVÉ + FB Boxing activos
select id, name, price, days, discipline, active, featured
from plans
where active = true
order by discipline, price;
