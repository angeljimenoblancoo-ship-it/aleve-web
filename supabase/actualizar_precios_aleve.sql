-- Actualización de planes oficiales de ALÉVÉ Indoor Cycling
-- Ejecutar en el SQL Editor de Supabase si tu proyecto ya tenía los planes de ejemplo anteriores.

update plans set active = false where discipline = 'cycling' and name in ('Clase suelta', 'Pack 4 clases', 'Pack 8 clases', 'Mensual ilimitado');

insert into plans(name, price, days, description, discipline, active, featured)
select v.name, v.price, v.days, v.description, 'cycling', true, v.featured
from (values
  ('Clase individual', 10, 1, '1 clase. Reserva tu bici y entrena a tu ritmo.', false),
  ('Starter', 69, 30, '7 clases. Ideal para iniciar tu rutina.', false),
  ('Power', 109, 30, '12 clases. Más clases y más energía.', false),
  ('Pro', 179, 30, '20 clases. Constancia y resultados visibles.', true),
  ('Elite', 329, 60, '40 clases. Máxima evolución sin límites.', false)
) as v(name, price, days, description, featured)
where not exists (select 1 from plans p where p.name = v.name and p.discipline = 'cycling');
