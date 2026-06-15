import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../auth/presentation/controllers/auth_controller.dart';
import '../../../auth/presentation/widgets/onboarding_shell.dart';
import '../controllers/pairing_controller.dart';

class PairingPage extends ConsumerWidget {
  const PairingPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final authState = ref.watch(authControllerProvider);
    final pairingState = ref.watch(pairingControllerProvider);
    final busy = authState.isBusy || pairingState.isBusy;
    return OnboardingShell(
      title: 'Crear vuestra pareja',
      subtitle:
          'Elige si vas a iniciar el espacio o entrar con una invitacion.',
      actions: <Widget>[
        TextButton(
          onPressed: busy
              ? null
              : () => ref.read(authControllerProvider.notifier).signOut(),
          child: const Text('Cerrar sesion'),
        ),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          FilledButton.icon(
            key: const Key('pairing_create_link'),
            onPressed: busy ? null : () => context.go(AppRoutes.pairingCreate),
            icon: const Icon(Icons.add_rounded),
            label: const Text('Crear pareja'),
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            key: const Key('pairing_join_link'),
            onPressed: busy ? null : () => context.go(AppRoutes.pairingJoin),
            icon: const Icon(Icons.key_rounded),
            label: const Text('Unirme con una invitacion'),
          ),
        ],
      ),
    );
  }
}
