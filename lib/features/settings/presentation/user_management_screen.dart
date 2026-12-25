import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:heroicons_flutter/heroicons_flutter.dart';
import 'package:restopos_mobile/app/widgets/app_back_button.dart';
import 'package:restopos_mobile/app/widgets/app_toast.dart';
import 'package:restopos_mobile/app/widgets/responsive_content.dart';
import 'package:restopos_mobile/app/widgets/swipe_back_wrapper.dart';
import 'package:restopos_mobile/features/settings/data/user_management_repository.dart';
import 'package:restopos_mobile/features/settings/presentation/master_data_shared.dart';

class UserManagementScreen extends ConsumerStatefulWidget {
  const UserManagementScreen({super.key});

  @override
  ConsumerState<UserManagementScreen> createState() =>
      _UserManagementScreenState();
}

class _UserManagementScreenState extends ConsumerState<UserManagementScreen> {
  static const _green = Color(0xFF0D6B3A);
  static const _deepGreen = Color(0xFF004B36);
  static const _cream = Color(0xFFFFF6D8);
  static const _outline = Color(0xFFFFE19A);
  static const _muted = Color(0xFF6E776C);

  final _searchController = TextEditingController();
  Future<List<ManagedUser>>? _usersFuture;
  List<String> _roles = const [];
  String? _selectedRole;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _reload() {
    final repository = ref.read(userManagementRepositoryProvider);
    setState(() {
      _usersFuture = repository.fetchUsers();
    });
    repository.fetchRoles().then((roles) {
      if (mounted) setState(() => _roles = roles);
    });
  }

