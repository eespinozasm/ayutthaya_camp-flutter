#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
Valida el pipeline de entrega FCM→APNs SIN enviar nada al usuario
(usa dry_run=True: FCM valida token y credenciales APNs, no entrega).

Uso: python scripts/check_apns_dryrun.py <email> [<email2> ...]
"""
import sys
import io
import os
import firebase_admin
from firebase_admin import credentials, firestore, messaging

if sys.platform == 'win32':
    sys.stdout = io.TextIOWrapper(sys.stdout.buffer, encoding='utf-8')


def main():
    emails = [e.strip().lower() for e in sys.argv[1:]]
    if not emails:
        print('Uso: python scripts/check_apns_dryrun.py <email> [...]')
        sys.exit(1)

    sa_path = os.environ.get(
        'FIREBASE_SERVICE_ACCOUNT', 'scripts/firebase-service-account.json')
    cred = credentials.Certificate(sa_path)
    firebase_admin.initialize_app(cred)
    db = firestore.client()
    print(f'Proyecto: {firebase_admin.get_app().project_id}\n')

    for email in emails:
        docs = db.collection('users').where('email', '==', email).get()
        if not docs:
            print(f'{email}: NO EXISTE')
            continue
        for doc in docs:
            token = doc.to_dict().get('fcmToken')
            if not token:
                print(f'{email}: SIN TOKEN')
                continue
            msg = messaging.Message(
                token=token,
                notification=messaging.Notification(
                    title='Prueba', body='dry-run'),
                apns=messaging.APNSConfig(
                    payload=messaging.APNSPayload(
                        aps=messaging.Aps(sound='default'))),
            )
            try:
                mid = messaging.send(msg, dry_run=True)
                print(f'{email}: ✅ DRY-RUN OK ({mid})')
            except Exception as e:
                print(f'{email}: ❌ DRY-RUN FALLÓ -> {type(e).__name__}: {e}')


if __name__ == '__main__':
    main()
