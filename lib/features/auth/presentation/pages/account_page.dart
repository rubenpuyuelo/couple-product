import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../pairing/domain/entities/pairing_entities.dart';
import '../../../pairing/presentation/controllers/pairing_controller.dart';
import '../controllers/auth_controller.dart';

class AccountPage extends ConsumerWidget {
  const AccountPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final authState = ref.watch(authControllerProvider);
    final pairingState = ref.watch(pairingControllerProvider);
    final profile = pairingState.snapshot?.profile;
    final membership = pairingState.snapshot?.myMembership;
    final busy = authState.isBusy || pairingState.isBusy;

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(title: const Text('Cuenta')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: <Widget>[
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    _AccountRow(
                      label: 'Nombre',
                      value: profile?.displayName ?? 'Sin nombre visible',
                    ),
                    _AccountRow(
                      label: 'Email',
                      value: authState.identity?.email ?? 'No disponible',
                    ),
                    _AccountRow(
                      label: 'Pareja',
                      value: pairingState.phase.name,
                    ),
                    _AccountRow(
                      label: 'Rol',
                      value: _roleLabel(membership?.role),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              key: const Key('account_sign_out'),
              onPressed: busy
                  ? null
                  : () => ref.read(authControllerProvider.notifier).signOut(),
              icon: const Icon(Icons.logout_rounded),
              label: const Text('Cerrar sesion'),
            ),
          ],
        ),
      ),
    );
  }
}

class _AccountRow extends StatelessWidget {
  const _AccountRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            label,
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  color: AppColors.textSecondary,
                  fontWeight: FontWeight.w800,
                ),
          ),
          Text(value, style: Theme.of(context).textTheme.bodyLarge),
        ],
      ),
    );
  }
}

String _roleLabel(CoupleRole? role) {
  return switch (role) {
    CoupleRole.owner => 'Owner',
    CoupleRole.partner => 'Partner',
    null => 'No disponible',
  };
}
