import 'dart:async';

import 'package:couple_product/features/pairing/domain/entities/pairing_entities.dart';
import 'package:couple_product/features/pairing/presentation/pages/join_pairing_page.dart';
import 'package:couple_product/features/pairing/presentation/controllers/pairing_state.dart';
import 'package:couple_product/features/pairing/presentation/widgets/pairing_safe_error_text.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/onboarding_fakes.dart';

void main() {
  testWidgets('sin pareja muestra Crear y Unirme; crear delega una vez',
      (tester) async {
    final auth = FakeAuthRepository()..current = fakeIdentity('user-1');
    final pairing = FakePairingRepository()..snapshot = fakeSnapshot();
    await tester.pumpWidget(onboardingApp(auth: auth, pairing: pairing));
    await tester.pumpAndSettle();

    expect(find.text('Crear vuestra pareja'), findsOneWidget);
    expect(find.byKey(const Key('pairing_create_link')), findsOneWidget);
    expect(find.byKey(const Key('pairing_join_link')), findsOneWidget);

    await tester.tap(find.byKey(const Key('pairing_create_link')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('create_pairing_submit')));
    await tester.pumpAndSettle();

    expect(pairing.createCoupleCount, 1);
    expect(find.text('Esperando a tu pareja'), findsOneWidget);
  });

  testWidgets('crear pareja busy deshabilita acciones', (tester) async {
    final auth = FakeAuthRepository()..current = fakeIdentity('user-1');
    final pairing = FakePairingRepository()
      ..snapshot = fakeSnapshot()
      ..createCoupleGate = Completer<void>();
    await tester.pumpWidget(onboardingApp(auth: auth, pairing: pairing));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('pairing_create_link')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('create_pairing_submit')));
    await tester.pump();

    expect(
      tester
          .widget<FilledButton>(find.byKey(const Key('create_pairing_submit')))
          .onPressed,
      isNull,
    );

    pairing.createCoupleGate!.complete();
    await tester.pumpAndSettle();
  });

  testWidgets('join valida token, trim conservando mayusculas y limpia campo',
      (tester) async {
    final auth = FakeAuthRepository()..current = fakeIdentity('user-1');
    final pairing = FakePairingRepository()
      ..snapshot = fakeSnapshot()
      ..operationSnapshot = fakeSnapshot(status: CoupleStatus.active);
    await tester.pumpWidget(onboardingApp(auth: auth, pairing: pairing));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('pairing_join_link')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('join_submit')));
    await tester.pump();
    expect(pairing.acceptInviteCount, 0);
    expect(find.text('Es obligatorio.'), findsOneWidget);

    await tester.enterText(find.byKey(const Key('join_token')), '  AbC-123  ');
    await tester.tap(find.byKey(const Key('join_submit')));
    await tester.pumpAndSettle();

    expect(pairing.acceptInviteCount, 1);
    expect(pairing.lastAcceptedToken, 'AbC-123');
    expect(find.text('Inicio'), findsOneWidget);
    expect(find.textContaining('AbC-123'), findsNothing);
  });

  testWidgets('join error seguro no muestra token ni SQL/payload',
      (tester) async {
    const token = 'SECRET-TOKEN-123';
    final auth = FakeAuthRepository()..current = fakeIdentity('user-1');
    final pairing = FakePairingRepository()
      ..snapshot = fakeSnapshot()
      ..acceptInviteError = StateError('SQL payload $token');
    await tester.pumpWidget(onboardingApp(auth: auth, pairing: pairing));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('pairing_join_link')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('join_token')), ' $token ');
    await tester.tap(find.byKey(const Key('join_submit')));
    await tester.pumpAndSettle();

    expect(find.textContaining('La invitacion no es valida'), findsOneWidget);
    expect(_visibleText(tester), isNot(contains(token)));
    expect(_visibleText(tester), isNot(contains('SQL payload')));
  });

  testWidgets('join no toca controller tras dispose antes de terminar',
      (tester) async {
    final auth = FakeAuthRepository()..current = fakeIdentity('user-1');
    final pairing = FakePairingRepository()
      ..acceptInviteGate = Completer<void>();
    await tester.pumpWidget(
      onboardingPage(
        auth: auth,
        pairing: pairing,
        child: const JoinPairingPage(),
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('join_token')), 'TOKEN');
    await tester.tap(find.byKey(const Key('join_submit')));
    await tester.pump();
    await tester.pumpWidget(const SizedBox.shrink());
    pairing.acceptInviteGate!.complete();
    await tester.pump();

    expect(tester.takeException(), isNull);
  });

  testWidgets('forming owner muestra aviso de token no recuperable y genera',
      (tester) async {
    final auth = FakeAuthRepository()..current = fakeIdentity('user-1');
    final pairing = FakePairingRepository()
      ..snapshot = fakeSnapshot(
        status: CoupleStatus.forming,
        pendingInvite: fakePendingInvite(),
      );
    await tester.pumpWidget(onboardingApp(auth: auth, pairing: pairing));
    await tester.pumpAndSettle();

    expect(find.textContaining('solo se muestra al crearlo'), findsOneWidget);
    await tester.tap(find.byKey(const Key('create_invite')));
    await tester.pumpAndSettle();

    expect(pairing.createInviteCount, 1);
    expect(find.byKey(const Key('created_invite_token')), findsOneWidget);
    expect(find.text('plain-token'), findsOneWidget);
    expect(find.text('Caduca el 15/06/2026 12:00'), findsOneWidget);
  });

  testWidgets('copiar usa Clipboard y descartar oculta token', (tester) async {
    final copied = <String>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied
              .add((call.arguments as Map<dynamic, dynamic>)['text'] as String);
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, null),
    );
    final auth = FakeAuthRepository()..current = fakeIdentity('user-1');
    final pairing = FakePairingRepository()
      ..snapshot = fakeSnapshot(status: CoupleStatus.forming);
    await tester.pumpWidget(onboardingApp(auth: auth, pairing: pairing));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('create_invite')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('copy_invite')));
    await tester.tap(find.byKey(const Key('discard_invite')));
    await tester.pumpAndSettle();

    expect(copied, <String>['plain-token']);
    expect(find.text('plain-token'), findsNothing);
  });

  testWidgets('generar nueva invitacion elimina token anterior ante error',
      (tester) async {
    const oldToken = 'OLD-TOKEN';
    final auth = FakeAuthRepository()..current = fakeIdentity('user-1');
    final pairing = FakePairingRepository()
      ..snapshot = fakeSnapshot(status: CoupleStatus.forming)
      ..invite = CreatedCoupleInvite(
        inviteId: 'old',
        token: oldToken,
        expiresAt: DateTime(2026),
      );
    await tester.pumpWidget(onboardingApp(auth: auth, pairing: pairing));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('create_invite')));
    await tester.pumpAndSettle();
    expect(find.text(oldToken), findsOneWidget);

    pairing.createInviteError = StateError('failed $oldToken');
    await tester.tap(find.byKey(const Key('create_invite')));
    await tester.pumpAndSettle();

    expect(find.text(oldToken), findsNothing);
    expect(_visibleText(tester), isNot(contains(oldToken)));
    expect(find.text('No hemos podido cargar la pareja'), findsOneWidget);
  });

  testWidgets('revocar elimina token visible durante operacion',
      (tester) async {
    final auth = FakeAuthRepository()..current = fakeIdentity('user-1');
    final pairing = FakePairingRepository()
      ..snapshot = fakeSnapshot(
        status: CoupleStatus.forming,
        pendingInvite: fakePendingInvite(),
      )
      ..revokeInviteGate = Completer<void>();
    await tester.pumpWidget(onboardingApp(auth: auth, pairing: pairing));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('create_invite')));
    await tester.pumpAndSettle();
    expect(find.text('plain-token'), findsOneWidget);

    await tester.tap(find.byKey(const Key('revoke_invite')));
    await tester.pump();

    expect(pairing.revokeInviteCount, 1);
    expect(find.text('plain-token'), findsNothing);

    pairing.revokeInviteGate!.complete();
    await tester.pumpAndSettle();
  });

  testWidgets('partner forming no ve acciones owner y tiene refresh/logout',
      (tester) async {
    final auth = FakeAuthRepository()..current = fakeIdentity('user-1');
    final pairing = FakePairingRepository()
      ..snapshot = fakeSnapshot(
        status: CoupleStatus.forming,
        role: CoupleRole.partner,
      );
    await tester.pumpWidget(onboardingApp(auth: auth, pairing: pairing));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('create_invite')), findsNothing);
    expect(find.text('Refrescar'), findsOneWidget);
    expect(find.text('Cerrar sesion'), findsOneWidget);
  });

  testWidgets('forming pasa a active y router entra en producto sin token',
      (tester) async {
    final auth = FakeAuthRepository()..current = fakeIdentity('user-1');
    final pairing = FakePairingRepository()
      ..snapshot = fakeSnapshot(status: CoupleStatus.forming);
    await tester.pumpWidget(onboardingApp(auth: auth, pairing: pairing));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('create_invite')));
    await tester.pumpAndSettle();
    expect(find.text('plain-token'), findsOneWidget);

    pairing.snapshot = fakeSnapshot(status: CoupleStatus.active);
    await tester.tap(find.text('Refrescar'));
    await tester.pumpAndSettle();

    expect(find.text('Inicio'), findsOneWidget);
    expect(find.text('plain-token'), findsNothing);
  });

  testWidgets('errores seguros no muestran secretos', (tester) async {
    const marker = 'JWT SQL token_hash SECRET';
    await tester.pumpWidget(
      const MaterialApp(
        home: PairingSafeErrorText(
          error: PairingControllerError(PairingErrorKind.acceptInviteFailed),
        ),
      ),
    );

    expect(_visibleText(tester), isNot(contains(marker)));
    expect(_visibleText(tester), isNot(contains('token_hash')));
  });
}

String _visibleText(WidgetTester tester) {
  return tester
      .widgetList<Text>(find.byType(Text))
      .map((w) => w.data)
      .join('\n');
}
