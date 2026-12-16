-- ALÉVÉ + FB Boxing: actualización completa de planes oficiales (ALÉVÉ, FB Boxing y Paquetes Combinados)
-- Ejecutar en el SQL Editor del proyecto "aleve" en Supabase (idempotente).

-- 1) Permitir disciplinas 'cycling', 'boxeo' y 'combo' en plans
alter table plans add column if not exists discipline text not null default 'cycling';
do $$
declare c record;
begin
  for c in
    select conname from pg_constraint
    where conrelid = 'public.plans'::regclass and contype = 'c'
      and pg_get_constraintdef(oid) ilike '%discipline%'
  loop
    execute format('alter table public.plans drop constraint if exists %I', c.conname);
  end loop;
end $$;
alter table plans add constraint plans_discipline_check check (discipline in ('cycling','boxeo','combo'));

-- 2) Desactivar planes antiguos sin borrar historial de membresías
update plans
set active = false
where (discipline = 'cycling' and name in ('Clase suelta', 'Clase individual', 'Pack 4 clases', 'Pack 8 clases', 'Mensual ilimitado', 'Starter', 'Power', 'Pro', 'Elite'))
   or (discipline = 'boxeo' and name in ('FB Boxing mensual'));

-- 3) Upsert de planes oficiales vigentes (ALÉVÉ, FB Boxing y Combinados)
do $$
declare
  r record;
  existing_id int;
begin
  for r in
    select * from (values
      -- ALÉVÉ Indoor Cycling
      ('1 Clase',      10,  1,  '1 clase. Reserva tu bici y entrena con energía a tu ritmo.',                     'cycling', false),
      ('7 Clases',     60,  30, '7 clases. Ideal para iniciar tu rutina, quemar calorías y mejorar resistencia.', 'cycling', false),
      ('12 Clases',    110, 30, '12 clases. Constancia semana a semana para tonificar tu cuerpo.',                'cycling', true),
      ('24 Clases',    224, 60, '24 clases. Máxima constancia y resultados visibles.',                            'cycling', false),
      -- FB Boxing
      ('Clase suelta', 12,  1,  '1 sesión de boxeo mixto. Pon tus límites a prueba.',                             'boxeo',   false),
      ('Mes completo', 120, 30, '12 clases al mes (L a S, 6:00 a. m. a 10:00 p. m.). Mixto desde los 5 años.',   'boxeo',   true),
      -- ALÉVÉ & FB · Paquetes Combinados
      ('Pack Starter', 30,  15, '3 clases combinadas (1 Ciclo + 2 Box). Entrena más, por menos.',                 'combo',   false),
      ('Pack Power',   50,  30, '5 clases combinadas (3 Ciclo + 2 Box). Cardio intenso y potencia de ring.',      'combo',   false),
      ('Pack Elite',   95,  30, '10 clases combinadas (5 Ciclo + 5 Box). Dos disciplinas, una sola pasión.',      'combo',   true)
    ) as v(name, price, days, description, discipline, featured)
  loop
    select id into existing_id
    from plans
    where name = r.name and discipline = r.discipline
    order by id
    limit 1;

    if existing_id is not null then
      update plans
      set price = r.price, days = r.days, description = r.description, active = true, featured = r.featured
      where id = existing_id;
    else
      insert into plans(name, price, days, description, discipline, active, featured)
      values (r.name, r.price, r.days, r.description, r.discipline, true, r.featured);
    end if;
  end loop;
end $$;

-- 4) Horarios reales de ALÉVÉ
delete from schedule;
insert into schedule(dow, at, kind, coach)
select d, '08:30'::time, 'cycling', 'Ale Mendoza' from generate_series(2,5) d;
insert into schedule(dow, at, kind, coach)
select d, '18:30'::time, 'cycling', 'Ale Mendoza' from generate_series(1,5) d;
insert into schedule(dow, at, kind, coach)
select d, '20:00'::time, 'cycling', 'Geanina' from generate_series(1,5) d;
insert into schedule(dow, at, kind, coach) values
  (6,'09:00'::time,'cycling','Ale Mendoza');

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

-- Verificación final: debe mostrar los 9 planes activos (4 ALÉVÉ, 2 FB Boxing y 3 Combinados)
select id, name, price, days, discipline, active, featured
from plans
where active = true
order by case discipline when 'cycling' then 1 when 'boxeo' then 2 else 3 end, price;
