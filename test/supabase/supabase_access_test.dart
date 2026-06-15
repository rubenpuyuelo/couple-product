import 'package:couple_product/supabase/supabase_access.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  test('usuario autenticado normal aceptado', () async {
    final auth = _MockGoTrueClient();
    final client = _MockSupabaseClient();
    when(() => client.auth).thenReturn(auth);
    when(() => auth.currentUser).thenReturn(_user());

    final user = await SupabaseAccess.requireAuthenticatedUser(client);

    expect(user.id, 'user-1');
    verifyNever(() => auth.signInAnonymously());
  });

  test('sesion ausente rechazada sin crear anonimo', () async {
    final auth = _MockGoTrueClient();
    final client = _MockSupabaseClient();
    when(() => client.auth).thenReturn(auth);
    when(() => auth.currentUser).thenReturn(null);

    await expectLater(
      SupabaseAccess.requireAuthenticatedUser(client),
      throwsA(isA<StateError>()),
    );
    verifyNever(() => auth.signInAnonymously());
  });

  test('usuario anonimo rechazado y cerrado sin crear anonimo nuevo', () async {
    final auth = _MockGoTrueClient();
    final client = _MockSupabaseClient();
    when(() => client.auth).thenReturn(auth);
    when(() => auth.currentUser).thenReturn(_user(isAnonymous: true));
    when(() => auth.signOut()).thenAnswer((_) async {});

    await expectLater(
      SupabaseAccess.requireAuthenticatedUser(client),
      throwsA(isA<StateError>()),
    );

    verify(() => auth.signOut()).called(1);
    verifyNever(() => auth.signInAnonymously());
  });

  test('ensureUser delega en la version autenticada', () async {
    final auth = _MockGoTrueClient();
    final client = _MockSupabaseClient();
    when(() => client.auth).thenReturn(auth);
    when(() => auth.currentUser).thenReturn(_user());

    await SupabaseAccess.ensureUser(client);

    verifyNever(() => auth.signInAnonymously());
  });
}

class _MockSupabaseClient extends Mock implements SupabaseClient {}

class _MockGoTrueClient extends Mock implements GoTrueClient {}

User _user({bool isAnonymous = false}) {
  return User(
    id: 'user-1',
    appMetadata: const <String, dynamic>{},
    userMetadata: const <String, dynamic>{},
    aud: 'authenticated',
    email: isAnonymous ? null : 'user@example.com',
    createdAt: '2026-06-15T09:00:00Z',
    emailConfirmedAt: isAnonymous ? null : '2026-06-15T10:00:00Z',
    isAnonymous: isAnonymous,
  );
}
