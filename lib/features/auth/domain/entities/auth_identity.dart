class AuthIdentity {
  const AuthIdentity({
    required this.id,
    required this.email,
    required this.isEmailConfirmed,
    required this.isAnonymous,
  });

  final String id;
  final String? email;
  final bool isEmailConfirmed;
  final bool isAnonymous;

  @override
  String toString() {
    return 'AuthIdentity(id: $id, email: $email, isEmailConfirmed: $isEmailConfirmed, isAnonymous: $isAnonymous)';
  }

  @override
  bool operator ==(Object other) {
    return other is AuthIdentity &&
        other.id == id &&
        other.email == email &&
        other.isEmailConfirmed == isEmailConfirmed &&
        other.isAnonymous == isAnonymous;
  }

  @override
  int get hashCode => Object.hash(id, email, isEmailConfirmed, isAnonymous);
}
