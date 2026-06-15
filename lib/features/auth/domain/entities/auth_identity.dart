class AuthIdentity {
  const AuthIdentity({
    required this.id,
    required this.email,
    required this.isEmailConfirmed,
  });

  final String id;
  final String? email;
  final bool isEmailConfirmed;

  @override
  String toString() {
    return 'AuthIdentity(id: $id, email: $email, isEmailConfirmed: $isEmailConfirmed)';
  }

  @override
  bool operator ==(Object other) {
    return other is AuthIdentity &&
        other.id == id &&
        other.email == email &&
        other.isEmailConfirmed == isEmailConfirmed;
  }

  @override
  int get hashCode => Object.hash(id, email, isEmailConfirmed);
}
