# Backend de ESCOMeet en Supabase

La app funciona sin backend (modo demostración, todo en SQLite). Para usar la
nube sigue estos pasos una sola vez.

## Estado actual (configurado el 9 de diciembre de 2026)

| Elemento | Valor |
|---|---|
| Organización / proyecto | `escomios` / `escomeet` (plan gratuito, us-east-2) |
| Esquema | `migrations/20261209000000_esquema_inicial.sql` y `migrations/20261209130000_registro_verificado_y_listas.sql`, aplicadas con `supabase db push --remote` (`schema.sql` es la unión de ambas) |
| Llaves de la app | `env.json` en la raíz (ignorado por Git). Pídelo a quien administra el proyecto o genéralo con `supabase projects api-keys` |
| Contraseña de la BD | `supabase/credenciales.local.txt` (ignorado por Git); guárdenla en el gestor de contraseñas del equipo |
| Auth | Redirect `mx.ipn.escom.escomeet://login-callback`; contraseña mínima 8 con letras y números; **confirmación de correo obligatoria** (el perfil se crea al confirmar); profesor solo con correo `@ipn.mx` |
| Correo (SMTP) | Gmail `escomeet.noreply@gmail.com` (contraseña de aplicación), 30 correos/hora |
| Datos demo | 14 cuentas `@example.com` con contraseña `escomeet123` + grupos, horarios, listas de grupo, franjas, TT y citas |

Configuración de Auth y SMTP: `supabase/config.jsonc`. Antes de aplicar cambios
revisa `supabase config diff`. La contraseña SMTP **no** va en el archivo; se pasa
al aplicar:

```bash
SMTP_PASS='contraseña de aplicación' supabase config push --yes
```

Para **recargar la demo** (por ejemplo, el día de la presentación, ya que las
fechas de las citas son relativas al día de carga):

```bash
SUPABASE_SERVICE_ROLE_KEY="$(supabase projects api-keys --reveal ...)" \
  python3 tool/supabase_demo/cargar_demo.py --reiniciar-citas
```

Cambios de esquema: crea una nueva migración en `supabase/migrations/` y
ejecuta `supabase db push --remote`.

## 1. Crear el proyecto

1. En [supabase.com](https://supabase.com) → **New project**. Guarda la
   contraseña de la base de datos.
2. Espera a que el proyecto termine de aprovisionarse.

## 2. Crear el esquema

1. **SQL Editor → New query**, pega todo `supabase/schema.sql` y presiona **Run**.
   El script se puede volver a ejecutar sin problema.
2. Comprueba en **Table Editor** que hay 14 tablas, todas con RLS activo, y en
   **Database → Publications → supabase_realtime** que estén `citas`,
   `notificaciones`, `franjas` y `perfiles`.
3. (Opcional) Para precargar materias y edificios del croquis, descomenta la
   sección 10 del script y ejecútala.

## 3. Autenticación

**Authentication → URL Configuration**

- *Site URL*: `mx.ipn.escom.escomeet://login-callback`
- *Redirect URLs*: agrega `mx.ipn.escom.escomeet://login-callback`. La usan la
  confirmación de correo, la recuperación de contraseña y Google. El deep link
  ya está declarado en `android/app/src/main/AndroidManifest.xml`.

**Authentication → Sign In / Providers → Email**: déjalo habilitado y con
*Confirm email* **activo**. Es parte de la seguridad del registro:

- El perfil (y con él el rol) se crea hasta que la persona abre el enlace de
  confirmación. Una cuenta sin confirmar no puede entrar, no aparece en el
  buscador y no aparta su boleta o número de empleado.
- Solo un correo `@ipn.mx` puede registrarse como profesor; el servidor lo
  vuelve a validar aunque alguien llame a la API sin pasar por la app.
- Si se desactiva *Confirm email*, Supabase confirma las cuentas al instante y
  esta protección se pierde.

En la app, si alguien intenta entrar sin haber confirmado, ve el aviso con el
botón **Reenviar correo**.

**Google (RF-02)**

1. En Google Cloud Console → *APIs & Services → Credentials → Create
   credentials → OAuth client ID*, de tipo **Web application**.
2. En *Authorized redirect URIs* pon la *Callback URL* que muestra Supabase en
   el proveedor Google, por ejemplo `https://<REF>.supabase.co/auth/v1/callback`.
3. En Supabase → **Authentication → Sign In / Providers → Google**, habilítalo,
   pega el *Client ID* y el *Client Secret* y guarda.

Las cuentas creadas con Google entran como `alumno` y con el identificador
vacío. Pueden capturar su identificador una sola vez.

## 4. Conectar la app

En la raíz del proyecto:

```bash
cp env.example.json env.json
```

Llena `env.json` con los datos del botón **Connect** del proyecto (o de
*Project Settings → Data API / API Keys*):

```json
{
  "SUPABASE_URL": "https://<REF>.supabase.co",
  "SUPABASE_PUBLISHABLE_KEY": "sb_publishable_..."
}
```

En proyectos antiguos la publishable key se llama *anon public key*. **Nunca**
pongas la *secret* ni la *service_role* key en la app.

```bash
flutter run --dart-define-from-file=env.json
```

`env.json` está en `.gitignore`. Si no existe, la app arranca en modo
demostración.

## 5. Asignar roles

El registro solo crea cuentas de `alumno` o `profesor`, y desde la app nadie
puede cambiar su rol. Para dar el rol de CATT, moderador o director externo,
la persona se registra primero y luego un administrador ejecuta en el
**SQL Editor**:

```sql
update public.perfiles set rol = 'catt'
 where lower(correo_institucional) = 'catt.escom@ipn.mx';

update public.perfiles set rol = 'moderador'
 where identificador = '20002';

update public.perfiles set rol = 'directorExterno'
 where lower(correo) = 'laura.campos@empresa.mx';
```

Un profesor que no tenga correo `@ipn.mx` (por ejemplo, las cuentas demo) se
autoriza en `app_metadata`, que solo puede escribir un administrador:

```sql
update auth.users
   set raw_app_meta_data = raw_app_meta_data || '{"escomeet_rol": "profesor"}'
 where email = 'profe.invitado@example.com';
```

Hazlo antes de que confirme su correo; si ya lo confirmó, cambia su rol con el
`update public.perfiles` de arriba.

El identificador tiene que ser compatible con el rol (RN-01/RN-03). CATT,
moderador y profesor llevan número de empleado o lo dejan vacío. Si eliminas
un usuario en **Authentication → Users**, también se borra su perfil. Sus
citas se conservan.

## 6. Limitaciones conocidas

- `perfiles` se puede leer completo por cualquier usuario autenticado, incluida
  la situación laboral. La vista `perfiles_publicos` y la política alternativa
  de la sección 7 del script la ocultan, pero la app tendría que leer de la vista.
- `correo_por_identificador` es pública porque se usa antes de iniciar sesión.
  Eso permite averiguar el correo asociado a una boleta. La alternativa es
  iniciar sesión mediante una Edge Function.
- El `qr_token` de asistencia lo pueden leer los participantes de la cita.
- La boleta no se verifica contra el SAES: quien se registre con la boleta de
  otra persona vería los renglones de las listas de grupo con esa boleta
  (nombre y grupo). El profesor sí ve la lista completa solo de sus grupos.
- Las reglas que dependen de la hora (anticipación, 180 días, vigencia del QR)
  solo se validan en la app. Las transiciones de estado de las citas y los
  choques de horario se validan también en el servidor.
