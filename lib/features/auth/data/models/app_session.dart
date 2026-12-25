class AppSession {
  const AppSession({required this.token, required this.user});

  final String token;
  final AuthUser user;

  factory AppSession.fromJson(Map<String, dynamic> json) {
    return AppSession(
      token: json['token'] as String,
      user: AuthUser.fromJson(json['user'] as Map<String, dynamic>),
    );
  }

  Map<String, dynamic> toJson() {
    return {'token': token, 'user': user.toJson()};
  }
}

class AuthUser {
  const AuthUser({
    required this.id,
    required this.name,
    required this.username,
    this.email,
    required this.roles,
    required this.permissions,
    this.branches = const [],
    this.activeBranch,
  });

  final int id;
  final String name;
  final String username;
  final String? email;
  final List<String> roles;
  final List<String> permissions;
  final List<AppBranch> branches;
  final AppBranch? activeBranch;

  factory AuthUser.fromJson(Map<String, dynamic> json) {
    return AuthUser(
      id: json['id'] as int,
      name: json['name'] as String,
      username: json['username'] as String,
      email: json['email'] as String?,
      roles: (json['roles'] as List<dynamic>)
          .map((item) => item.toString())
          .toList(),
      permissions: (json['permissions'] as List<dynamic>)
          .map((item) => item.toString())
          .toList(),
      branches: (json['branches'] as List<dynamic>? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(AppBranch.fromJson)
          .toList(),
      activeBranch: json['active_branch'] is Map<String, dynamic>
          ? AppBranch.fromJson(json['active_branch'] as Map<String, dynamic>)
          : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'username': username,
      'email': email,
      'roles': roles,
      'permissions': permissions,
      'branches': branches.map((branch) => branch.toJson()).toList(),
      'active_branch': activeBranch?.toJson(),
    };
  }
}

class AppBranch {
  const AppBranch({
    required this.id,
    required this.code,
    required this.name,
    this.address,
    this.phone,
    this.timezone = 'Asia/Jakarta',
    this.role,
    this.isDefault = false,
  });

  final int id;
  final String code;
  final String name;
  final String? address;
  final String? phone;
  final String timezone;
  final String? role;
  final bool isDefault;

  factory AppBranch.fromJson(Map<String, dynamic> json) {
    return AppBranch(
      id: (json['id'] as num).toInt(),
      code: json['code']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      address: json['address']?.toString(),
      phone: json['phone']?.toString(),
      timezone: json['timezone']?.toString() ?? 'Asia/Jakarta',
      role: json['role']?.toString(),
      isDefault: json['is_default'] == true,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'code': code,
    'name': name,
    'address': address,
    'phone': phone,
    'timezone': timezone,
    'role': role,
    'is_default': isDefault,
  };
}
