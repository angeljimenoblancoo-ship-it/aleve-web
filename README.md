# Alevé Web

Sitio web público y panel de gestión para **Alevé Indoor Cycling** y **FB Boxing**, dos negocios que comparten local en Pueblo Nuevo, Chincha.

Proyecto real desarrollado para un cliente: la web atrae nuevos socios y el panel reemplaza el control manual de membresías, pagos y caja.

## Qué incluye

### Web pública
- Presentación de Alevé y FB Boxing con horarios, planes y ubicación con mapa
- Diseño editorial con la identidad de ambas marcas (rosa y rojo sobre negro)
- Sección de noticias con videos e imágenes
- Pantalla de carga con los logos de las dos marcas

### Panel de gestión
- Inicio de sesión con roles: **dueño**, **recepción** y **coach**
- Registro y consulta de socios
- Membresías y control de vencimientos
- Registro de pagos y control de caja (ingresos y gastos)
- Control de ingreso al local por DNI y asistencia diaria
- Gestión de horarios, planes y noticias
- Exportación a Excel (`.xlsx`) de ingresos, socios, asistencia, caja y horarios
- Modo demostración offline (`demo.html`) con los tres roles y datos de ejemplo

## Tecnologías
- HTML, CSS y JavaScript
- Supabase (base de datos PostgreSQL, autenticación y almacenamiento)

## Seguridad
- Las claves privadas no se guardan en el repositorio.
- El acceso a los datos de los socios se controla por rol desde Supabase mediante Row Level Security (RLS).

## Autor
Angel Marcelo Jimeno Blanco
Estudiante de Ingeniería de Sistemas, UPSJB (Chincha)
