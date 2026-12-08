class AppUser {
  final String uid;
  final String name;
  final String email;
  final String contactNumber;
  final String address;
  final String role; // 'customer', 'admin' or 'delivery'

  AppUser({
    required this.uid,
    required this.name,
    required this.email,
    this.contactNumber = '',
    this.address = '',
    this.role = 'customer',
  });

  bool get isAdmin => role == 'admin';
  bool get isDelivery => role == 'delivery';

  factory AppUser.fromMap(String uid, Map<String, dynamic> map) {
    return AppUser(
      uid: uid,
      name: map['name'] ?? '',
      email: map['email'] ?? '',
      contactNumber: map['contactNumber'] ?? '',
      address: map['address'] ?? '',
      role: map['role'] ?? 'customer',
    );
  }

  Map<String, dynamic> toMap() => {
        'name': name,
        'email': email,
        'contactNumber': contactNumber,
        'address': address,
        'role': role,
      };
}