  @override
  Widget build(BuildContext context) {
    final horizontalPadding = ResponsiveContent.horizontalPagePadding(context);

    return SwipeBackWrapper(
      fallbackRoute: '/settings',
      child: Scaffold(
        appBar: AppBar(
          automaticallyImplyLeading: false,
          leading: const AppTopBackButton(fallbackRoute: '/settings'),
          title: const Text('Manajemen Pengguna'),
        ),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: _roles.isEmpty ? null : () => _openForm(),
          icon: const Icon(HeroiconsOutline.userPlus),
          label: const Text('Tambah Pengguna'),
        ),
        body: RefreshIndicator(
          onRefresh: () async => _reload(),
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.only(bottom: 104),
            children: [
              ResponsiveContent(
                horizontalPadding: horizontalPadding,
                child: Container(
                  padding: EdgeInsets.all(
                    ResponsiveContent.isDesktop(context) ? 24 : 20,
                  ),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [_green, _deepGreen],
                    ),
                    borderRadius: BorderRadius.circular(28),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Akun Operasional',
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Kelola akun dan role petugas yang menggunakan aplikasi.',
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: _cream,
                          height: 1.4,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              ResponsiveContent(
                horizontalPadding: horizontalPadding,
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(color: _outline),
                  ),
                  child: Column(
                    children: [
                      TextField(
                        controller: _searchController,
                        onChanged: (_) => setState(() {}),
                        decoration: const InputDecoration(
                          prefixIcon: Icon(HeroiconsOutline.magnifyingGlass),
                          hintText: 'Cari nama atau username',
                        ),
                      ),
                      const SizedBox(height: 12),
                      SizedBox(
                        width: double.infinity,
                        child: Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            ChoiceChip(
                              label: const Text('Semua'),
                              selected: _selectedRole == null,
                              onSelected: (_) =>
                                  setState(() => _selectedRole = null),
                            ),
                            for (final role in _roles)
                              ChoiceChip(
                                label: Text(role),
                                selected: _selectedRole == role,
                                onSelected: (_) =>
                                    setState(() => _selectedRole = role),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              ResponsiveContent(
                horizontalPadding: horizontalPadding,
                child: FutureBuilder<List<ManagedUser>>(
                  future: _usersFuture,
                  builder: (context, snapshot) {
                    if (snapshot.connectionState == ConnectionState.waiting) {
                      return const Center(
                        child: Padding(
                          padding: EdgeInsets.all(48),
                          child: CircularProgressIndicator(),
                        ),
                      );
                    }
                    if (snapshot.hasError) {
                      return _ErrorState(onRetry: _reload);
                    }

                    final term = _searchController.text.trim().toLowerCase();
                    final users = (snapshot.data ?? const <ManagedUser>[])
                        .where((user) {
                          final matchesRole =
                              _selectedRole == null ||
                              user.role == _selectedRole;
                          final matchesSearch =
                              term.isEmpty ||
                              user.name.toLowerCase().contains(term) ||
                              user.username.toLowerCase().contains(term);
                          return matchesRole && matchesSearch;
                        })
                        .toList();

                    if (users.isEmpty) {
                      return const _EmptyState();
                    }

                    return LayoutBuilder(
                      builder: (context, constraints) {
                        final columns = constraints.maxWidth >= 960
                            ? 3
                            : constraints.maxWidth >= 620
                            ? 2
                            : 1;
                        return GridView.builder(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          itemCount: users.length,
                          gridDelegate:
                              SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: columns,
                                crossAxisSpacing: 14,
                                mainAxisSpacing: 14,
                                mainAxisExtent: 208,
                              ),
                          itemBuilder: (context, index) => _UserCard(
                            user: users[index],
                            onEdit: () => _openForm(users[index]),
                            onResetPassword: () => _resetPassword(users[index]),
                            onRevokeSessions: () =>
                                _revokeSessions(users[index]),
                          ),
                        );
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _openForm([ManagedUser? user]) async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => _UserFormDialog(user: user, roles: _roles),
    );
    if (saved == true && mounted) {
      AppToast.success(
        context,
        user == null
            ? 'Pengguna berhasil ditambahkan.'
            : 'Pengguna berhasil diperbarui.',
      );
      _reload();
    }
  }

  Future<void> _resetPassword(ManagedUser user) async {
    final password = await showDialog<String>(
      context: context,
      builder: (_) => _PasswordDialog(userName: user.name),
    );
    if (password == null || !mounted) return;
    try {
      await ref
          .read(userManagementRepositoryProvider)
          .resetPassword(user.id, password);
      if (mounted) {
        AppToast.success(context, 'Password diubah dan sesi lama dicabut.');
      }
      _reload();
    } on DioException catch (error) {
      if (mounted) {
        AppToast.error(
          context,
          masterDataDioMessage(error, 'Password belum dapat diubah.'),
        );
      }
    }
  }

  Future<void> _revokeSessions(ManagedUser user) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Cabut semua sesi?'),
        content: Text(
          '${user.name} harus login kembali pada seluruh perangkat.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Cabut Sesi'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      await ref.read(userManagementRepositoryProvider).revokeSessions(user.id);
      if (mounted) {
        AppToast.success(context, 'Seluruh sesi pengguna berhasil dicabut.');
      }
      _reload();
    } on DioException catch (error) {
      if (mounted) {
        AppToast.error(
          context,
          masterDataDioMessage(error, 'Sesi belum dapat dicabut.'),
        );
      }
    }
  }
}

enum _UserAction { edit, resetPassword, revokeSessions }

class _UserCard extends StatelessWidget {
  const _UserCard({
    required this.user,
    required this.onEdit,
    required this.onResetPassword,
    required this.onRevokeSessions,
  });

  final ManagedUser user;
  final VoidCallback onEdit;
  final VoidCallback onResetPassword;
  final VoidCallback onRevokeSessions;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _UserManagementScreenState._outline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: _UserManagementScreenState._green.withValues(
                    alpha: 0.1,
                  ),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(
                  HeroiconsOutline.userCircle,
                  color: _UserManagementScreenState._deepGreen,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      user.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: _UserManagementScreenState._deepGreen,
                      ),
                    ),
                    Text(
                      '@${user.username}',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: _UserManagementScreenState._muted,
                      ),
                    ),
                  ],
                ),
              ),
              PopupMenuButton<_UserAction>(
                icon: const Icon(HeroiconsOutline.ellipsisVertical),
                onSelected: (action) {
                  switch (action) {
                    case _UserAction.edit:
                      onEdit();
                      break;
                    case _UserAction.resetPassword:
                      onResetPassword();
                      break;
                    case _UserAction.revokeSessions:
                      onRevokeSessions();
                      break;
                  }
                },
                itemBuilder: (_) => const [
                  PopupMenuItem(
                    value: _UserAction.edit,
                    child: Text('Ubah pengguna'),
                  ),
                  PopupMenuItem(
                    value: _UserAction.resetPassword,
                    child: Text('Reset password'),
                  ),
                  PopupMenuItem(
                    value: _UserAction.revokeSessions,
                    child: Text('Cabut semua sesi'),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _StatusPill(
                label: user.role,
                color: _UserManagementScreenState._green,
              ),
              _StatusPill(
                label: user.isActive ? 'Aktif' : 'Nonaktif',
                color: user.isActive
                    ? _UserManagementScreenState._green
                    : Colors.red.shade700,
              ),
            ],
          ),
          const Spacer(),
          const Divider(),
          Row(
            children: [
              const Icon(
                HeroiconsOutline.devicePhoneMobile,
                size: 18,
                color: _UserManagementScreenState._muted,
              ),
              const SizedBox(width: 8),
              Text(
                '${user.activeSessions} sesi aktif',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: _UserManagementScreenState._muted,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _UserFormDialog extends ConsumerStatefulWidget {
  const _UserFormDialog({required this.user, required this.roles});
  final ManagedUser? user;
  final List<String> roles;

  @override
  ConsumerState<_UserFormDialog> createState() => _UserFormDialogState();
}

class _UserFormDialogState extends ConsumerState<_UserFormDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _username;
  late final TextEditingController _email;
  late final TextEditingController _password;
  late String _role;
  late bool _active;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _name = TextEditingController(text: widget.user?.name);
    _username = TextEditingController(text: widget.user?.username);
    _email = TextEditingController(text: widget.user?.email);
    _password = TextEditingController();
    _role = widget.user?.role ?? widget.roles.first;
    _active = widget.user?.isActive ?? true;
  }

  @override
  void dispose() {
    _name.dispose();
    _username.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isEditing = widget.user != null;
    return AlertDialog(
      title: Text(isEditing ? 'Ubah Pengguna' : 'Tambah Pengguna'),
      content: SizedBox(
        width: 520,
        child: SingleChildScrollView(
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: _name,
                  decoration: const InputDecoration(labelText: 'Nama'),
                  validator: _required,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _username,
                  decoration: const InputDecoration(labelText: 'Username'),
                  validator: (value) => (value?.trim().length ?? 0) < 3
                      ? 'Username minimal 3 karakter.'
                      : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _email,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(
                    labelText: 'Email (opsional)',
                  ),
                ),
                if (!isEditing) ...[
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _password,
                    obscureText: true,
                    decoration: const InputDecoration(
                      labelText: 'Password awal',
                    ),
                    validator: (value) => (value?.length ?? 0) < 8
                        ? 'Password minimal 8 karakter.'
                        : null,
                  ),
                ],
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: _role,
                  decoration: const InputDecoration(labelText: 'Role'),
                  items: widget.roles
                      .map(
                        (role) =>
                            DropdownMenuItem(value: role, child: Text(role)),
                      )
                      .toList(),
                  onChanged: (role) {
                    if (role != null) setState(() => _role = role);
                  },
                ),
                SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Akun aktif'),
                  value: _active,
                  onChanged: (value) => setState(() => _active = value),
                ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.pop(context),
          child: const Text('Batal'),
        ),
        FilledButton(
          onPressed: _saving ? null : _save,
          child: Text(_saving ? 'Menyimpan...' : 'Simpan'),
        ),
      ],
    );
  }

  String? _required(String? value) =>
      value?.trim().isEmpty ?? true ? 'Field ini wajib diisi.' : null;

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() => _saving = true);
    try {
      final repository = ref.read(userManagementRepositoryProvider);
      if (widget.user == null) {
        await repository.createUser(
          name: _name.text,
          username: _username.text,
          email: _email.text,
          password: _password.text,
          role: _role,
          isActive: _active,
        );
      } else {
        await repository.updateUser(
          id: widget.user!.id,
          name: _name.text,
          username: _username.text,
          email: _email.text,
          role: _role,
          isActive: _active,
        );
      }
      if (mounted) Navigator.pop(context, true);
    } on DioException catch (error) {
      if (mounted) {
        AppToast.error(
          context,
          masterDataDioMessage(error, 'Pengguna belum dapat disimpan.'),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }
}

class _PasswordDialog extends StatefulWidget {
  const _PasswordDialog({required this.userName});
  final String userName;

  @override
  State<_PasswordDialog> createState() => _PasswordDialogState();
}

class _PasswordDialogState extends State<_PasswordDialog> {
  final _controller = TextEditingController();
  final _formKey = GlobalKey<FormState>();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Reset Password'),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Buat password baru untuk ${widget.userName}.'),
            const SizedBox(height: 16),
            TextFormField(
              controller: _controller,
              obscureText: true,
              autofocus: true,
              decoration: const InputDecoration(labelText: 'Password baru'),
              validator: (value) => (value?.length ?? 0) < 8
                  ? 'Password minimal 8 karakter.'
                  : null,
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Batal'),
        ),
        FilledButton(
          onPressed: () {
            if (_formKey.currentState?.validate() ?? false) {
              Navigator.pop(context, _controller.text);
            }
          },
          child: const Text('Simpan'),
        ),
      ],
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.label, required this.color});
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.1),
      borderRadius: BorderRadius.circular(999),
    ),
    child: Text(
      label,
      style: Theme.of(context).textTheme.labelMedium?.copyWith(
        color: color,
        fontWeight: FontWeight.w700,
      ),
    ),
  );
}

class _EmptyState extends StatelessWidget {
  const _EmptyState();
  @override
  Widget build(BuildContext context) => const Center(
    child: Padding(
      padding: EdgeInsets.all(48),
      child: Text('Tidak ada pengguna yang sesuai dengan pencarian.'),
    ),
  );
}

class _ErrorState extends StatelessWidget {
  const _ErrorState({required this.onRetry});
  final VoidCallback onRetry;
  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(48),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text('Pengguna belum dapat dimuat.'),
          const SizedBox(height: 12),
          FilledButton(onPressed: onRetry, child: const Text('Coba lagi')),
        ],
      ),
    ),
  );
}
