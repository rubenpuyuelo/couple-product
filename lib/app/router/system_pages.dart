import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/auth/presentation/controllers/auth_controller.dart';
import '../../features/auth/presentation/widgets/onboarding_shell.dart';
import '../../features/pairing/presentation/controllers/pairing_controller.dart';
import '../../features/pairing/presentation/widgets/pairing_safe_error_text.dart';

class ConfigurationRequiredPage extends StatelessWidget {
  const ConfigurationRequiredPage({super.key});

  @override
  Widget build(BuildContext context) {
    return const OnboardingShell(
      title: 'Configuracion requerida',
      subtitle:
          'Falta configurar Supabase para este entorno. La aplicacion no puede abrir datos ni crear sesiones anonimas.',
      child: Text(
        'Arranca la app con las variables SUPABASE_URL y SUPABASE_PUBLISHABLE_KEY del proyecto de Couple Product.',
      ),
    );
  }
}

class BootstrappingPage extends StatelessWidget {
  const BootstrappingPage({super.key});

  @override
  Widget build(BuildContext context) {
    return const OnboardingShell(
      title: 'Couple Product',
      subtitle: 'Preparando tu espacio compartido.',
      child: Center(child: CircularProgressIndicator()),
    );
  }
}

class PairingErrorPage extends ConsumerWidget {
  const PairingErrorPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final authState = ref.watch(authControllerProvider);
    final pairingState = ref.watch(pairingControllerProvider);
    final busy = authState.isBusy || pairingState.isBusy;

    return OnboardingShell(
      title: 'No hemos podido cargar la pareja',
      subtitle: 'La sesion sigue protegida, pero necesitamos reintentar.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          PairingSafeErrorText(error: pairingState.error),
          if (pairingState.error == null)
            const Text('Revisa la conexion y vuelve a intentarlo.'),
          const SizedBox(height: 20),
          FilledButton(
            onPressed: busy
                ? null
                : () => ref.read(pairingControllerProvider.notifier).refresh(),
            child: const Text('Reintentar'),
          ),
          TextButton(
            onPressed: busy
                ? null
                : () => ref.read(authControllerProvider.notifier).signOut(),
            child: const Text('Cerrar sesion'),
          ),
        ],
      ),
    );
  }
}
