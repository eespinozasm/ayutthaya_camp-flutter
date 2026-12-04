#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
Agrega la clase del sábado 15:00 (Muay Thai, Dante, cupo 20) a class_schedules.

Uso:
  python scripts/add_saturday_class_1500.py [ruta_service_account.json]            # dry-run
  python scripts/add_saturday_class_1500.py [ruta_service_account.json] --execute  # aplica
"""
import sys
import io
import os
import firebase_admin
from firebase_admin import credentials, firestore

if sys.platform == 'win32':
    sys.stdout = io.TextIOWrapper(sys.stdout.buffer, encoding='utf-8')

NEW_SCHEDULE = {
    'time': '15:00',
    'instructor': 'Dante',
    'type': 'Muay Thai',
    'capacity': 20,
    'daysOfWeek': [6],
    'active': True,
    'displayOrder': 13,
    'updatedAt': None,
}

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

    cred = credentials.Certificate(service_account_path)
    firebase_admin.initialize_app(cred)
    db = firestore.client()
    project_id = firebase_admin.get_app().project_id
    print(f'Proyecto: {project_id}\n')

    # Evitar duplicados: ¿ya existe una clase sábado 15:00?
    existing = (
        db.collection('class_schedules')
        .where('time', '==', '15:00')
        .where('daysOfWeek', 'array_contains', 6)
        .get()
    )
    if existing:
        print('YA EXISTE una clase el sábado a las 15:00. No se hace nada:')
        for doc in existing:
            print(f'  - {doc.id}: {doc.to_dict()}')
        sys.exit(0)

    print('Se creará este horario en class_schedules:')
    for k, v in NEW_SCHEDULE.items():
        print(f'  {k}: {v}')

    if not execute:
        print('\nDRY-RUN: no se escribió nada. Ejecuta con --execute para aplicar.')
        return

    data = dict(NEW_SCHEDULE)
    data['createdAt'] = firestore.SERVER_TIMESTAMP
    ref = db.collection('class_schedules').add(data)
    print(f'\nOK Horario creado: {ref[1].id}')

if __name__ == '__main__':
    main()
