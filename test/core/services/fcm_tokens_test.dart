import 'package:flutter_test/flutter_test.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:ayutthaya_camp/core/services/fcm_tokens.dart';

void main() {
  group('fcmTokensFromUser', () {
    test('sin datos ni tokens devuelve lista vacía', () {
      expect(fcmTokensFromUser(null), isEmpty);
      expect(fcmTokensFromUser({}), isEmpty);
      expect(fcmTokensFromUser({'fcmToken': null}), isEmpty);
    });

    test('solo token legacy', () {
      expect(fcmTokensFromUser({'fcmToken': 'tokA'}), ['tokA']);
    });

    test('une legacy y mapa fcmTokens sin duplicar', () {
      final tokens = fcmTokensFromUser({
        'fcmToken': 'tokWeb',
        'fcmTokens': {
          'tokWeb': {'platform': 'web'},
          'tokIphone': {'platform': 'ios'},
        },
      });
      expect(tokens.toSet(), {'tokWeb', 'tokIphone'});
      expect(tokens.length, 2);
    });

    test('solo mapa fcmTokens', () {
      final tokens = fcmTokensFromUser({
        'fcmTokens': {
          'tokAndroid': {'platform': 'android'},
        },
      });
      expect(tokens, ['tokAndroid']);
    });
  });

  group('saveFcmToken', () {
    late FakeFirebaseFirestore fake;

    setUp(() => fake = FakeFirebaseFirestore());

    test(
      'guarda legacy y entrada del mapa sin pisar otros dispositivos',
      () async {
        await fake.collection('users').doc('u1').set({
          'email': 'u1@t.com',
          'fcmToken': 'tokIphone',
          'fcmTokens': {
            'tokIphone': {'platform': 'ios'},
          },
        });

        // Login web: NO debe perder el token del iPhone en el mapa.
        await saveFcmToken(
          fake,
          userId: 'u1',
          token: 'tokWeb',
          platform: 'web',
        );

        final data = (await fake.collection('users').doc('u1').get()).data()!;
        expect(data['fcmToken'], 'tokWeb');
        final map = data['fcmTokens'] as Map<String, dynamic>;
        expect(map.keys.toSet(), {'tokIphone', 'tokWeb'});
        expect((map['tokWeb'] as Map)['platform'], 'web');
        expect(data['email'], 'u1@t.com'); // merge no borra el resto del doc
      },
    );

    test('funciona aunque el doc aún no tenga campos de token', () async {
      await fake.collection('users').doc('u2').set({'email': 'u2@t.com'});

      await saveFcmToken(fake, userId: 'u2', token: 'tokA', platform: 'ios');

      final data = (await fake.collection('users').doc('u2').get()).data()!;
      expect(data['fcmToken'], 'tokA');
      expect((data['fcmTokens'] as Map).keys, ['tokA']);
    });
  });

  group('savePushDiag', () {
    test('escribe el diagnóstico sin tocar el resto del doc', () async {
      final fake = FakeFirebaseFirestore();
      await fake.collection('users').doc('u1').set({
        'email': 'u1@t.com',
        'fcmTokens': {
          'tokA': {'platform': 'ios'},
        },
      });

      await savePushDiag(
        fake,
        userId: 'u1',
        diag: {'platform': 'ios', 'apns': 'no llegó en 15s'},
      );

      final data = (await fake.collection('users').doc('u1').get()).data()!;
      final diag = data['pushDiag'] as Map<String, dynamic>;
      expect(diag['apns'], 'no llegó en 15s');
      expect(diag['at'], isNotNull);
      expect(data['email'], 'u1@t.com');
      expect((data['fcmTokens'] as Map).keys, ['tokA']);
    });

    test('no crea un doc parcial (sin rol) si el usuario no existe', () async {
      final fake = FakeFirebaseFirestore();

      await savePushDiag(fake, userId: 'u1', diag: {'platform': 'web'});

      expect((await fake.collection('users').doc('u1').get()).exists, false);
    });
  });

  group('createPushForUser', () {
    late FakeFirebaseFirestore fake;

    setUp(() => fake = FakeFirebaseFirestore());

    test('crea un doc con todos los tokens del usuario', () async {
      await fake.collection('users').doc('u1').set({
        'fcmToken': 'tokWeb',
        'fcmTokens': {
          'tokWeb': {'platform': 'web'},
          'tokIphone': {'platform': 'ios'},
        },
      });

      final created = await createPushForUser(
        fake,
        userId: 'u1',
        title: 'Hola',
        body: 'Cuerpo',
        data: {'type': 'test'},
      );

      expect(created, true);
      final notifs = await fake.collection('notifications').get();
      expect(notifs.docs.length, 1);
      final doc = notifs.docs.first.data();
      expect(doc['userId'], 'u1');
      expect((doc['tokens'] as List).toSet(), {'tokWeb', 'tokIphone'});
      expect(doc['fcmToken'], isNotNull); // compat con la función antigua
      expect(doc['sent'], false);
      expect(doc['title'], 'Hola');
    });

    test(
      'a un hijo le llega al apoderado, con su nombre en el título',
      () async {
        await fake.collection('users').doc('ana').set({
          'fcmTokens': {
            'tokAna': {'platform': 'ios'},
          },
        });
        await fake.collection('users').doc('h1').set({
          'nombre': 'Mateo',
          'accountType': 'dependent',
          'guardianUid': 'ana',
        });

        final created = await createPushForUser(
          fake,
          userId: 'h1',
          title: 'Tu clase es a las 17:00',
          body: 'Cuerpo',
        );

        expect(created, true);
        final doc = (await fake.collection('notifications').get()).docs.first
            .data();
        expect(doc['userId'], 'ana');
        expect(doc['forUserId'], 'h1');
        expect(doc['tokens'], ['tokAna']);
        expect(doc['title'], 'Mateo: Tu clase es a las 17:00');
      },
    );

    test(
      'devuelve false y no crea doc si el usuario no tiene tokens',
      () async {
        await fake.collection('users').doc('u2').set({'email': 'u2@t.com'});

        final created = await createPushForUser(
          fake,
          userId: 'u2',
          title: 'T',
          body: 'B',
        );

        expect(created, false);
        expect((await fake.collection('notifications').get()).docs, isEmpty);
      },
    );

    test(
      'usa userData ya leído sin consultar Firestore si se entrega',
      () async {
        final created = await createPushForUser(
          fake,
          userId: 'u3',
          userData: {
            'fcmTokens': {
              'tokX': {'platform': 'android'},
            },
          },
          title: 'T',
          body: 'B',
        );

        expect(created, true);
        final notifs = await fake.collection('notifications').get();
        expect((notifs.docs.first.data()['tokens'] as List), ['tokX']);
      },
    );
  });
}
