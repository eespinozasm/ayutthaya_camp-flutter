#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
Diagnóstico de push a admins (SOLO LECTURA).
Lista admins con/sin fcmToken y las últimas notificaciones con su estado.

Uso: python scripts/check_admin_push.py [ruta_service_account.json]
"""
import sys
import io
import os
import firebase_admin
from firebase_admin import credentials, firestore

if sys.platform == 'win32':
    sys.stdout = io.TextIOWrapper(sys.stdout.buffer, encoding='utf-8')

def main():
    service_account_path = (
        sys.argv[1] if len(sys.argv) > 1
        else os.environ.get('FIREBASE_SERVICE_ACCOUNT', 'scripts/firebase-service-account.json')
    )
    cred = credentials.Certificate(service_account_path)
    firebase_admin.initialize_app(cred)
    db = firestore.client()
    print(f'Proyecto: {firebase_admin.get_app().project_id}\n')

    print('=== ADMINS Y SUS TOKENS FCM ===')
    admins = db.collection('users').where('role', '==', 'admin').get()
    for doc in admins:
        d = doc.to_dict()
        token = d.get('fcmToken')
        estado = f'OK token ...{token[-12:]}' if token else 'SIN TOKEN  <-- no recibirá push'
        print(f"  {d.get('email', doc.id)}: {estado}")

    print('\n=== ÚLTIMAS 20 NOTIFICACIONES (colección notifications) ===')
    notifs = (
        db.collection('notifications')
        .order_by('createdAt', direction=firestore.Query.DESCENDING)
        .limit(20)
        .get()
    )
    if not notifs:
        print('  (vacía) — la app no está creando docs, o la Function los borra tras enviar')
    for doc in notifs:
        d = doc.to_dict()
        print(f"  [{d.get('createdAt')}] sent={d.get('sent')} -> {d.get('title')} (user {d.get('userId')})")

if __name__ == '__main__':
    main()
