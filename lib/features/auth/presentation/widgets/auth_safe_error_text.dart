import 'package:flutter/material.dart';

import '../../../../app/theme/app_colors.dart';
import '../controllers/auth_state.dart';

String safeAuthMessage(Object? error) {
  if (error is AuthControllerError) {
    return switch (error.kind) {
      AuthErrorKind.signInFailed =>
        'No hemos podido iniciar sesion. Revisa el email y la contrasena.',
      AuthErrorKind.signUpFailed =>
        'No hemos podido crear la cuenta. Puede que el email ya este registrado.',
      AuthErrorKind.signOutFailed =>
        'No hemos podido cerrar la sesion. Intentalo de nuevo.',
      AuthErrorKind.sessionLoadFailed ||
      AuthErrorKind.sessionStreamFailed =>
        'No hemos podido comprobar la sesion. Revisa la conexion.',
    };
  }
  return 'Algo no ha ido bien. Intentalo de nuevo.';
}

class AuthSafeErrorText extends StatelessWidget {
  const AuthSafeErrorText({required this.error, super.key});

  final Object? error;

  @override
  Widget build(BuildContext context) {
    if (error == null) {
      return const SizedBox.shrink();
    }
    return Semantics(
      liveRegion: true,
      child: Text(
        safeAuthMessage(error),
        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: AppColors.danger,
              fontWeight: FontWeight.w700,
            ),
      ),
    );
  }
}
