#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
Diagnóstico de tokens FCM por plataforma (SOLO LECTURA).
Recorre users con fcmToken y consulta la API IID de FCM para saber si cada
token es de IOS / ANDROID / BROWSER, y si sigue válido.

Uso: python scripts/check_push_tokens_platform.py [email_filtro]
"""
import sys
import io
import os
import requests
import firebase_admin
from firebase_admin import credentials, firestore
from google.oauth2 import service_account
from google.auth.transport.requests import Request

if sys.platform == 'win32':
    sys.stdout = io.TextIOWrapper(sys.stdout.buffer, encoding='utf-8')


def main():
    email_filter = sys.argv[1].strip().lower() if len(sys.argv) > 1 else None

    sa_path = os.environ.get(
        'FIREBASE_SERVICE_ACCOUNT', 'scripts/firebase-service-account.json')
    cred = credentials.Certificate(sa_path)
    firebase_admin.initialize_app(cred)
    db = firestore.client()
    print(f'Proyecto: {firebase_admin.get_app().project_id}\n')

    gcreds = service_account.Credentials.from_service_account_file(
        sa_path, scopes=['https://www.googleapis.com/auth/cloud-platform'])
    gcreds.refresh(Request())
    headers = {
        'Authorization': f'Bearer {gcreds.token}',
        'access_token_auth': 'true',
    }

    query = db.collection('users')
    if email_filter:
        query = query.where('email', '==', email_filter)
    docs = query.get()

    counts = {}
    for doc in docs:
        d = doc.to_dict()
        token = d.get('fcmToken')
        if not token:
            continue
        updated = d.get('fcmTokenUpdatedAt')
        r = requests.get(
            f'https://iid.googleapis.com/iid/info/{token}',
            headers=headers, timeout=15)
        if r.status_code == 200:
            info = r.json()
            platform = info.get('platform', 'DESCONOCIDA')
            estado = 'válido'
        else:
            platform = '-'
            estado = f'INVÁLIDO ({r.status_code}: {r.text.strip()[:80]})'
        counts[platform] = counts.get(platform, 0) + 1
        print(f"{d.get('email', doc.id)}")
        print(f"  token ...{token[-12:]} | plataforma: {platform} | {estado}")
        print(f"  fcmTokenUpdatedAt: {updated}")

    print('\n=== RESUMEN POR PLATAFORMA ===')
    for p, n in sorted(counts.items()):
        print(f'  {p}: {n}')


if __name__ == '__main__':
    main()
