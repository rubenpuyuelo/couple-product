import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../auth/presentation/widgets/onboarding_shell.dart';
import '../controllers/pairing_controller.dart';
import '../widgets/pairing_safe_error_text.dart';

class CreatePairingPage extends ConsumerWidget {
  const CreatePairingPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pairingState = ref.watch(pairingControllerProvider);
    return OnboardingShell(
      title: 'Crear pareja',
      subtitle:
          'Se creara un espacio privado y luego podras generar una invitacion.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          PairingSafeErrorText(error: pairingState.error),
          const SizedBox(height: 16),
          FilledButton(
            key: const Key('create_pairing_submit'),
            onPressed: pairingState.isBusy
                ? null
                : () =>
                    ref.read(pairingControllerProvider.notifier).createCouple(),
            child: pairingState.isBusy
                ? const SizedBox.square(
                    dimension: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Text('Crear pareja'),
          ),
          TextButton(
            onPressed: pairingState.isBusy
                ? null
                : () => context.go(AppRoutes.pairing),
            child: const Text('Volver'),
          ),
        ],
      ),
    );
  }
}
