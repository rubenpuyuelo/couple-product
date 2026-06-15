import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/constants/app_constants.dart';
import '../controllers/auth_controller.dart';
import '../widgets/onboarding_shell.dart';

class EmailConfirmationPage extends ConsumerWidget {
  const EmailConfirmationPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final authState = ref.watch(authControllerProvider);
    final email = authState.identity?.email;

    return OnboardingShell(
      title: 'Confirma tu email',
      subtitle: 'Revisa tu bandeja de entrada antes de continuar.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(
            email == null
                ? 'Te hemos enviado instrucciones de confirmacion.'
                : 'Te hemos enviado instrucciones a ${_maskEmail(email)}.',
            style: Theme.of(context).textTheme.bodyLarge,
          ),
          const SizedBox(height: 20),
          FilledButton(
            key: const Key('confirmation_login'),
            onPressed: authState.isBusy
                ? null
                : () async {
                    await ref.read(authControllerProvider.notifier).signOut();
                    if (context.mounted) {
                      context.go(AppRoutes.login);
                    }
                  },
            child: const Text('Volver a Login'),
          ),
        ],
      ),
    );
  }
}

String _maskEmail(String email) {
  final parts = email.split('@');
  if (parts.length != 2 || parts.first.isEmpty) {
    return 'tu email';
  }
  final name = parts.first;
  final visible = name.length <= 2 ? name[0] : name.substring(0, 2);
  return '$visible***@${parts.last}';
}
