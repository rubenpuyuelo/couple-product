import 'package:couple_product/app/router/app_access.dart';
import 'package:couple_product/core/constants/app_constants.dart';
import 'package:couple_product/features/auth/domain/entities/auth_identity.dart';
import 'package:couple_product/features/auth/presentation/controllers/auth_state.dart';
import 'package:couple_product/features/pairing/domain/entities/pairing_entities.dart';
import 'package:couple_product/features/pairing/presentation/controllers/pairing_state.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Supabase no configurado va a configuracion requerida', () {
    expectDecision(
      AuthState.supabaseNotConfigured(),
      PairingState.supabaseNotConfigured(),
      AppRoutes.home,
      AppAccessDestination.configurationRequired,
      AppRoutes.configurationRequired,
    );
  });

  test('Auth checking muestra bootstrapping', () {
    expectDecision(
      AuthState.checkingSession(),
      PairingState.loading(),
      AppRoutes.home,
      AppAccessDestination.bootstrapping,
      AppRoutes.bootstrapping,
    );
  });

  test('Signed out va a login', () {
    expectDecision(
      AuthState.signedOut(),
      PairingState.unauthenticated(),
      AppRoutes.home,
      AppAccessDestination.signedOut,
      AppRoutes.login,
    );
  });

  test('Pending email confirmation va a confirmacion', () {
    expectDecision(
      _auth(AuthPhase.pendingEmailConfirmation),
      PairingState.unauthenticated(),
      AppRoutes.home,
      AppAccessDestination.pendingEmailConfirmation,
      AppRoutes.emailConfirmation,
    );
  });

  test('Authenticated con pairing loading espera', () {
    expectDecision(
      _auth(AuthPhase.authenticated),
      PairingState.loading(),
      AppRoutes.home,
      AppAccessDestination.pairingLoading,
      AppRoutes.bootstrapping,
    );
  });

  test('Authenticated con pairing unavailable pide pairing', () {
    expectDecision(
      _auth(AuthPhase.authenticated),
      PairingState.unauthenticated(),
      AppRoutes.home,
      AppAccessDestination.pairingRequired,
      AppRoutes.pairing,
    );
  });

  test('Authenticated sin pareja pide pairing', () {
    expectDecision(
      _auth(AuthPhase.authenticated),
      _pairing(PairingPhase.noCouple),
      AppRoutes.home,
      AppAccessDestination.pairingRequired,
      AppRoutes.pairing,
    );
  });

  test('Forming owner va a invitacion', () {
    expectDecision(
      _auth(AuthPhase.authenticated),
      _pairing(PairingPhase.forming, snapshot: _snapshot(CoupleStatus.forming)),
      AppRoutes.home,
      AppAccessDestination.pairingForming,
      AppRoutes.pairingInvite,
    );
  });

  test('Forming con token temporal permanece en invitacion sin loop', () {
    final decision = decideAppAccess(
      authState: _auth(AuthPhase.authenticated),
      pairingState: _pairing(
        PairingPhase.forming,
        snapshot: _snapshot(CoupleStatus.forming),
        createdInvite: CreatedCoupleInvite(
          inviteId: 'invite-1',
          token: 'plain-token',
          expiresAt: DateTime(2026),
        ),
      ),
      location: AppRoutes.pairingInvite,
    );

    expect(decision.destination, AppAccessDestination.pairingForming);
    expect(decision.redirectLocation, isNull);
  });

  test('Active permite producto', () {
    expectDecision(
      _auth(AuthPhase.authenticated),
      _pairing(PairingPhase.active, snapshot: _snapshot(CoupleStatus.active)),
      AppRoutes.home,
      AppAccessDestination.product,
      null,
    );
  });

  test('Pairing error va a pantalla segura', () {
    expectDecision(
      _auth(AuthPhase.authenticated),
      _pairing(PairingPhase.error),
      AppRoutes.home,
      AppAccessDestination.pairingError,
      AppRoutes.pairingError,
    );
  });

  test('Logout desde ruta protegida vuelve a login', () {
    expectDecision(
      AuthState.signedOut(),
      PairingState.unauthenticated(),
      AppRoutes.wishlist,
      AppAccessDestination.signedOut,
      AppRoutes.login,
    );
  });

  test('Login intentando abrir Home se queda en login', () {
    expectDecision(
      AuthState.signedOut(),
      PairingState.unauthenticated(),
      AppRoutes.login,
      AppAccessDestination.signedOut,
      null,
    );
  });

  test('Active intentando abrir Login entra al producto', () {
    expectDecision(
      _auth(AuthPhase.authenticated),
      _pairing(PairingPhase.active, snapshot: _snapshot(CoupleStatus.active)),
      AppRoutes.login,
      AppAccessDestination.product,
      AppRoutes.home,
    );
  });

  test('Evita redirect loop en destino actual', () {
    expectDecision(
      _auth(AuthPhase.authenticated),
      _pairing(PairingPhase.noCouple),
      AppRoutes.pairing,
      AppAccessDestination.pairingRequired,
      null,
    );
  });

  test('Cambio A a B durante loading no muestra producto', () {
    expectDecision(
      _auth(AuthPhase.authenticated, userId: 'user-b'),
      PairingState.loading(),
      AppRoutes.home,
      AppAccessDestination.pairingLoading,
      AppRoutes.bootstrapping,
    );
  });

  test('Sesion anonima legacy se trata como signed out', () {
    expectDecision(
      _auth(AuthPhase.authenticated, anonymous: true),
      PairingState.loading(),
      AppRoutes.home,
      AppAccessDestination.signedOut,
      AppRoutes.login,
    );
  });

  test('Ruta desconocida protegida no se permite sin sesion', () {
    expectDecision(
      AuthState.signedOut(),
      PairingState.unauthenticated(),
      '/ruta-rara',
      AppAccessDestination.signedOut,
      AppRoutes.login,
    );
  });
}

