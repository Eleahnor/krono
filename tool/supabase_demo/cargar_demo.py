#!/usr/bin/env python3
"""Carga (o recarga) las cuentas y datos de demostración en Supabase.

Uso, desde la raíz del proyecto con la CLI de Supabase vinculada:

    SUPABASE_SERVICE_ROLE_KEY=... python3 tool/supabase_demo/cargar_demo.py [--reiniciar-citas]

* La llave service_role se lee de la variable de entorno; nunca se guarda.
  Se obtiene con: supabase projects api-keys --reveal
* Las cuentas usan correos @example.com (dominio reservado) y la contraseña
  escomeet123. Los IDs son UUID fijos, así que volver a ejecutarlo no duplica.
* --reiniciar-citas borra citas y notificaciones y vuelve a crear las citas
  demo con fechas relativas a hoy (útil antes de una presentación).
"""
import json, os, subprocess, sys, tempfile, urllib.error, urllib.request, uuid

RAIZ = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
CORREOS = {'A1': 'ana.garcia', 'A2': 'luis.perez', 'A3': 'sofia.ruiz', 'A4': 'valeria.mendoza',
           'A5': 'diego.hernandez', 'A6': 'camila.flores', 'P1': 'ramirez', 'P2': 'torres',
           'P3': 'sanchez', 'P4': 'ortega', 'P5': 'vega', 'X1': 'laura.campos', 'C1': 'catt',
           'M1': 'espacios'}
REF_UNO = {'profesor_id', 'creado_por', 'alumno_id', 'de_id', 'para_id', 'lider_id', 'seguimiento_id',
           'responsable_id', 'solicitante_id', 'propuesta_de_id', 'tutor_id', 'usuario_id'}
REF_LISTA = {'integrante_ids', 'alumno_ids', 'director_ids', 'sinodal_ids', 'asistentes'}
ORDEN = ['materias', 'edificios', 'grupos', 'clases', 'inscripciones', 'listas_grupo', 'franjas',
         'trabajos_terminales', 'amistades', 'equipos', 'citas']


def exportar(tmp):
    salida = os.path.join(tmp, 'seed.json')
    subprocess.run(['flutter', 'test', 'tool/supabase_demo/exportar_seed_test.dart'], cwd=RAIZ,
                   env={**os.environ, 'SALIDA': salida}, check=True, stdout=subprocess.DEVNULL)
    return json.load(open(salida))


def main():
    clave = os.environ.get('SUPABASE_SERVICE_ROLE_KEY')
    if not clave:
        sys.exit('Define SUPABASE_SERVICE_ROLE_KEY (supabase projects api-keys --reveal).')
    url = json.load(open(os.path.join(RAIZ, 'env.json')))['SUPABASE_URL']
    with tempfile.TemporaryDirectory() as tmp:
        d = exportar(tmp)
        uids = {u['id']: str(uuid.uuid5(uuid.NAMESPACE_URL, 'escomeet-demo/' + u['id'])) for u in d['perfiles']}

        def mapear(o, tabla):
            r = dict(o)
            for k, v in o.items():
                if k in REF_UNO and isinstance(v, str) and v in uids:
                    r[k] = uids[v]
                elif k in REF_LISTA and isinstance(v, list):
                    r[k] = [uids.get(x, x) for x in v]
                elif k == 'cierres':
                    r[k] = [mapear(c, '') for c in v]
            if tabla == 'perfiles':
                r['id'] = uids[o['id']]
                r['correo'] = CORREOS[o['id']] + '@example.com'
                r['correo_institucional'] = None
            if tabla == 'inscripciones':
                r['id'] = f"{r['alumno_id']}_{r['grupo_id']}"
            return r

        datos = {t: [mapear(x, t) for x in filas] for t, filas in d.items()}

        # 1. Cuentas en Supabase Auth (el trigger crea el perfil básico).
        for p in datos['perfiles']:
            rol_alta = p['rol'] if p['rol'] in ('alumno', 'profesor') else ('profesor' if p['identificador'] else 'alumno')
            meta = {k: v for k, v in {'nombre': p['nombre'], 'identificador': p['identificador'], 'rol': rol_alta,
                                      'turno': p['turno'], 'genero': p['genero'], 'carrera': p['carrera'],
                                      'semestre': p['semestre']}.items() if v is not None}
            cuerpo = {'id': p['id'], 'email': p['correo'], 'password': 'escomeet123', 'email_confirm': True,
                      'user_metadata': meta}
            # Los correos demo no son @ipn.mx: el rol de profesor lo autoriza el
            # administrador en app_metadata, que el usuario no puede modificar.
            if rol_alta == 'profesor':
                cuerpo['app_metadata'] = {'escomeet_rol': 'profesor'}
            req = urllib.request.Request(url + '/auth/v1/admin/users', data=json.dumps(cuerpo).encode(),
                                         method='POST', headers={'apikey': clave, 'Authorization': 'Bearer ' + clave,
                                                                 'Content-Type': 'application/json'})
            try:
                urllib.request.urlopen(req, timeout=30)
                print('cuenta creada:', p['correo'])
            except urllib.error.HTTPError as e:
                print('cuenta existente u omitida:', p['correo'], f'(HTTP {e.code})')

        # 2. Datos (como postgres: los triggers de protección no intervienen).
        def lit(v):
            return "'" + json.dumps(v, ensure_ascii=False).replace("'", "''") + "'::jsonb"
        sql = ['begin;']
        if '--reiniciar-citas' in sys.argv:
            sql += ['delete from public.notificaciones;', 'delete from public.citas;']
        cols = [k for k in datos['perfiles'][0] if k != 'id']
        for p in datos['perfiles']:
            sets = ', '.join(f'{c} = r.{c}' for c in cols)
            sql.append(f'update public.perfiles p set {sets} from jsonb_populate_record(null::public.perfiles, {lit(p)}) r where p.id = r.id;')
        for t in ORDEN:
            c = ', '.join(datos[t][0].keys())
            sql.append(f'insert into public.{t} ({c}) select {c} from jsonb_populate_recordset(null::public.{t}, {lit(datos[t])}) on conflict (id) do nothing;')
        sql.append('commit;')
        archivo = os.path.join(tmp, 'demo.sql')
        open(archivo, 'w').write('\n'.join(sql))
        subprocess.run(['supabase', 'db', 'query', '--remote', '--yes', '-f', archivo], cwd=RAIZ, check=True,
                       stdout=subprocess.DEVNULL)
        print('Datos demo cargados.')


if __name__ == '__main__':
    main()
