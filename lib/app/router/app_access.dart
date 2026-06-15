import '../../core/constants/app_constants.dart';
import '../../features/auth/presentation/controllers/auth_state.dart';
import '../../features/pairing/presentation/controllers/pairing_state.dart';

enum AppAccessDestination {
  configurationRequired,
  bootstrapping,
  signedOut,
  pendingEmailConfirmation,
  pairingRequired,
  pairingForming,
  pairingLoading,
  pairingError,
  product,
}

class AppAccessDecision {
  const AppAccessDecision({
    required this.destination,
    required this.redirectLocation,
  });

  final AppAccessDestination destination;
  final String? redirectLocation;
}

const publicAccessRoutes = <String>{
  AppRoutes.configurationRequired,
  AppRoutes.bootstrapping,
  AppRoutes.login,
  AppRoutes.register,
  AppRoutes.emailConfirmation,
  AppRoutes.pairing,
  AppRoutes.pairingCreate,
  AppRoutes.pairingJoin,
  AppRoutes.pairingInvite,
  AppRoutes.pairingError,
};

const productRoutes = <String>{
  AppRoutes.home,
  AppRoutes.account,
  AppRoutes.countdown,
  AppRoutes.music,
  AppRoutes.calendar,
  AppRoutes.timeline,
  AppRoutes.storyMap,
  AppRoutes.whiteboard,
  AppRoutes.wishlist,
};

AppAccessDecision decideAppAccess({
  required AuthState authState,
  required PairingState pairingState,
  required String location,
}) {
  final path = Uri.tryParse(location)?.path ?? location;
  final destination = _destinationFor(authState, pairingState);
  final target = _targetFor(destination);
  final allowed = _isAllowed(path, destination);

  if (allowed || path == target) {
    return AppAccessDecision(
      destination: destination,
      redirectLocation: null,
    );
  }

  return AppAccessDecision(
    destination: destination,
    redirectLocation: target,
  );
}

AppAccessDestination _destinationFor(
  AuthState authState,
  PairingState pairingState,
) {
  if (authState.phase == AuthPhase.supabaseNotConfigured) {
    return AppAccessDestination.configurationRequired;
  }
  if (authState.phase == AuthPhase.checkingSession || authState.isBusy) {
    return AppAccessDestination.bootstrapping;
  }
  if (authState.identity?.isAnonymous ?? false) {
    return AppAccessDestination.signedOut;
  }
  if (authState.phase == AuthPhase.pendingEmailConfirmation) {
    return AppAccessDestination.pendingEmailConfirmation;
  }
  if (!authState.isAuthenticated) {
    return AppAccessDestination.signedOut;
  }

  if (pairingState.phase == PairingPhase.loading || pairingState.isBusy) {
    return AppAccessDestination.pairingLoading;
  }
  if (pairingState.phase == PairingPhase.error) {
    return AppAccessDestination.pairingError;
  }
  if (pairingState.phase == PairingPhase.forming) {
    return AppAccessDestination.pairingForming;
  }
  if (pairingState.phase == PairingPhase.active) {
    return AppAccessDestination.product;
  }
  return AppAccessDestination.pairingRequired;
}

String _targetFor(AppAccessDestination destination) {
  return switch (destination) {
    AppAccessDestination.configurationRequired =>
      AppRoutes.configurationRequired,
    AppAccessDestination.bootstrapping => AppRoutes.bootstrapping,
    AppAccessDestination.signedOut => AppRoutes.login,
    AppAccessDestination.pendingEmailConfirmation =>
      AppRoutes.emailConfirmation,
    AppAccessDestination.pairingRequired => AppRoutes.pairing,
    AppAccessDestination.pairingForming => AppRoutes.pairingInvite,
    AppAccessDestination.pairingLoading => AppRoutes.bootstrapping,
    AppAccessDestination.pairingError => AppRoutes.pairingError,
    AppAccessDestination.product => AppRoutes.home,
  };
}

bool _isAllowed(String path, AppAccessDestination destination) {
  return switch (destination) {
    AppAccessDestination.configurationRequired =>
      path == AppRoutes.configurationRequired,
    AppAccessDestination.bootstrapping => path == AppRoutes.bootstrapping,
    AppAccessDestination.signedOut =>
      path == AppRoutes.login || path == AppRoutes.register,
    AppAccessDestination.pendingEmailConfirmation =>
      path == AppRoutes.emailConfirmation || path == AppRoutes.login,
    AppAccessDestination.pairingRequired => path == AppRoutes.pairing ||
        path == AppRoutes.pairingCreate ||
        path == AppRoutes.pairingJoin,
    AppAccessDestination.pairingForming => path == AppRoutes.pairingInvite,
    AppAccessDestination.pairingLoading => path == AppRoutes.bootstrapping,
    AppAccessDestination.pairingError => path == AppRoutes.pairingError,
    AppAccessDestination.product => productRoutes.contains(path),
  };
}
