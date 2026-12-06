# ALÉVÉ + FB Boxing: web y panel de gestión

## Qué trae
- `index.html`: la web pública con las dos marcas (ALÉVÉ en rosa, FB Boxing en rojo, sobre negro).
- `demo.html`: el panel en **modo demostración**. Funciona sin internet y sin base de datos, con datos de ejemplo y tres roles (dueño, recepción y coach). Es lo que conviene abrir para mostrarle el sistema al cliente.
- `admin/index.html`: el panel real, conectado a Supabase.
- `supabase/schema.sql`: la base de datos completa (para montarla desde cero).
- `supabase/migracion_v2.sql`: lo nuevo, para el proyecto Supabase que **ya existe** (ver abajo).
- `fotos/`: las fotos y los logos.

Todos los HTML son **autocontenidos**: llevan dentro las fotos, la librería y la conexión. Extrae el ZIP completo (click derecho, Extraer todo) antes de abrirlos.

## Paso obligatorio en Supabase (una sola vez)
La web ya muestra los datos nuevos con lo que lleva escrito, pero para que el panel los guarde hay que ejecutar la migración:
1. En Supabase, abre el proyecto `aleve`, entra a **SQL Editor** y crea una consulta nueva.
2. Pega todo el contenido de `supabase/migracion_v2.sql` y pulsa **Run**.

Esto agrega: el plan de FB Boxing (S/ 120, 12 clases), la disciplina en los planes, los horarios reales de ALÉVÉ (reemplazan los de ejemplo), la tabla de **noticias** y la carpeta pública `news` para subir imágenes y videos.

Si el proyecto de Supabase está **pausado** (los gratuitos se pausan tras una semana sin uso), entra a supabase.com, abre el proyecto y pulsa **Restore project**. Para operar de verdad, pasa a plan Pro.

## Qué se edita desde el panel (dueño y recepción)
- **Horarios:** agregar, mover, desactivar o quitar clases de ALÉVÉ.
- **Planes:** precios y activo. Las descripciones se editan en Supabase, tabla `plans`.
- **Noticias:** publicar un aviso con título, texto y una **imagen**, y un **video** (enlace de YouTube, TikTok o Instagram, o un archivo de hasta 50 MB). Se pueden ocultar o quitar. La web las muestra en la sección Noticias.
- **Caja, socios, cobros e ingreso por DNI**, como antes.

El horario de **FB Boxing** (lunes a sábado, 6:00 a. m. a 10:00 p. m.) y su dirección de contacto están escritos en `index.html`: busca `FB=` y `CFG`.

## Roles
- **Dueño:** todo. Es el único que borra socios y quita movimientos de caja.
- **Recepción:** casi lo mismo: ingreso, socios, cobros, asistencia, caja, planes, horarios y noticias.
- **Coach:** solo ve la asistencia del día, sin DNI, teléfono ni dinero.

Para dar un rol: crea el usuario en Supabase (Authentication, Users) y ejecuta en SQL Editor (cambia correo y rol `owner`, `reception` o `coach`):
```sql
insert into staff(user_id, role, name) select id, 'reception', 'Nombre' from auth.users where email = 'correo@ejemplo.com';
```

## Subirlo a internet
Cloudflare Pages (Workers & Pages, subida directa) o Netlify Drop: arrastra la carpeta extraída. La web queda en la dirección principal y el panel en `/admin/`.

## Fotos
Van dentro de `index.html`, así que siempre se ven. Para cambiar una, reemplaza el archivo de `fotos/` con el mismo nombre (mira `fotos/LEEME.txt`).

## Datos que hay que confirmar con el cliente
- WhatsApp de FB Boxing: hoy usa el mismo número de ALÉVÉ (+51 953 460 634). Búscalo como `waFB` en `index.html`.
- Los horarios `6:30` y `8:30` de ALÉVÉ se interpretaron como p. m.
- Precios de ALÉVÉ y nombre de la instructora: son de ejemplo hasta que el gimnasio confirme.

## Datos personales
El sistema guarda DNI y teléfono de los socios. El gimnasio es el responsable de esos datos (Ley 29733). Una cuenta por persona y contraseñas fuertes.
