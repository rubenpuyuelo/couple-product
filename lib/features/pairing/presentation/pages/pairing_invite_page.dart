import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../auth/presentation/controllers/auth_controller.dart';
import '../../../auth/presentation/widgets/onboarding_shell.dart';
import '../../domain/entities/pairing_entities.dart';
import '../controllers/pairing_controller.dart';
import '../widgets/pairing_safe_error_text.dart';

class PairingInvitePage extends ConsumerWidget {
  const PairingInvitePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final authState = ref.watch(authControllerProvider);
    final pairingState = ref.watch(pairingControllerProvider);
    final snapshot = pairingState.snapshot;
    final isOwner = snapshot?.myMembership?.role == CoupleRole.owner;
    final invite = pairingState.createdInvite;
    final pendingInvite = snapshot?.pendingInvite;

    return OnboardingShell(
      title: 'Esperando a tu pareja',
      subtitle: isOwner
          ? 'Genera un codigo y compartelo por el canal que prefieras.'
          : 'La pareja todavia no esta activa.',
      actions: <Widget>[
        TextButton(
          onPressed: authState.isBusy
              ? null
              : () => ref.read(authControllerProvider.notifier).signOut(),
          child: const Text('Cerrar sesion'),
        ),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          PairingSafeErrorText(error: pairingState.error),
          if (!isOwner) ...<Widget>[
            const Text(
                'Cuando la invitacion se complete, entrareis al producto.'),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: pairingState.isBusy
                  ? null
                  : () =>
                      ref.read(pairingControllerProvider.notifier).refresh(),
              child: const Text('Refrescar'),
            ),
          ] else ...<Widget>[
            if (invite != null) _CreatedInviteCard(invite: invite),
            if (invite == null && pendingInvite != null) ...<Widget>[
              const Text(
                'Hay una invitacion pendiente. El codigo solo se muestra al crearlo; genera uno nuevo si necesitas verlo otra vez.',
              ),
              const SizedBox(height: 12),
            ],
            if (pendingInvite != null) ...<Widget>[
              OutlinedButton(
                key: const Key('revoke_invite'),
                onPressed: pairingState.isBusy
                    ? null
                    : () => ref
                        .read(pairingControllerProvider.notifier)
                        .revokeInvite(inviteId: pendingInvite.id),
                child: const Text('Revocar invitacion pendiente'),
              ),
              const SizedBox(height: 12),
            ],
            FilledButton.icon(
              key: const Key('create_invite'),
              onPressed: pairingState.isBusy
                  ? null
                  : () => ref
                      .read(pairingControllerProvider.notifier)
                      .createInvite(duration: const Duration(days: 7)),
              icon: const Icon(Icons.key_rounded),
              label: Text(invite == null
                  ? 'Crear invitacion'
                  : 'Generar una nueva invitacion'),
            ),
            const SizedBox(height: 12),
            OutlinedButton(
              onPressed: pairingState.isBusy
                  ? null
                  : () =>
                      ref.read(pairingControllerProvider.notifier).refresh(),
              child: const Text('Refrescar'),
            ),
          ],
        ],
      ),
    );
  }
}

class _CreatedInviteCard extends ConsumerWidget {
  const _CreatedInviteCard({required this.invite});

  final CreatedCoupleInvite invite;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final expiration = DateFormat('dd/MM/yyyy HH:mm').format(invite.expiresAt);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text(
              invite.token,
              key: const Key('created_invite_token'),
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
            ),
            const SizedBox(height: 8),
            Text('Caduca el $expiration'),
            const SizedBox(height: 12),
            Row(
              children: <Widget>[
                Expanded(
                  child: FilledButton.icon(
                    key: const Key('copy_invite'),
                    onPressed: () =>
                        Clipboard.setData(ClipboardData(text: invite.token)),
                    icon: const Icon(Icons.copy_rounded),
                    label: const Text('Copiar'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton(
                    key: const Key('discard_invite'),
                    onPressed: () => ref
                        .read(pairingControllerProvider.notifier)
                        .discardCreatedInvite(),
                    child: const Text('Ocultar'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
