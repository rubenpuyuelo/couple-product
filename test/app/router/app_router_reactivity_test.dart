import 'package:couple_product/features/pairing/domain/entities/pairing_entities.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/onboarding_fakes.dart';

void main() {
  testWidgets('sesion anonima legacy cierra una vez y muestra login',
      (tester) async {
    final auth = FakeAuthRepository()
      ..current = fakeIdentity('anonymous', isAnonymous: true);
    await tester.pumpWidget(onboardingApp(auth: auth));
    await tester.pumpAndSettle();

    expect(auth.signOutCount, 1);
    expect(find.text('Entrar'), findsOneWidget);
    expect(find.text('Inicio'), findsNothing);
  });

  testWidgets('cambio de Auth refresca router y carga Pairing', (tester) async {
    final auth = FakeAuthRepository();
    final pairing = FakePairingRepository()..snapshot = fakeSnapshot();
    await tester.pumpWidget(onboardingApp(auth: auth, pairing: pairing));
    await tester.pumpAndSettle();
    expect(find.text('Entrar'), findsOneWidget);

    auth.emit(fakeIdentity('user-1'));
    await tester.pumpAndSettle();

    expect(find.text('Crear vuestra pareja'), findsOneWidget);
    expect(find.text('Inicio'), findsNothing);
  });

  testWidgets('logout desde Cuenta impide Back hacia pantalla protegida',
      (tester) async {
    final auth = FakeAuthRepository()..current = fakeIdentity('user-1');
    final pairing = FakePairingRepository()
      ..snapshot = fakeSnapshot(status: CoupleStatus.active);
    await tester.pumpWidget(onboardingApp(auth: auth, pairing: pairing));
    await tester.pumpAndSettle();
    expect(find.text('Inicio'), findsOneWidget);

    await tester.tap(find.byTooltip('Cuenta'));
    await tester.pumpAndSettle();
    expect(find.text('Cuenta'), findsOneWidget);

    await tester.tap(find.byKey(const Key('account_sign_out')));
    await tester.pumpAndSettle();
    expect(find.text('Entrar'), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    expect(find.text('Entrar'), findsOneWidget);
    expect(find.text('Cuenta'), findsNothing);
    expect(find.text('Inicio'), findsNothing);
  });

  testWidgets('active en Home puede abrir Cuenta y logout limpia pairing',
      (tester) async {
    final auth = FakeAuthRepository()..current = fakeIdentity('user-1');
    final pairing = FakePairingRepository()
      ..snapshot = fakeSnapshot(status: CoupleStatus.active);
    await tester.pumpWidget(onboardingApp(auth: auth, pairing: pairing));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Cuenta'));
    await tester.pumpAndSettle();

    expect(find.text('Ada'), findsOneWidget);
    expect(find.text('active'), findsOneWidget);
    expect(find.text('Owner'), findsOneWidget);

    await tester.tap(find.byKey(const Key('account_sign_out')));
    await tester.pumpAndSettle();

    expect(auth.signOutCount, 1);
    expect(find.text('Entrar'), findsOneWidget);
  });
}
