import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:heroicons_flutter/heroicons_flutter.dart';
import 'package:restopos_mobile/app/session/access_profile.dart';
import 'package:restopos_mobile/app/session/session_controller.dart';
import 'package:restopos_mobile/app/widgets/app_back_button.dart';
import 'package:restopos_mobile/app/widgets/app_toast.dart';
import 'package:restopos_mobile/app/widgets/responsive_content.dart';
import 'package:restopos_mobile/app/widgets/swipe_back_wrapper.dart';
import 'package:restopos_mobile/features/settings/data/branch_management_repository.dart';
import 'package:restopos_mobile/features/settings/presentation/master_data_shared.dart';

class BranchManagementScreen extends ConsumerStatefulWidget {
  const BranchManagementScreen({super.key});

  @override
  ConsumerState<BranchManagementScreen> createState() =>
      _BranchManagementScreenState();
}

class _BranchManagementScreenState
    extends ConsumerState<BranchManagementScreen> {
  static const _green = Color(0xFF0D6B3A);
  static const _deepGreen = Color(0xFF004B36);
  static const _outline = Color(0xFFFFE19A);
  static const _muted = Color(0xFF6E776C);

  Future<BranchManagementData>? _future;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  void _reload() {
    setState(() {
      _future = ref.read(branchManagementRepositoryProvider).fetch();
    });
  }

  @override
  Widget build(BuildContext context) {
    final profile = AppAccessProfile.fromSession(
      ref.watch(sessionControllerProvider).session,
    );
    final activeBranchId = ref
        .watch(sessionControllerProvider)
        .session
        ?.user
        .activeBranch
        ?.id;
    final padding = ResponsiveContent.horizontalPagePadding(context);

    return SwipeBackWrapper(
      fallbackRoute: '/settings',
      child: Scaffold(
        appBar: AppBar(
          automaticallyImplyLeading: false,
          leading: const AppTopBackButton(fallbackRoute: '/settings'),
          title: const Text('Kelola Cabang'),
        ),
        floatingActionButton: profile.canManageBranches
            ? FloatingActionButton.extended(
                onPressed: () => _openForm(),
                icon: const Icon(HeroiconsOutline.plus),
                label: const Text('Tambah Cabang'),
              )
            : null,
        body: RefreshIndicator(
          onRefresh: () async => _reload(),
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.only(bottom: 104),
            children: [
              ResponsiveContent(
                horizontalPadding: padding,
                child: const MasterDataHeaderCard(
                  title: 'Jaringan Cabang',
                  subtitle:
                      'Kelola identitas cabang dan tempatkan petugas sesuai lokasi operasional.',
                ),
              ),
              const SizedBox(height: 18),
              ResponsiveContent(
                horizontalPadding: padding,
                child: FutureBuilder<BranchManagementData>(
                  future: _future,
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
                      return MasterDataErrorState(
                        message: 'Daftar cabang belum dapat dimuat.',
                        onRetry: _reload,
                      );
                    }

                    final data = snapshot.data;
                    final branches = data?.branches ?? const <ManagedBranch>[];
                    if (branches.isEmpty) {
                      return const MasterDataEmptyState(
                        message: 'Belum ada cabang yang dapat dikelola.',
                      );
                    }

                    return LayoutBuilder(
                      builder: (context, constraints) {
                        final columns = constraints.maxWidth >= 1040
                            ? 3
                            : constraints.maxWidth >= 660
                            ? 2
                            : 1;
                        return GridView.builder(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          itemCount: branches.length,
                          gridDelegate:
                              SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: columns,
                                crossAxisSpacing: 14,
                                mainAxisSpacing: 14,
                                mainAxisExtent: 274,
                              ),
                          itemBuilder: (context, index) {
                            final branch = branches[index];
                            return _BranchCard(
                              branch: branch,
                              isCurrent: branch.id == activeBranchId,
                              canManage: profile.canManageBranches,
                              onEdit: () => _openForm(branch),
                              onManageUsers: () => _openUsers(
                                branch,
                                data?.availableUsers ?? const [],
                                data?.availableRoles ?? const [],
                              ),
                            );
                          },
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

  Future<void> _openForm([ManagedBranch? branch]) async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => _BranchFormDialog(branch: branch),
    );
    if (saved == true && mounted) {
      await ref.read(sessionControllerProvider.notifier).refreshCurrentUser();
      if (!mounted) return;
      AppToast.success(
        context,
        branch == null
            ? 'Cabang berhasil ditambahkan.'
            : 'Cabang berhasil diperbarui.',
      );
      _reload();
    }
  }

  Future<void> _openUsers(
    ManagedBranch branch,
    List<BranchAvailableUser> users,
    List<String> roles,
  ) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _BranchMembersSheet(
        branch: branch,
        users: users,
        roles: roles,
        onChanged: _reload,
      ),
    );
  }
}

class _BranchCard extends StatelessWidget {
  const _BranchCard({
    required this.branch,
    required this.isCurrent,
    required this.canManage,
    required this.onEdit,
    required this.onManageUsers,
  });

  final ManagedBranch branch;
  final bool isCurrent;
  final bool canManage;
  final VoidCallback onEdit;
  final VoidCallback onManageUsers;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: _BranchManagementScreenState._outline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: _BranchManagementScreenState._green.withValues(
                    alpha: 0.10,
                  ),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: const Icon(
                  HeroiconsOutline.buildingOffice2,
                  color: _BranchManagementScreenState._deepGreen,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      branch.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        color: _BranchManagementScreenState._deepGreen,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      branch.code,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: _BranchManagementScreenState._muted,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
              _BranchPill(
                label: isCurrent
                    ? 'Aktif digunakan'
                    : branch.isActive
                    ? 'Aktif'
                    : 'Nonaktif',
                color: branch.isActive
                    ? _BranchManagementScreenState._green
                    : Colors.red.shade700,
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              const Icon(
                HeroiconsOutline.mapPin,
                size: 18,
                color: _BranchManagementScreenState._muted,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  branch.address?.trim().isNotEmpty == true
                      ? branch.address!
                      : 'Alamat belum diatur',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: _BranchManagementScreenState._muted,
                    height: 1.35,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _BranchMetric(
                  label: 'Petugas',
                  value: '${branch.activeUsersCount}',
                  icon: HeroiconsOutline.users,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _BranchMetric(
                  label: 'Menu aktif',
                  value: '${branch.activeMenusCount}',
                  icon: HeroiconsOutline.clipboardDocumentList,
                ),
              ),
            ],
          ),
          const Spacer(),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: canManage ? onManageUsers : null,
                  icon: const Icon(HeroiconsOutline.userGroup),
                  label: const Text('Petugas'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: canManage ? onEdit : null,
                  icon: const Icon(HeroiconsOutline.pencilSquare),
                  label: const Text('Ubah'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _BranchMetric extends StatelessWidget {
  const _BranchMetric({
    required this.label,
    required this.value,
    required this.icon,
  });

  final String label;
  final String value;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFF2F7F3),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          Icon(icon, size: 20, color: _BranchManagementScreenState._green),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: _BranchManagementScreenState._muted,
                  ),
                ),
                Text(
                  value,
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    color: _BranchManagementScreenState._deepGreen,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _BranchPill extends StatelessWidget {
  const _BranchPill({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.11),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
          color: color,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

class _BranchFormDialog extends ConsumerStatefulWidget {
  const _BranchFormDialog({required this.branch});

  final ManagedBranch? branch;

  @override
  ConsumerState<_BranchFormDialog> createState() => _BranchFormDialogState();
}

class _BranchFormDialogState extends ConsumerState<_BranchFormDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _code;
  late final TextEditingController _name;
  late final TextEditingController _address;
  late final TextEditingController _phone;
  bool _isActive = true;
  bool _copyMenus = true;
  bool _copyProfile = true;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final branch = widget.branch;
    _code = TextEditingController(text: branch?.code ?? '');
    _name = TextEditingController(text: branch?.name ?? '');
    _address = TextEditingController(text: branch?.address ?? '');
    _phone = TextEditingController(text: branch?.phone ?? '');
    _isActive = branch?.isActive ?? true;
  }

  @override
  void dispose() {
    _code.dispose();
    _name.dispose();
    _address.dispose();
    _phone.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.branch == null ? 'Tambah Cabang' : 'Ubah Cabang'),
      content: SizedBox(
        width: 540,
        child: SingleChildScrollView(
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: _name,
                  decoration: const InputDecoration(labelText: 'Nama Cabang'),
                  validator: _required,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _code,
                  textCapitalization: TextCapitalization.characters,
                  decoration: const InputDecoration(
                    labelText: 'Kode Cabang',
                    hintText: 'Contoh: JKT-SELATAN',
                    helperText: 'Spasi otomatis diubah menjadi tanda hubung.',
                  ),
                  onChanged: _normalizeCode,
                  validator: (value) {
                    final requiredMessage = _required(value);
                    if (requiredMessage != null) return requiredMessage;
                    if (BranchManagementRepository.normalizeCode(
                      value!,
                    ).isEmpty) {
                      return 'Kode cabang belum valid.';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _address,
                  minLines: 2,
                  maxLines: 3,
                  decoration: const InputDecoration(labelText: 'Alamat'),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _phone,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(labelText: 'Nomor Telepon'),
                ),
                const SizedBox(height: 8),
                if (widget.branch == null) ...[
                  SwitchListTile.adaptive(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Salin konfigurasi menu'),
                    subtitle: const Text(
                      'Harga dan ketersediaan awal mengikuti cabang aktif.',
                    ),
                    value: _copyMenus,
                    onChanged: (value) => setState(() => _copyMenus = value),
                  ),
                  SwitchListTile.adaptive(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Salin profil restoran'),
                    subtitle: const Text(
                      'Nama, alamat struk, dan pengaturan awal ikut disalin.',
                    ),
                    value: _copyProfile,
                    onChanged: (value) => setState(() => _copyProfile = value),
                  ),
                ] else
                  SwitchListTile.adaptive(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Cabang aktif'),
                    value: _isActive,
                    onChanged: (value) => setState(() => _isActive = value),
                  ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.pop(context, false),
          child: const Text('Batal'),
        ),
        FilledButton(
          onPressed: _saving ? null : _save,
          child: Text(_saving ? 'Menyimpan...' : 'Simpan'),
        ),
      ],
    );
  }

  String? _required(String? value) {
    return value?.trim().isEmpty ?? true ? 'Wajib diisi.' : null;
  }

  void _normalizeCode(String value) {
    final normalized = BranchManagementRepository.normalizeCode(value);
    if (normalized == value) return;
    _code.value = TextEditingValue(
      text: normalized,
      selection: TextSelection.collapsed(offset: normalized.length),
    );
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() => _saving = true);
    try {
      final repository = ref.read(branchManagementRepositoryProvider);
      if (widget.branch == null) {
        await repository.create(
          code: _code.text,
          name: _name.text,
          address: _address.text,
          phone: _phone.text,
          copyMenuSettings: _copyMenus,
          copyRestaurantSettings: _copyProfile,
        );
      } else {
        await repository.update(
          id: widget.branch!.id,
          code: _code.text,
          name: _name.text,
          address: _address.text,
          phone: _phone.text,
          isActive: _isActive,
        );
      }
      if (mounted) Navigator.pop(context, true);
    } on DioException catch (error) {
      if (mounted) {
        AppToast.error(
          context,
          masterDataDioMessage(error, 'Cabang belum dapat disimpan.'),
        );
        setState(() => _saving = false);
      }
    }
  }
}

class _BranchMembersSheet extends ConsumerStatefulWidget {
  const _BranchMembersSheet({
    required this.branch,
    required this.users,
    required this.roles,
    required this.onChanged,
  });

  final ManagedBranch branch;
  final List<BranchAvailableUser> users;
  final List<String> roles;
  final VoidCallback onChanged;

  @override
  ConsumerState<_BranchMembersSheet> createState() =>
      _BranchMembersSheetState();
}

class _BranchMembersSheetState extends ConsumerState<_BranchMembersSheet> {
  late final Set<int> _assigned;
  late final Map<int, String> _selectedRoles;
  final Set<int> _busy = {};

  @override
  void initState() {
    super.initState();
    _assigned = widget.branch.users
        .where((member) => member.isActive)
        .map((member) => member.id)
        .toSet();
    _selectedRoles = {};
    for (final user in widget.users) {
      final matchingMembers = widget.branch.users.where(
        (member) => member.id == user.id,
      );
      _selectedRoles[user.id] =
          (matchingMembers.isEmpty ? null : matchingMembers.first.role) ??
          user.role ??
          (widget.roles.isNotEmpty ? widget.roles.first : 'Waiter');
    }
  }

  @override
  Widget build(BuildContext context) {
    return FractionallySizedBox(
      heightFactor: 0.88,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 12, 12),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Petugas ${widget.branch.name}',
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          color: _BranchManagementScreenState._deepGreen,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 4),
                      const Text('Aktifkan akses petugas untuk cabang ini.'),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(HeroiconsOutline.xMark),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: widget.users.isEmpty
                ? const Center(child: Text('Belum ada pengguna operasional.'))
                : ListView.separated(
                    padding: const EdgeInsets.all(16),
                    itemCount: widget.users.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (context, index) {
                      final user = widget.users[index];
                      final assigned = _assigned.contains(user.id);
                      final busy = _busy.contains(user.id);
                      return Container(
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(
                            color: _BranchManagementScreenState._outline,
                          ),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(14, 10, 8, 10),
                          child: Row(
                            children: [
                              const Icon(HeroiconsOutline.userCircle),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      user.name,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    Text('@${user.username}'),
                                    if (widget.roles.isNotEmpty)
                                      DropdownButton<String>(
                                        value: _selectedRoles[user.id],
                                        isDense: true,
                                        underline: const SizedBox.shrink(),
                                        items: widget.roles
                                            .map(
                                              (role) => DropdownMenuItem(
                                                value: role,
                                                child: Text(role),
                                              ),
                                            )
                                            .toList(),
                                        onChanged: busy
                                            ? null
                                            : (role) => _changeRole(user, role),
                                      ),
                                  ],
                                ),
                              ),
                              Switch.adaptive(
                                value: assigned,
                                onChanged: busy || !user.isActive
                                    ? null
                                    : (value) => _toggle(user, value),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Future<void> _toggle(BranchAvailableUser user, bool assign) async {
    setState(() => _busy.add(user.id));
    try {
      final repository = ref.read(branchManagementRepositoryProvider);
      if (assign) {
        await repository.assignUser(
          branchId: widget.branch.id,
          userId: user.id,
          role: _selectedRoles[user.id] ?? user.role ?? 'Waiter',
        );
        _assigned.add(user.id);
      } else {
        await repository.removeUser(
          branchId: widget.branch.id,
          userId: user.id,
        );
        _assigned.remove(user.id);
      }
      await ref.read(sessionControllerProvider.notifier).refreshCurrentUser();
      widget.onChanged();
      if (mounted) {
        AppToast.success(
          context,
          assign
              ? 'Akses petugas ditambahkan.'
              : 'Akses petugas dinonaktifkan.',
        );
      }
    } on DioException catch (error) {
      if (mounted) {
        AppToast.error(
          context,
          masterDataDioMessage(error, 'Akses petugas belum dapat diubah.'),
        );
      }
    } finally {
      if (mounted) setState(() => _busy.remove(user.id));
    }
  }

  Future<void> _changeRole(BranchAvailableUser user, String? role) async {
    if (role == null || role == _selectedRoles[user.id]) return;
    setState(() => _selectedRoles[user.id] = role);
    if (!_assigned.contains(user.id)) return;

    setState(() => _busy.add(user.id));
    try {
      await ref
          .read(branchManagementRepositoryProvider)
          .assignUser(branchId: widget.branch.id, userId: user.id, role: role);
      await ref.read(sessionControllerProvider.notifier).refreshCurrentUser();
      widget.onChanged();
      if (mounted) {
        AppToast.success(context, 'Role cabang berhasil diperbarui.');
      }
    } on DioException catch (error) {
      if (mounted) {
        AppToast.error(
          context,
          masterDataDioMessage(error, 'Role cabang belum dapat diperbarui.'),
        );
      }
    } finally {
      if (mounted) setState(() => _busy.remove(user.id));
    }
  }
}
