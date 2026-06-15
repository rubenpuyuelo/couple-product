import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../auth/presentation/widgets/onboarding_shell.dart';
import '../controllers/pairing_controller.dart';
import '../widgets/pairing_safe_error_text.dart';

class JoinPairingPage extends ConsumerStatefulWidget {
  const JoinPairingPage({super.key});

  @override
  ConsumerState<JoinPairingPage> createState() => _JoinPairingPageState();
}

class _JoinPairingPageState extends ConsumerState<JoinPairingPage> {
  final _formKey = GlobalKey<FormState>();
  final _tokenController = TextEditingController();

  @override
  void dispose() {
    _tokenController.clear();
    _tokenController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final pairingState = ref.read(pairingControllerProvider);
    if (pairingState.isBusy || !(_formKey.currentState?.validate() ?? false)) {
      return;
    }
    await ref.read(pairingControllerProvider.notifier).acceptInvite(
          token: _tokenController.text.trim(),
        );
    if (mounted) {
      _tokenController.clear();
    }
  }

  @override
  Widget build(BuildContext context) {
    final pairingState = ref.watch(pairingControllerProvider);
    return OnboardingShell(
      title: 'Unirte',
      subtitle: 'Pega el codigo de invitacion tal como te lo han enviado.',
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            TextFormField(
              key: const Key('join_token'),
              controller: _tokenController,
              enabled: !pairingState.isBusy,
              decoration: const InputDecoration(labelText: 'Codigo'),
              textInputAction: TextInputAction.done,
              onFieldSubmitted: (_) => _submit(),
              validator: (value) =>
                  (value?.trim().isEmpty ?? true) ? 'Es obligatorio.' : null,
            ),
            const SizedBox(height: 14),
            PairingSafeErrorText(error: pairingState.error),
            const SizedBox(height: 18),
            FilledButton(
              key: const Key('join_submit'),
              onPressed: pairingState.isBusy ? null : _submit,
              child: pairingState.isBusy
                  ? const SizedBox.square(
                      dimension: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Aceptar invitacion'),
            ),
            TextButton(
              onPressed: pairingState.isBusy
                  ? null
                  : () => context.go(AppRoutes.pairing),
              child: const Text('Volver'),
            ),
          ],
        ),
      ),
    );
  }
}
