import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/constants/app_constants.dart';
import '../controllers/auth_controller.dart';
import '../widgets/auth_safe_error_text.dart';
import '../widgets/onboarding_shell.dart';

const authMinimumPasswordLength = 8;

class RegisterPage extends ConsumerStatefulWidget {
  const RegisterPage({super.key});

  @override
  ConsumerState<RegisterPage> createState() => _RegisterPageState();
}

class _RegisterPageState extends ConsumerState<RegisterPage> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final authState = ref.read(authControllerProvider);
    if (authState.isBusy || !(_formKey.currentState?.validate() ?? false)) {
      return;
    }
    await ref.read(authControllerProvider.notifier).signUp(
          email: _emailController.text.trim(),
          password: _passwordController.text,
          displayName: _nameController.text.trim(),
        );
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authControllerProvider);

    return OnboardingShell(
      title: 'Crear cuenta',
      subtitle: 'Registra tu usuario para empezar el flujo de pareja.',
      child: AutofillGroup(
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              TextFormField(
                key: const Key('register_name'),
                controller: _nameController,
                enabled: !authState.isBusy,
                decoration: const InputDecoration(labelText: 'Nombre visible'),
                textInputAction: TextInputAction.next,
                autofillHints: const <String>[AutofillHints.name],
                validator: (value) =>
                    (value?.trim().isEmpty ?? true) ? 'Es obligatorio.' : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                key: const Key('register_email'),
                controller: _emailController,
                enabled: !authState.isBusy,
                decoration: const InputDecoration(labelText: 'Email'),
                keyboardType: TextInputType.emailAddress,
                textInputAction: TextInputAction.next,
                autofillHints: const <String>[AutofillHints.email],
                validator: _validateEmail,
              ),
              const SizedBox(height: 12),
              TextFormField(
                key: const Key('register_password'),
                controller: _passwordController,
                enabled: !authState.isBusy,
                decoration: const InputDecoration(labelText: 'Contrasena'),
                obscureText: true,
                enableSuggestions: false,
                autocorrect: false,
                textInputAction: TextInputAction.next,
                autofillHints: const <String>[AutofillHints.newPassword],
                validator: (value) {
                  if ((value ?? '').length < authMinimumPasswordLength) {
                    return 'Minimo $authMinimumPasswordLength caracteres.';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                key: const Key('register_confirm_password'),
                controller: _confirmPasswordController,
                enabled: !authState.isBusy,
                decoration:
                    const InputDecoration(labelText: 'Confirmar contrasena'),
                obscureText: true,
                enableSuggestions: false,
                autocorrect: false,
                textInputAction: TextInputAction.done,
                autofillHints: const <String>[AutofillHints.newPassword],
                onFieldSubmitted: (_) => _submit(),
                validator: (value) => value != _passwordController.text
                    ? 'Las contrasenas no coinciden.'
                    : null,
              ),
              const SizedBox(height: 14),
              AuthSafeErrorText(error: authState.error),
              const SizedBox(height: 18),
              FilledButton(
                key: const Key('register_submit'),
                onPressed: authState.isBusy ? null : _submit,
                child: authState.isBusy
                    ? const SizedBox.square(
                        dimension: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('Registrarme'),
              ),
              TextButton(
                onPressed:
                    authState.isBusy ? null : () => context.go(AppRoutes.login),
                child: const Text('Ya tengo cuenta'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

String? _validateEmail(String? value) {
  final trimmed = value?.trim() ?? '';
  if (trimmed.isEmpty) {
    return 'Es obligatorio.';
  }
  if (!trimmed.contains('@') || !trimmed.contains('.')) {
    return 'Introduce un email valido.';
  }
  return null;
}
