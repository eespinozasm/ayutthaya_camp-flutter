#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
Diagnóstico complementario (SOLO LECTURA): actividad reciente de bookings,
usuarios nuevos y recordatorios, para saber si los flujos que notifican corren.

Uso: python scripts/check_recent_activity.py [ruta_service_account.json]
"""
import sys
import io
import os
from datetime import datetime, timedelta, timezone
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

    cutoff = datetime.now(timezone.utc) - timedelta(days=14)

    print('=== RESERVAS ÚLTIMOS 14 DÍAS ===')
    bookings = (
        db.collection('bookings')
        .where('createdAt', '>=', cutoff)
        .order_by('createdAt', direction=firestore.Query.DESCENDING)
        .limit(10)
        .get()
    )
    print(f'  (mostrando hasta 10)')
    for doc in bookings:
        d = doc.to_dict()
        print(f"  [{d.get('createdAt')}] {d.get('userName')} -> {d.get('scheduleType')} {d.get('scheduleTime')}")
    if not bookings:
        print('  NINGUNA reserva reciente')

    print('\n=== USUARIOS CREADOS ÚLTIMOS 14 DÍAS ===')
    users = (
        db.collection('users')
        .where('createdAt', '>=', cutoff)
        .limit(10)
        .get()
    )
    for doc in users:
        d = doc.to_dict()
        print(f"  [{d.get('createdAt')}] {d.get('email')} role={d.get('role')}")
    if not users:
        print('  NINGUNO')

    print('\n=== SCHEDULED_NOTIFICATIONS (recordatorios pendientes/recientes) ===')
    reminders = (
        db.collection('scheduled_notifications')
        .order_by('scheduledFor', direction=firestore.Query.DESCENDING)
        .limit(10)
        .get()
    )
    for doc in reminders:
        d = doc.to_dict()
        print(f"  [{d.get('scheduledFor')}] sent={d.get('sent')} {d.get('title')} (user {d.get('userId')})")
    if not reminders:
        print('  VACÍA')

if __name__ == '__main__':
    main()