void expectDecision(
  AuthState authState,
  PairingState pairingState,
  String location,
  AppAccessDestination destination,
  String? redirect,
) {
  final decision = decideAppAccess(
    authState: authState,
    pairingState: pairingState,
    location: location,
  );

  expect(decision.destination, destination);
  expect(decision.redirectLocation, redirect);
}

AuthState _auth(
  AuthPhase phase, {
  String userId = 'user-1',
  bool anonymous = false,
}) {
  return AuthState(
    phase: phase,
    identity: AuthIdentity(
      id: userId,
      email: '$userId@example.com',
      isEmailConfirmed: phase != AuthPhase.pendingEmailConfirmation,
      isAnonymous: anonymous,
    ),
    isBusy: false,
    error: null,
  );
}

PairingState _pairing(
  PairingPhase phase, {
  PairingSnapshot? snapshot,
  CreatedCoupleInvite? createdInvite,
}) {
  return PairingState(
    phase: phase,
    snapshot: snapshot,
    createdInvite: createdInvite,
    isBusy: false,
    error: null,
  );
}

PairingSnapshot _snapshot(CoupleStatus status) {
  return PairingSnapshot(
    profile: UserProfile(
      id: 'user-1',
      displayName: 'Ada',
      avatarPath: null,
      createdAt: DateTime(2026),
      updatedAt: DateTime(2026),
    ),
    couple: Couple(
      id: 'couple-1',
      createdBy: 'user-1',
      status: status,
      createdAt: DateTime(2026),
      updatedAt: DateTime(2026),
      activatedAt: status == CoupleStatus.active ? DateTime(2026) : null,
      disconnectedAt: null,
    ),
    myMembership: CoupleMembership(
      id: 'member-1',
      coupleId: 'couple-1',
      userId: 'user-1',
      role: CoupleRole.owner,
      joinedAt: DateTime(2026),
      leftAt: null,
    ),
    members: const <CoupleMember>[],
    pendingInvite: null,
  );
}
