#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
Envía una push de prueba a UN usuario específico (por email), creando un doc
en `notifications` que procesa la Cloud Function sendImmediateNotification.

Uso:
  python scripts/send_test_push.py <email>            # muestra estado, no envía
  python scripts/send_test_push.py <email> --execute  # envía la push
"""
import sys
import io
import os
import firebase_admin
from firebase_admin import credentials, firestore

if sys.platform == 'win32':
    sys.stdout = io.TextIOWrapper(sys.stdout.buffer, encoding='utf-8')

def main():
    args = [a for a in sys.argv[1:] if a != '--execute']
    execute = '--execute' in sys.argv
    if not args:
        print('Uso: python scripts/send_test_push.py <email> [--execute]')
        sys.exit(1)
    email = args[0].strip().lower()

    service_account_path = os.environ.get(
        'FIREBASE_SERVICE_ACCOUNT', 'scripts/firebase-service-account.json')
    cred = credentials.Certificate(service_account_path)
    firebase_admin.initialize_app(cred)
    db = firestore.client()
    print(f'Proyecto: {firebase_admin.get_app().project_id}\n')

    docs = db.collection('users').where('email', '==', email).get()
    if not docs:
        print(f'NO EXISTE usuario con email {email}')
        sys.exit(1)

    for doc in docs:
        d = doc.to_dict()
        token = d.get('fcmToken')
        print(f"Usuario: {d.get('email')} (uid {doc.id})")
        print(f"  role: {d.get('role')}")
        print(f"  fcmToken: {'OK ...' + token[-12:] if token else 'SIN TOKEN'}")

        if not token:
            print('  -> Sin token: no se puede enviar. Reinicia sesión en el teléfono.')
            continue

        if not execute:
            print('  DRY-RUN: ejecuta con --execute para enviar la push de prueba.')
            continue

        ref = db.collection('notifications').add({
            'userId': doc.id,
            'fcmToken': token,
            'title': '🥊 Prueba de notificaciones',
            'body': 'Si ves esto, las push al admin quedaron funcionando. ¡Listo!',
            'data': {'type': 'test'},
            'createdAt': firestore.SERVER_TIMESTAMP,
            'sent': False,
        })
        print(f'  ✅ Push de prueba creada: {ref[1].id} (la envía la Cloud Function)')

if __name__ == '__main__':
    main()
