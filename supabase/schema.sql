-- ALÉVÉ: esquema para Supabase. Pegar completo en SQL Editor y ejecutar una vez.

create table staff(
  user_id uuid primary key references auth.users on delete cascade,
  role text not null check (role in ('owner','reception','coach')),
  name text
);
create table plans(
  id serial primary key,
  name text not null,
  price numeric(8,2) not null check (price >= 0),
  days int not null check (days > 0),
  description text,
  discipline text not null default 'cycling' check (discipline in ('cycling','boxeo','combo')),
  active boolean not null default true,
  featured boolean not null default false
);
create table members(
  id uuid primary key default gen_random_uuid(),
  dni text not null unique check (dni ~ '^[0-9]{8}$'),
  full_name text not null,
  phone text,
  created_at timestamptz not null default now()
);
create table memberships(
  id uuid primary key default gen_random_uuid(),
  member_id uuid not null references members on delete cascade,
  plan_id int references plans,
  starts_on date not null,
  ends_on date not null,
  amount numeric(8,2) not null,
  created_at timestamptz not null default now()
);
create table payments(
  id uuid primary key default gen_random_uuid(),
  member_id uuid not null references members on delete cascade,
  membership_id uuid references memberships on delete set null,
  amount numeric(8,2) not null,
  method text not null check (method in ('efectivo','yape','plin','transferencia')),
  paid_at timestamptz not null default now(),
  created_by uuid default auth.uid()
);
create table cash_movements(
  id uuid primary key default gen_random_uuid(),
  kind text not null check (kind in ('ingreso','gasto')),
  concept text not null,
  amount numeric(8,2) not null check (amount > 0),
  method text not null check (method in ('efectivo','yape','plin','transferencia')),
  at timestamptz not null default now(),
  created_by uuid default auth.uid()
);
create table checkins(
  id uuid primary key default gen_random_uuid(),
  member_id uuid not null references members on delete cascade,
  at timestamptz not null default now(),
  created_by uuid default auth.uid()
);
create index on memberships(member_id, ends_on desc);
create index on payments(paid_at);
create index on checkins(at desc);
create index on cash_movements(at desc);

-- Ayudantes
create function today_pe() returns date language sql stable set search_path = public as
$$ select (now() at time zone 'America/Lima')::date $$;
create function is_staff() returns boolean language sql stable security definer set search_path = public as
$$ select exists(select 1 from staff where user_id = auth.uid() and role in ('owner','reception')) $$;
create function is_owner() returns boolean language sql stable security definer set search_path = public as
$$ select exists(select 1 from staff where user_id = auth.uid() and role = 'owner') $$;

create view member_status with (security_invoker = true) as
  select m.*, (select max(s.ends_on) from memberships s where s.member_id = m.id) as ends_on
  from members m;

-- Seguridad por filas
alter table staff enable row level security;
alter table plans enable row level security;
alter table members enable row level security;
alter table memberships enable row level security;
alter table payments enable row level security;
alter table checkins enable row level security;
alter table cash_movements enable row level security;

create policy staff_self on staff for select to authenticated using (user_id = auth.uid());
create policy plans_public on plans for select to anon using (active);
create policy plans_staff on plans for select to authenticated using (is_staff());
create policy plans_staff_ins on plans for insert to authenticated with check (is_staff());
create policy plans_staff_upd on plans for update to authenticated using (is_staff()) with check (is_staff());
create policy members_sel on members for select to authenticated using (is_staff());
create policy members_ins on members for insert to authenticated with check (is_staff());
create policy members_upd on members for update to authenticated using (is_staff()) with check (is_staff());
create policy members_del on members for delete to authenticated using (is_owner());
create policy memberships_sel on memberships for select to authenticated using (is_staff());
create policy payments_sel on payments for select to authenticated using (is_staff());
create policy cash_sel on cash_movements for select to authenticated using (is_staff());
create policy cash_ins on cash_movements for insert to authenticated with check (is_staff());
create policy cash_del on cash_movements for delete to authenticated using (is_owner());
create policy checkins_sel on checkins for select to authenticated using (is_staff());

-- Cobrar y renovar: crea la membresía y el pago en una sola operación
create function register_renewal(p_member uuid, p_plan int, p_method text)
returns date language plpgsql security definer set search_path = public as $$
declare pl plans%rowtype; st date; en date; mid uuid;
begin
  if not is_staff() then raise exception 'Sin permisos'; end if;
  select * into pl from plans where id = p_plan and active;
  if not found then raise exception 'Plan no válido'; end if;
  select greatest(today_pe(), coalesce(max(ends_on) + 1, today_pe())) into st
    from memberships where member_id = p_member;
  en := st + pl.days - 1;
  insert into memberships(member_id, plan_id, starts_on, ends_on, amount)
    values (p_member, pl.id, st, en, pl.price) returning id into mid;
  insert into payments(member_id, membership_id, amount, method)
    values (p_member, mid, pl.price, p_method);
  return en;
