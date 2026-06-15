import 'dart:async';

import 'package:couple_product/features/auth/domain/entities/auth_sign_up_result.dart';
import 'package:couple_product/features/auth/presentation/controllers/auth_state.dart';
import 'package:couple_product/features/auth/presentation/pages/login_page.dart';
import 'package:couple_product/features/auth/presentation/pages/register_page.dart';
import 'package:couple_product/features/auth/presentation/widgets/auth_safe_error_text.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/onboarding_fakes.dart';

void main() {
  group('LoginPage', () {
    testWidgets('renderiza campos y autofill', (tester) async {
      await tester.pumpWidget(
        onboardingPage(auth: FakeAuthRepository(), child: const LoginPage()),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('login_email')), findsOneWidget);
      expect(find.byKey(const Key('login_password')), findsOneWidget);
      final email = tester.widget<TextField>(
        find.descendant(
          of: find.byKey(const Key('login_email')),
          matching: find.byType(TextField),
        ),
      );
      final password = tester.widget<TextField>(
        find.descendant(
          of: find.byKey(const Key('login_password')),
          matching: find.byType(TextField),
        ),
      );
      expect(email.autofillHints, contains(AutofillHints.email));
      expect(password.autofillHints, contains(AutofillHints.password));
      expect(password.obscureText, isTrue);
    });

    testWidgets('email vacio, invalido y password vacia no envian',
        (tester) async {
      final auth = FakeAuthRepository();
      await tester
          .pumpWidget(onboardingPage(auth: auth, child: const LoginPage()));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('login_submit')));
      await tester.pump();
      expect(auth.signInCount, 0);
      expect(find.text('Es obligatorio.'), findsOneWidget);
      expect(find.text('Es obligatoria.'), findsOneWidget);

      await tester.enterText(find.byKey(const Key('login_email')), 'bad');
      await tester.enterText(find.byKey(const Key('login_password')), 'secret');
      await tester.tap(find.byKey(const Key('login_submit')));
      await tester.pump();
      expect(auth.signInCount, 0);
      expect(find.text('Introduce un email valido.'), findsOneWidget);
    });

    testWidgets('submit valido llama una vez y doble tap/enter no duplica',
        (tester) async {
      final auth = FakeAuthRepository()..signInGate = Completer<void>();
      await tester
          .pumpWidget(onboardingPage(auth: auth, child: const LoginPage()));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('login_email')),
        '  user@example.com  ',
      );
      await tester.enterText(
          find.byKey(const Key('login_password')), 'password');

      await tester.tap(find.byKey(const Key('login_submit')));
      await tester.tap(find.byKey(const Key('login_submit')));
      await tester.pump();

      expect(auth.signInCount, 1);
      expect(auth.lastSignInEmail, 'user@example.com');
      expect(
        tester
            .widget<FilledButton>(find.byKey(const Key('login_submit')))
            .onPressed,
        isNull,
      );

      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();
      expect(auth.signInCount, 1);

      auth.signInGate!.complete();
      await tester.pumpAndSettle();
    });

    testWidgets('error seguro y password marcador no aparecen en texto visible',
        (tester) async {
      const marker = 'PASSWORD-MARKER-LOGIN';
      final auth = FakeAuthRepository()..signInError = StateError(marker);
      await tester
          .pumpWidget(onboardingPage(auth: auth, child: const LoginPage()));
      await tester.pumpAndSettle();
      await tester.enterText(
          find.byKey(const Key('login_email')), 'user@example.com');
      await tester.enterText(find.byKey(const Key('login_password')), marker);
      await tester.tap(find.byKey(const Key('login_submit')));
      await tester.pumpAndSettle();

      expect(find.textContaining('No hemos podido iniciar sesion'),
          findsOneWidget);
      expect(_visibleText(tester), isNot(contains(marker)));
    });

    testWidgets('enlace a registro y pantalla pequena no desbordan',
        (tester) async {
      final errors = <FlutterErrorDetails>[];
      final previous = FlutterError.onError;
      FlutterError.onError = errors.add;
      addTearDown(() => FlutterError.onError = previous);
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(onboardingApp(auth: FakeAuthRepository()));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('login_register_link')));
      await tester.pumpAndSettle();

      expect(find.text('Crear cuenta'), findsOneWidget);
      expect(errors.where((e) => e.exceptionAsString().contains('overflowed')),
          isEmpty);
    });
  });

  group('RegisterPage', () {
    testWidgets('validaciones locales bloquean submit', (tester) async {
      final auth = FakeAuthRepository();
      await tester.pumpWidget(
        onboardingPage(auth: auth, child: const RegisterPage()),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('register_submit')));
      await tester.pump();
      expect(auth.signUpCount, 0);
      expect(find.text('Es obligatorio.'), findsNWidgets(2));

      await tester.enterText(find.byKey(const Key('register_name')), 'Ada');
      await tester.enterText(find.byKey(const Key('register_email')), 'bad');
      await tester.enterText(
          find.byKey(const Key('register_password')), 'short');
      await tester.enterText(
        find.byKey(const Key('register_confirm_password')),
        'different',
      );
      await tester.tap(find.byKey(const Key('register_submit')));
      await tester.pump();

      expect(auth.signUpCount, 0);
      expect(find.text('Introduce un email valido.'), findsOneWidget);
      expect(find.text('Minimo 8 caracteres.'), findsOneWidget);
      expect(find.text('Las contrasenas no coinciden.'), findsOneWidget);
    });

    testWidgets('submit valido una vez, busy bloquea doble envio',
        (tester) async {
      final auth = FakeAuthRepository()..signUpGate = Completer<void>();
      await tester.pumpWidget(
        onboardingPage(auth: auth, child: const RegisterPage()),
      );
      await tester.pumpAndSettle();
      await _fillRegister(tester);

      await tester.tap(find.byKey(const Key('register_submit')));
      await tester.tap(find.byKey(const Key('register_submit')));
      await tester.pump();

      expect(auth.signUpCount, 1);
      expect(auth.lastDisplayName, 'Ada');
      expect(
        tester
            .widget<FilledButton>(find.byKey(const Key('register_submit')))
            .onPressed,
        isNull,
      );

      auth.signUpGate!.complete();
      await tester.pumpAndSettle();
    });

    testWidgets('registro con sesion entra por estado a Pairing',
        (tester) async {
      final auth = FakeAuthRepository();
      await tester.pumpWidget(onboardingApp(auth: auth));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('login_register_link')));
      await tester.pumpAndSettle();
      await _fillRegister(tester);
      await tester.tap(find.byKey(const Key('register_submit')));
      await tester.pumpAndSettle();

      expect(find.text('Crear vuestra pareja'), findsOneWidget);
    });

    testWidgets('registro sin sesion entra en Confirmacion', (tester) async {
      final auth = FakeAuthRepository()
        ..signUpResult = AuthSignUpResult(
          status: AuthSignUpStatus.pendingEmailConfirmation,
          identity: fakeIdentity('pending', isEmailConfirmed: false),
        );
      await tester.pumpWidget(onboardingApp(auth: auth));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('login_register_link')));
      await tester.pumpAndSettle();
      await _fillRegister(tester);
      await tester.tap(find.byKey(const Key('register_submit')));
      await tester.pumpAndSettle();

      expect(find.text('Confirma tu email'), findsOneWidget);
      expect(find.textContaining('pe***@example.com'), findsOneWidget);
    });

    testWidgets('password no aparece en errores visibles y enlace vuelve',
        (tester) async {
      const marker = 'PASSWORD-MARKER-REGISTER';
      final auth = FakeAuthRepository()..signUpError = StateError(marker);
      await tester.pumpWidget(
        onboardingPage(auth: auth, child: const RegisterPage()),
      );
      await tester.pumpAndSettle();
      await _fillRegister(tester, password: marker);
      await tester.tap(find.byKey(const Key('register_submit')));
      await tester.pumpAndSettle();

      expect(find.textContaining('No hemos podido crear'), findsOneWidget);
      expect(_visibleText(tester), isNot(contains(marker)));
    });
  });

  group('EmailConfirmationPage', () {
    testWidgets('enmascara email y volver a Login limpia estado',
        (tester) async {
      final auth = FakeAuthRepository()
        ..current = fakeIdentity('pending', isEmailConfirmed: false);
      await tester.pumpWidget(onboardingApp(auth: auth));
      await tester.pumpAndSettle();

      expect(find.text('Confirma tu email'), findsOneWidget);
      expect(_visibleText(tester), contains('pe***@example.com'));
      expect(_visibleText(tester), isNot(contains('pending@example.com')));
      expect(find.textContaining('confirmado'), findsNothing);

      await tester.tap(find.byKey(const Key('confirmation_login')));
      await tester.pumpAndSettle();

      expect(auth.signOutCount, 1);
      expect(auth.current, isNull);
      expect(find.text('Entrar'), findsOneWidget);
      expect(find.text('Inicio'), findsNothing);
    });

    testWidgets('no muestra excepciones crudas', (tester) async {
      const marker = 'JWT-SQL-PAYLOAD-MARKER';
      await tester.pumpWidget(
        MaterialApp(
          home: AuthSafeErrorText(
            error: AuthControllerError(AuthErrorKind.sessionLoadFailed),
          ),
        ),
      );

      expect(_visibleText(tester), isNot(contains(marker)));
      expect(_visibleText(tester), isNot(contains('SQL')));
    });
  });
}

Future<void> _fillRegister(
  WidgetTester tester, {
  String password = 'password123',
}) async {
  await tester.enterText(find.byKey(const Key('register_name')), ' Ada ');
  await tester.enterText(
    find.byKey(const Key('register_email')),
    'ada@example.com',
  );
  await tester.enterText(find.byKey(const Key('register_password')), password);
  await tester.enterText(
    find.byKey(const Key('register_confirm_password')),
    password,
  );
}

String _visibleText(WidgetTester tester) {
  return tester
      .widgetList<Text>(find.byType(Text))
      .map((w) => w.data)
      .join('\n');
}
