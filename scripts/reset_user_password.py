#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
Restablece la contraseña de un usuario de Firebase Auth (por email).
Genera una contraseña temporal que cumple la política de la app
(10+ caracteres, mayúscula, letras y números) y la imprime.

Uso: python scripts/reset_user_password.py <email>
"""
import sys
import io
import os
import secrets
import string
import firebase_admin
from firebase_admin import credentials, auth

if sys.platform == 'win32':
    sys.stdout = io.TextIOWrapper(sys.stdout.buffer, encoding='utf-8')

def generate_password() -> str:
    # Mayúscula + minúsculas + dígitos, 14 caracteres, sin ambiguos
    alphabet = 'abcdefghjkmnpqrstuvwxyz'
    digits = '23456789'
    body = ''.join(secrets.choice(alphabet + digits) for _ in range(11))
    return secrets.choice(string.ascii_uppercase) + body + ''.join(
        secrets.choice(digits) for _ in range(2))

def main():
    if len(sys.argv) < 2:
        print('Uso: python scripts/reset_user_password.py <email>')
        sys.exit(1)
    email = sys.argv[1].strip().lower()

    service_account_path = os.environ.get(
        'FIREBASE_SERVICE_ACCOUNT', 'scripts/firebase-service-account.json')
    cred = credentials.Certificate(service_account_path)
    firebase_admin.initialize_app(cred)
    print(f'Proyecto: {firebase_admin.get_app().project_id}\n')

    user = auth.get_user_by_email(email)
    new_password = generate_password()
    auth.update_user(user.uid, password=new_password)

    print(f'✅ Contraseña restablecida para {email} (uid {user.uid})')
    print(f'   Nueva contraseña temporal: {new_password}')
    print('   Recomendación: cámbiala desde la app después de entrar.')

if __name__ == '__main__':
    main()