end $$;

-- Control de ingreso por DNI
create function checkin(p_dni text)
returns json language plpgsql security definer set search_path = public as $$
declare m members%rowtype; en date; d date := today_pe();
begin
  if not is_staff() then raise exception 'Sin permisos'; end if;
  select * into m from members where dni = p_dni;
  if not found then return json_build_object('found', false); end if;
  select max(ends_on) into en from memberships where member_id = m.id;
  insert into checkins(member_id) values (m.id);
  return json_build_object('found', true, 'name', m.full_name, 'ends_on', en,
    'active', coalesce(en >= d, false), 'days_left', coalesce(en - d, 0));
end $$;

-- Asistencia de hoy para coaches: nombre, hora y vigencia. Sin DNI, teléfono ni pagos.
create function coach_attendance()
returns table(full_name text, at timestamptz, active boolean, first_visit boolean)
language sql stable security definer set search_path = public as $$
  select m.full_name, c.at,
    coalesce((select max(s.ends_on) from memberships s where s.member_id = m.id) >= today_pe(), false),
    (select count(*) from checkins x where x.member_id = m.id) = 1
  from checkins c join members m on m.id = c.member_id
  where (c.at at time zone 'America/Lima')::date = today_pe()
    and exists(select 1 from staff where user_id = auth.uid())
  order by c.at desc
$$;

revoke all on function register_renewal(uuid, int, text), checkin(text), coach_attendance() from public, anon;
grant execute on function register_renewal(uuid, int, text), checkin(text), coach_attendance() to authenticated;

revoke all on function is_staff(), is_owner() from public, anon;
grant execute on function is_staff(), is_owner() to authenticated;

-- Planes iniciales (el dueño puede cambiar precios desde el panel)
insert into plans(name, price, days, description, discipline, featured) values
  ('1 Clase',      10,  1,  '1 clase. Reserva tu bici y entrena con energía a tu ritmo.',                     'cycling', false),
  ('7 Clases',     60,  30, '7 clases. Ideal para iniciar tu rutina, quemar calorías y mejorar resistencia.', 'cycling', false),
  ('12 Clases',    110, 30, '12 clases. Constancia semana a semana para tonificar tu cuerpo.',                'cycling', true),
  ('24 Clases',    224, 60, '24 clases. Máxima constancia y resultados visibles.',                            'cycling', false),
  ('Clase suelta', 12,  1,  '1 sesión de boxeo mixto. Pon tus límites a prueba.',                             'boxeo',   false),
  ('Mes completo', 120, 30, '12 clases al mes (L a S, 6:00 a. m. a 10:00 p. m.). Mixto desde los 5 años.',   'boxeo',   true),
  ('Pack Starter', 30,  15, '3 clases combinadas (1 Ciclo + 2 Box). Entrena más, por menos.',                 'combo',   false),
  ('Pack Power',   50,  30, '5 clases combinadas (3 Ciclo + 2 Box). Cardio intenso y potencia de ring.',      'combo',   false),
  ('Pack Elite',   95,  30, '10 clases combinadas (5 Ciclo + 5 Box). Dos disciplinas, una sola pasión.',      'combo',   true);

-- Horarios de clases (los editan dueño y recepción desde el panel; la web los lee)
create table schedule(
  id serial primary key,
  dow int not null check (dow between 0 and 6),
  at time not null,
  kind text not null check (kind in ('cycling','boxeo')),
  coach text,
  active boolean not null default true
);
create index on schedule(dow, at);
alter table schedule enable row level security;
create policy schedule_public on schedule for select to anon using (active);
create policy schedule_auth_sel on schedule for select to authenticated using (active or is_staff());
create policy schedule_staff_ins on schedule for insert to authenticated with check (is_staff());
create policy schedule_staff_upd on schedule for update to authenticated using (is_staff()) with check (is_staff());
create policy schedule_staff_del on schedule for delete to authenticated using (is_staff());
insert into schedule(dow, at, kind, coach)
select d, '08:30'::time, 'cycling', 'Ale Mendoza' from generate_series(2,5) d;
insert into schedule(dow, at, kind, coach)
select d, '18:30'::time, 'cycling', 'Ale Mendoza' from generate_series(1,5) d;
insert into schedule(dow, at, kind, coach)
select d, '20:00'::time, 'cycling', 'Geanina' from generate_series(1,5) d;
insert into schedule(dow, at, kind, coach) values (6,'09:00'::time,'cycling','Ale Mendoza');

-- (Planes de FB Boxing y combinados incluidos arriba)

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
