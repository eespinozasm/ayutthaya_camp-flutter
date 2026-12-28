#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
Carga el público (audience) de cada horario en class_schedules:
  - 'kids'  si el nombre empieza con "Muay Thai Kids"
  - 'women' si el nombre es "Muay Ying"
  - 'all'   para el resto (solo si aún no tiene audience)

Uso:
  python scripts/set_schedule_audience.py [ruta_service_account.json]            # dry-run
  python scripts/set_schedule_audience.py [ruta_service_account.json] --execute  # aplica
"""
import io
import os
import sys

import firebase_admin
from firebase_admin import credentials, firestore

if sys.platform == 'win32':
    sys.stdout = io.TextIOWrapper(sys.stdout.buffer, encoding='utf-8')


def audience_para(tipo: str) -> str:
    t = (tipo or '').strip().lower()
    if t.startswith('muay thai kids'):
        return 'kids'
    if t == 'muay ying':
        return 'women'
    return 'all'


def main():
    args = [a for a in sys.argv[1:] if a != '--execute']
    execute = '--execute' in sys.argv
    service_account_path = (
        args[0] if args
        else os.environ.get('FIREBASE_SERVICE_ACCOUNT', 'scripts/firebase-service-account.json')
    )
    if not os.path.exists(service_account_path):
        print(f'ERROR: no existe {service_account_path}')
        sys.exit(1)

    firebase_admin.initialize_app(credentials.Certificate(service_account_path))
    print(f'Proyecto: {firebase_admin.get_app().project_id}\n')
    db = firestore.client()

    cambios = []  # (ref, hora, tipo, actual, nuevo)
    for doc in db.collection('class_schedules').stream():
        data = doc.to_dict()
        actual = data.get('audience')
        nuevo = audience_para(data.get('type', ''))
        if actual == nuevo:
            continue
        # No pisar un valor ya cargado a mano con 'all'.
        if actual is not None and nuevo == 'all':
            continue
        cambios.append((doc.reference, data.get('time'), data.get('type'), actual, nuevo))

    if not cambios:
        print('Nada que cambiar.')
        return
    for _, hora, tipo, actual, nuevo in cambios:
        print(f'  {hora} {tipo}: {actual} -> {nuevo}')
    if not execute:
        print('\nDRY-RUN: no se escribió nada. Ejecuta con --execute para aplicar.')
        return
    for ref, _, _, _, nuevo in cambios:
        ref.update({'audience': nuevo, 'updatedAt': firestore.SERVER_TIMESTAMP})
    print(f'\nOK {len(cambios)} horarios actualizados.')


if __name__ == '__main__':
    main()
