import 'package:flutter/material.dart';

import '../../../../app/theme/app_colors.dart';
import '../controllers/pairing_state.dart';

String safePairingMessage(Object? error) {
  if (error is PairingControllerError) {
    return switch (error.kind) {
      PairingErrorKind.acceptInviteFailed =>
        'La invitacion no es valida, ha expirado o ya no esta disponible.',
      PairingErrorKind.createCoupleFailed =>
        'No hemos podido crear la pareja. Intentalo de nuevo.',
      PairingErrorKind.createInviteFailed =>
        'No hemos podido crear la invitacion. Intentalo de nuevo.',
      PairingErrorKind.revokeInviteFailed =>
        'No hemos podido revocar la invitacion. Intentalo de nuevo.',
      PairingErrorKind.loadFailed =>
        'No hemos podido cargar el estado de pareja.',
    };
  }
  return 'Algo no ha ido bien. Intentalo de nuevo.';
}

class PairingSafeErrorText extends StatelessWidget {
  const PairingSafeErrorText({required this.error, super.key});

  final Object? error;

  @override
  Widget build(BuildContext context) {
    if (error == null) {
      return const SizedBox.shrink();
    }
    return Text(
      safePairingMessage(error),
      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
            color: AppColors.danger,
            fontWeight: FontWeight.w700,
          ),
    );
  }
}
