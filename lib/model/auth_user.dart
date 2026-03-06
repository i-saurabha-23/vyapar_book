class AuthUser {
  const AuthUser({
    required this.uid,
    required this.vyaparId,
    required this.organizationName,
    required this.ownerName,
    required this.email,
    required this.phone,
  });

  final String uid;
  final String vyaparId;
  final String organizationName;
  final String ownerName;
  final String email;
  final String phone;

  factory AuthUser.fromMap({
    required String uid,
    required Map<String, dynamic> map,
  }) {
    return AuthUser(
      uid: uid,
      vyaparId: (map['vyaparId'] ?? '') as String,
      organizationName: (map['organizationName'] ?? '') as String,
      ownerName: (map['ownerName'] ?? '') as String,
      email: (map['email'] ?? '') as String,
      phone: (map['phone'] ?? '') as String,
    );
  }
}
