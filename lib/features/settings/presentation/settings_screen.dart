import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:heroicons_flutter/heroicons_flutter.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:restopos_mobile/app/debug/app_logger.dart';
import 'package:restopos_mobile/app/session/access_profile.dart';
import 'package:restopos_mobile/app/session/session_controller.dart';
import 'package:restopos_mobile/app/utils/app_label.dart';
import 'package:restopos_mobile/app/widgets/app_back_button.dart';
import 'package:restopos_mobile/app/widgets/app_toast.dart';
import 'package:restopos_mobile/app/widgets/responsive_content.dart';
import 'package:restopos_mobile/app/widgets/swipe_back_wrapper.dart';
import 'package:restopos_mobile/features/bills/data/bills_repository.dart';
import 'package:restopos_mobile/features/dashboard/data/dashboard_repository.dart';
import 'package:restopos_mobile/features/notifications/data/notifications_repository.dart';
import 'package:restopos_mobile/features/operations/data/operations_repository.dart';
import 'package:restopos_mobile/features/tables/data/tables_repository.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  static const _brandGreen = Color(0xFF0D6B3A);
  static const _brandDeepGreen = Color(0xFF004B36);
  static const _brandCream = Color(0xFFFFF6D8);
  static const _textMuted = Color(0xFF6E776C);
  static const _outline = Color(0xFFFFE8A3);

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  late final Future<PackageInfo> _packageInfoFuture =
      PackageInfo.fromPlatform();
  String? _navigatingRoute;
  int? _switchingBranchId;

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(sessionControllerProvider).session;
    final profile = AppAccessProfile.fromSession(session);
    final horizontalPadding = ResponsiveContent.horizontalPagePadding(context);
    final roleLabel = _roleLabel(profile.primaryRole);
    final roleSummary = _roleSummary(profile);
    final canViewPrinters = profile.canViewPrinters;

    return SwipeBackWrapper(
      fallbackRoute: '/dashboard',
      child: Scaffold(
        appBar: AppBar(
          automaticallyImplyLeading: false,
          leading: const AppTopBackButton(),
          title: const Text('Pengaturan'),
        ),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(0, 8, 0, 24),
          children: [
            ResponsiveContent(
              horizontalPadding: horizontalPadding,
              child: Container(
                padding: EdgeInsets.all(
                  ResponsiveContent.isDesktop(context) ? 24 : 20,
                ),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      SettingsScreen._brandGreen,
                      SettingsScreen._brandDeepGreen,
                    ],
                  ),
                  borderRadius: BorderRadius.circular(28),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Pengaturan Operasional',
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      roleSummary,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: SettingsScreen._brandCream.withValues(
                          alpha: 0.95,
                        ),
                        height: 1.45,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: [
                        _HeaderPill(
                          label: session?.user.name ?? 'Pengguna Aktif',
                        ),
                        _HeaderPill(label: roleLabel),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 18),
            ResponsiveContent(
              horizontalPadding: horizontalPadding,
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final isWide = constraints.maxWidth >= 860;

                  final masterCard = _SectionCard(
                    title: 'Modul Operasional',
                    subtitle: _moduleSectionSummary(profile),
                    child: Column(
                      children: [
                        if ((session?.user.branches.length ?? 0) > 1) ...[
                          _SettingTile(
                            title: 'Cabang Aktif',
                            subtitle:
                                session?.user.activeBranch?.name ??
                                'Pilih cabang operasional',
                            icon: HeroiconsOutline.buildingOffice2,
                            onTap: () => _showBranchPicker(),
                          ),
                          const SizedBox(height: 12),
                        ],
                        if (profile.canViewBranches) ...[
                          _SettingTile(
                            title: 'Kelola Cabang',
                            subtitle:
                                'Atur identitas cabang dan penempatan petugas operasional.',
                            icon: HeroiconsOutline.buildingOffice2,
                            onTap: () => _openRoute('/settings/branches'),
                          ),
                          const SizedBox(height: 12),
                        ],
                        if (profile.canManageRestaurantProfile) ...[
                          _SettingTile(
                            title: 'Notifikasi Pesanan',
                            subtitle:
                                'Atur pemberitahuan pesanan masuk untuk dapur, bar, waiter, QR, dan kasir.',
                            icon: HeroiconsOutline.bellAlert,
                            onTap: () =>
                                _openRoute('/settings/push-notifications'),
                          ),
                          const SizedBox(height: 12),
                          _SettingTile(
                            title: 'Pengaturan Pajak',
                            subtitle:
                                'Atur tarif pajak untuk seluruh pesanan baru di cabang aktif.',
                            icon: HeroiconsOutline.receiptPercent,
                            onTap: () => _openRoute('/settings/tax'),
                          ),
                          const SizedBox(height: 12),
                          _SettingTile(
                            title: 'Reminder Operasional',
                            subtitle:
                                'Atur pengingat reservasi mendekat dan transaksi event aktif di dashboard.',
                            icon: HeroiconsOutline.bellAlert,
                            onTap: () => _openRoute('/settings/reminders'),
                          ),
                          const SizedBox(height: 12),
                          _SettingTile(
                            title: 'Profil Restoran',
                            subtitle:
                                'Atur nama restoran, alamat, dan logo yang tampil pada struk.',
                            icon: HeroiconsOutline.buildingStorefront,
                            onTap: () =>
                                _openRoute('/settings/restaurant-profile'),
                          ),
                          const SizedBox(height: 12),
                        ],
                        if (profile.canViewUsers) ...[
                          _SettingTile(
                            title: 'Manajemen Pengguna',
                            subtitle:
                                'Tambah akun, tentukan role, dan atur akses pengguna operasional.',
                            icon: HeroiconsOutline.users,
                            onTap: () => _openRoute('/settings/users'),
                          ),
                          const SizedBox(height: 12),
                        ],
                        _SettingTile(
                          title: 'Master Data',
                          subtitle: _masterDataSummary(profile),
                          icon: HeroiconsOutline.cog6Tooth,
                          onTap: () => _openRoute('/settings/master-data'),
                        ),
                        const SizedBox(height: 12),
                        _SettingTile(
                          title: 'Pembaruan Aplikasi',
                          subtitle:
                              'Periksa dan pasang versi terbaru Warung Babeh.',
                          icon: HeroiconsOutline.arrowDownTray,
                          onTap: () => _openRoute('/settings/app-update'),
                        ),
                        if (canViewPrinters) ...[
                          const SizedBox(height: 12),
                          _SettingTile(
                            title: 'Koneksi Printer',
                            subtitle:
                                'Buka daftar printer thermal Bluetooth dan LAN untuk cek koneksi serta tes cetak.',
                            icon: HeroiconsOutline.printer,
                            onTap: () => _openRoute('/settings/printers'),
                          ),
                        ],
                      ],
                    ),
                  );

                  final ownerCard = profile.isOwnerAdmin
                      ? _SectionCard(
                          title: 'Laporan',
                          subtitle:
                              'Pantau penjualan dan performa usaha dari satu halaman ringkas.',
                          child: Column(
                            children: [
                              _SettingTile(
                                title: 'Laporan Penjualan',
                                subtitle:
                                    'Pantau omzet, top item, metode pembayaran, dan performa meja.',
                                icon: HeroiconsOutline.chartBarSquare,
                                onTap: () =>
                                    _openRoute('/settings/sales-summary'),
                              ),
                            ],
                          ),
                        )
                      : null;

                  final accountCard = _SectionCard(
                    title: 'Pengguna',
                    subtitle: 'Pengguna yang sedang masuk pada aplikasi ini.',
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFFFCF1),
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(color: SettingsScreen._outline),
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 48,
                                height: 48,
                                decoration: BoxDecoration(
                                  color: SettingsScreen._brandGreen.withValues(
                                    alpha: 0.10,
                                  ),
                                  borderRadius: BorderRadius.circular(16),
                                ),
                                child: const Icon(
                                  HeroiconsOutline.userCircle,
                                  color: SettingsScreen._brandDeepGreen,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      session?.user.name ?? '-',
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleSmall
                                          ?.copyWith(
                                            fontWeight: FontWeight.w800,
                                            color:
                                                SettingsScreen._brandDeepGreen,
                                          ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      '@${session?.user.username ?? '-'}',
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodySmall
                                          ?.copyWith(
                                            color: SettingsScreen._textMuted,
                                          ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),
                        SizedBox(
                          width: double.infinity,
                          child: OutlinedButton.icon(
                            onPressed: () async {
                              await ref
                                  .read(sessionControllerProvider.notifier)
                                  .logout();
                              if (context.mounted) {
                                AppToast.success(
                                  context,
                                  'Anda berhasil keluar dari aplikasi.',
                                );
                                context.go('/login');
                              }
                            },
                            icon: const Icon(
                              HeroiconsOutline.arrowRightStartOnRectangle,
                            ),
                            label: const Text('Logout'),
                          ),
                        ),
                      ],
                    ),
                  );

                  if (!isWide) {
                    return Column(
                      children: [
                        masterCard,
                        if (ownerCard != null) ...[
                          const SizedBox(height: 18),
                          ownerCard,
                        ],
                        const SizedBox(height: 18),
                        accountCard,
                      ],
                    );
                  }

                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          children: [
                            masterCard,
                            if (ownerCard != null) ...[
                              const SizedBox(height: 18),
                              ownerCard,
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(width: 18),
                      Expanded(child: accountCard),
                    ],
                  );
                },
              ),
            ),
            const SizedBox(height: 20),
            FutureBuilder<PackageInfo>(
              future: _packageInfoFuture,
              builder: (context, snapshot) {
                final info = snapshot.data;
                if (info == null) return const SizedBox.shrink();
                return Center(
                  child: Text(
                    'Warung Babeh • Versi ${info.version} (${info.buildNumber})',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: SettingsScreen._textMuted,
                    ),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  static String _roleLabel(String role) {
    if (role.trim().isEmpty) {
      return 'Operasional';
    }

    return formatRoleName(role);
  }

  static String _roleSummary(AppAccessProfile profile) {
    if (profile.isOwnerAdmin) {
      return 'Atur data restoran, printer, pengingat, dan laporan dari satu halaman utama.';
    }

    if (profile.isCashier) {
      return 'Buka menu yang dibutuhkan kasir tanpa menampilkan bagian yang tidak perlu.';
    }

    if (profile.isWaiter) {
      return 'Buka menu yang mendukung pelayanan meja dan kebutuhan tamu.';
    }

    if (profile.isKitchen) {
      return 'Buka menu yang mendukung alur kerja dapur.';
    }

    if (profile.isBar) {
      return 'Buka menu yang mendukung alur kerja bar.';
    }

    return 'Buka pengaturan penting restoran dari satu halaman yang ringkas.';
  }

  static String _moduleSectionSummary(AppAccessProfile profile) {
    if (profile.isOwnerAdmin) {
      return 'Semua menu penting restoran dikumpulkan di sini agar lebih mudah dibuka.';
    }

    if (profile.isCashier) {
      return 'Tampilkan hanya menu yang dibutuhkan kasir saat melayani transaksi.';
    }

    if (profile.isWaiter) {
      return 'Tampilkan hanya menu yang mendukung pelayanan meja dan kebutuhan tamu.';
    }

    if (profile.isKitchen) {
      return 'Tampilkan hanya menu pendukung yang masih relevan untuk dapur.';
    }

    if (profile.isBar) {
      return 'Tampilkan hanya menu pendukung yang masih relevan untuk bar.';
    }

    return 'Tampilkan hanya menu yang memang dipakai pada akun ini.';
  }

  static String _masterDataSummary(AppAccessProfile profile) {
    final labels = <String>[];

    if (profile.canManageTables) {
      labels.add('meja');
    }
    if (profile.canManageMenus) {
      labels.add('menu');
    }
    if (profile.canManageCustomers) {
      labels.add('pelanggan');
    }
    if (profile.canManageReservations ||
        profile.canOperateReservations ||
        profile.canViewReservations) {
      labels.add('reservasi');
    }

    if (labels.isEmpty) {
      return 'Buka pusat data restoran dari satu halaman.';
    }

    return 'Kelola ${_joinLabels(labels)} dari satu halaman.';
  }

  static String _joinLabels(List<String> labels) {
    if (labels.length == 1) {
      return labels.first;
    }

    if (labels.length == 2) {
      return '${labels.first} dan ${labels.last}';
    }

    final head = labels.sublist(0, labels.length - 1).join(', ');
    return '$head, dan ${labels.last}';
  }

  Future<void> _refreshOperationalContext() async {
    ref.invalidate(dashboardSummaryProvider);
    ref.invalidate(tablesListProvider);
    ref.invalidate(activeBillsProvider);
    ref.invalidate(recentBillsProvider);
    ref.invalidate(notificationsProvider);
    ref.invalidate(roleQueueProvider);

    await Future.wait([
      ref.refresh(dashboardSummaryProvider.future),
      ref.refresh(tablesListProvider.future),
      ref.refresh(activeBillsProvider.future),
      ref.refresh(recentBillsProvider.future),
      ref.refresh(notificationsProvider.future),
      ref.refresh(roleQueueProvider.future),
    ]);
  }

  Future<void> _showBranchPicker() async {
    final user = ref.read(sessionControllerProvider).session?.user;
    if (user == null || user.branches.length < 2) {
      return;
    }

    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Pilih Cabang',
                style: Theme.of(sheetContext).textTheme.titleLarge?.copyWith(
                  color: SettingsScreen._brandDeepGreen,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 6),
              const Text(
                'Data operasional akan mengikuti cabang yang dipilih.',
              ),
              const SizedBox(height: 16),
              ...user.branches.map((branch) {
                final isActive = branch.id == user.activeBranch?.id;
                final isLoading = branch.id == _switchingBranchId;

                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: ListTile(
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(18),
                      side: BorderSide(
                        color: isActive
                            ? SettingsScreen._brandGreen
                            : SettingsScreen._outline,
                      ),
                    ),
                    tileColor: isActive
                        ? SettingsScreen._brandGreen.withValues(alpha: 0.08)
                        : Colors.white,
                    leading: Icon(
                      HeroiconsOutline.buildingOffice2,
                      color: SettingsScreen._brandGreen,
                    ),
                    title: Text(
                      branch.name,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    subtitle: Text(
                      branch.address?.isNotEmpty == true
                          ? branch.address!
                          : branch.code,
                    ),
                    trailing: isLoading
                        ? const SizedBox.square(
                            dimension: 22,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : Icon(
                            isActive
                                ? HeroiconsSolid.checkCircle
                                : HeroiconsOutline.chevronRight,
                            color: SettingsScreen._brandGreen,
                          ),
                    onTap: isActive || _switchingBranchId != null
                        ? null
                        : () => _switchBranch(sheetContext, branch.id),
                  ),
                );
              }),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _switchBranch(BuildContext sheetContext, int branchId) async {
    setState(() => _switchingBranchId = branchId);
    final switched = await ref
        .read(sessionControllerProvider.notifier)
        .switchBranch(branchId);

    if (!mounted) {
      return;
    }
    setState(() => _switchingBranchId = null);

    if (!switched) {
      AppToast.error(context, 'Cabang belum dapat diubah. Coba lagi.');
      return;
    }

    if (sheetContext.mounted) {
      Navigator.of(sheetContext).pop();
    }
    await _refreshOperationalContext();
    if (mounted) {
      AppToast.success(context, 'Cabang operasional berhasil diubah.');
    }
  }

  Future<void> _openRoute(String route) async {
    if (_navigatingRoute != null) {
      AppLogger.log(
        'SETTINGS',
        'ignored push while navigating | current=${GoRouterState.of(context).uri.path} | target=$route | pending=$_navigatingRoute',
      );
      return;
    }

    if (GoRouterState.of(context).uri.path == route) {
      AppLogger.log('SETTINGS', 'ignored push to current route | route=$route');
      return;
    }

    AppLogger.log(
      'SETTINGS',
      'push requested | from=${GoRouterState.of(context).uri.path} | to=$route',
    );
    setState(() => _navigatingRoute = route);

    try {
      await context.push(route);
      if (mounted) {
        await _refreshOperationalContext();
      }
      AppLogger.log('SETTINGS', 'push completed | target=$route');
    } catch (error, stackTrace) {
      AppLogger.logError(
        'SETTINGS',
        error,
        stackTrace: stackTrace,
        message: 'push failed | target=$route',
      );
      rethrow;
    } finally {
      if (mounted) {
        setState(() => _navigatingRoute = null);
      }
    }
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({
    required this.title,
    required this.subtitle,
    required this.child,
  });

  final String title;
  final String subtitle;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(ResponsiveContent.isDesktop(context) ? 24 : 20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: SettingsScreen._outline),
        boxShadow: [
          BoxShadow(
            color: SettingsScreen._brandDeepGreen.withValues(alpha: 0.05),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w800,
              color: SettingsScreen._brandDeepGreen,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            subtitle,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: SettingsScreen._textMuted,
              height: 1.45,
            ),
          ),
          const SizedBox(height: 18),
          child,
        ],
      ),
    );
  }
}

class _SettingTile extends StatelessWidget {
  const _SettingTile({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: const Color(0xFFFFFCF1),
      borderRadius: BorderRadius.circular(22),
      child: InkWell(
        borderRadius: BorderRadius.circular(22),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: SettingsScreen._brandGreen.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(icon, color: SettingsScreen._brandDeepGreen),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: SettingsScreen._brandDeepGreen,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      subtitle,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: const Color(0xFF6E776C),
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              const Icon(
                HeroiconsOutline.chevronRight,
                color: SettingsScreen._brandDeepGreen,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HeaderPill extends StatelessWidget {
  const _HeaderPill({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelLarge?.copyWith(
          color: Colors.white,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
