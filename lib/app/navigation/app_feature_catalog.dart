import 'package:flutter/material.dart';
import 'package:heroicons_flutter/heroicons_flutter.dart';
import 'package:restopos_mobile/app/session/access_profile.dart';

class AppFeatureEntry {
  const AppFeatureEntry({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.color,
    required this.route,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;
  final String route;
}

List<AppFeatureEntry> buildAvailableFeatures(
  AppAccessProfile profile, {
  int pendingQrOrdersCount = 0,
}) {
  const green = Color(0xFF0D6B3A);
  const blue = Color(0xFF1D6FD8);
  const gold = Color(0xFFE3B51C);
  const teal = Color(0xFF178A87);
  const purple = Color(0xFF7A4CC2);
  const orange = Color(0xFFE38B16);
  const gray = Color(0xFF7A8479);
  final features = <AppFeatureEntry>[];

  void add(AppFeatureEntry feature) {
    if (!features.any((item) => item.route == feature.route)) {
      features.add(feature);
    }
  }

  if (profile.canViewTables) {
    add(
      const AppFeatureEntry(
        title: 'Meja',
        subtitle: 'Pantau status meja dan area makan',
        icon: HeroiconsOutline.homeModern,
        color: green,
        route: '/tables',
      ),
    );
  }
  if (profile.canViewBills) {
    add(
      const AppFeatureEntry(
        title: 'Tagihan',
        subtitle: 'Pantau transaksi yang masih berjalan',
        icon: HeroiconsOutline.receiptPercent,
        color: blue,
        route: '/bills',
      ),
    );
  }
  if (profile.canCreateOrder) {
    add(
      const AppFeatureEntry(
        title: 'Pesanan Baru',
        subtitle: 'Buka transaksi dan catat pesanan pelanggan',
        icon: HeroiconsOutline.plusCircle,
        color: green,
        route: '/orders/new',
      ),
    );
  }
  if (profile.canApproveQrOrders) {
    add(
      AppFeatureEntry(
        title: 'Pesanan QR',
        subtitle: pendingQrOrdersCount > 0
            ? '$pendingQrOrdersCount pesanan menunggu persetujuan'
            : 'Tinjau pesanan pelanggan dari meja',
        icon: HeroiconsOutline.qrCode,
        color: gold,
        route: '/qr-orders',
      ),
    );
  }
  if (profile.canViewReservations ||
      profile.canManageReservations ||
      profile.canOperateReservations) {
    add(
      const AppFeatureEntry(
        title: 'Reservasi',
        subtitle: 'Pantau jadwal, konfirmasi, dan kedatangan tamu',
        icon: HeroiconsOutline.calendarDays,
        color: teal,
        route: '/settings/master-data/reservations',
      ),
    );
  }
  if (profile.canViewHistory) {
    add(
      const AppFeatureEntry(
        title: 'Riwayat',
        subtitle: 'Lihat transaksi yang telah diselesaikan',
        icon: HeroiconsOutline.clock,
        color: gray,
        route: '/history',
      ),
    );
  }
  if (profile.canUseOperationsQueue) {
    final title = profile.isKitchen
        ? 'Antrian Dapur'
        : profile.isBar
        ? 'Antrian Bar'
        : 'Antrian Antar';
    final subtitle = profile.isKitchen
        ? 'Pantau proses produksi makanan'
        : profile.isBar
        ? 'Pantau proses produksi minuman'
        : 'Pantau item yang siap diantar';
    final icon = profile.isKitchen
        ? HeroiconsOutline.fire
        : profile.isBar
        ? HeroiconsOutline.beaker
        : HeroiconsOutline.truck;
    final color = profile.isKitchen
        ? orange
        : profile.isBar
        ? purple
        : blue;
    add(
      AppFeatureEntry(
        title: title,
        subtitle: subtitle,
        icon: icon,
        color: color,
        route: '/operations/queue',
      ),
    );
  }
  if (profile.canViewOperationsHistory) {
    add(
      const AppFeatureEntry(
        title: 'Riwayat Produksi',
        subtitle: 'Lihat item yang telah selesai diproses',
        icon: HeroiconsOutline.clock,
        color: gray,
        route: '/operations/history',
      ),
    );
  }

  if (profile.canViewBranches) {
    add(
      const AppFeatureEntry(
        title: 'Kelola Cabang',
        subtitle: 'Atur identitas cabang dan penempatan petugas',
        icon: HeroiconsOutline.buildingOffice2,
        color: teal,
        route: '/settings/branches',
      ),
    );
  }
  if (profile.canManageReminderSettings) {
    add(
      const AppFeatureEntry(
        title: 'Reminder Operasional',
        subtitle: 'Atur pengingat reservasi dan transaksi event',
        icon: HeroiconsOutline.bellAlert,
        color: gold,
        route: '/settings/reminders',
      ),
    );
  }
  if (profile.canManageRestaurantProfile) {
    add(
      const AppFeatureEntry(
        title: 'Notifikasi Pesanan',
        subtitle: 'Atur pemberitahuan pesanan masuk untuk tiap bagian',
        icon: HeroiconsOutline.bellAlert,
        color: gold,
        route: '/settings/push-notifications',
      ),
    );
  }
  if (profile.canManageRestaurantProfile) {
    add(
      const AppFeatureEntry(
        title: 'Profil Restoran',
        subtitle: 'Atur identitas restoran yang tampil pada struk',
        icon: HeroiconsOutline.buildingStorefront,
        color: green,
        route: '/settings/restaurant-profile',
      ),
    );
  }
  if (profile.canViewUsers) {
    add(
      const AppFeatureEntry(
        title: 'Manajemen Pengguna',
        subtitle: 'Kelola akun, role, dan akses pengguna',
        icon: HeroiconsOutline.users,
        color: blue,
        route: '/settings/users',
      ),
    );
  }
  if (profile.canOpenSettings) {
    add(
      const AppFeatureEntry(
        title: 'Master Data',
        subtitle: 'Buka seluruh data inti operasional restoran',
        icon: HeroiconsOutline.cog6Tooth,
        color: gray,
        route: '/settings/master-data',
      ),
    );
  }
  if (profile.canViewPrinters) {
    add(
      const AppFeatureEntry(
        title: 'Koneksi Printer',
        subtitle: 'Kelola dan uji printer thermal restoran',
        icon: HeroiconsOutline.printer,
        color: purple,
        route: '/settings/printers',
      ),
    );
  }

  if (profile.canManageTables) {
    add(
      const AppFeatureEntry(
        title: 'Data Meja',
        subtitle: 'Tambah dan perbarui meja restoran',
        icon: HeroiconsOutline.squares2x2,
        color: teal,
        route: '/settings/master-data/tables',
      ),
    );
  }
  if (profile.canManageMenus) {
    add(
      const AppFeatureEntry(
        title: 'Kategori Menu',
        subtitle: 'Atur kelompok makanan dan minuman',
        icon: HeroiconsOutline.tag,
        color: orange,
        route: '/settings/master-data/categories',
      ),
    );
    add(
      const AppFeatureEntry(
        title: 'Data Menu',
        subtitle: 'Kelola menu, harga, foto, dan ketersediaan',
        icon: HeroiconsOutline.clipboardDocumentList,
        color: green,
        route: '/settings/master-data/menus',
      ),
    );
    add(
      const AppFeatureEntry(
        title: 'Stok Barang',
        subtitle: 'Kelola stok, batas minimum, dan harga modal',
        icon: HeroiconsOutline.archiveBox,
        color: purple,
        route: '/settings/master-data/ingredients',
      ),
    );
  }
  if (profile.canManageCustomers) {
    add(
      const AppFeatureEntry(
        title: 'Data Pelanggan',
        subtitle: 'Kelola identitas dan catatan pelanggan',
        icon: HeroiconsOutline.userGroup,
        color: blue,
        route: '/settings/master-data/customers',
      ),
    );
  }
  if (profile.isOwnerAdmin) {
    add(
      const AppFeatureEntry(
        title: 'Laporan Penjualan',
        subtitle: 'Pantau omzet, transaksi, dan kinerja penjualan',
        icon: HeroiconsOutline.chartBarSquare,
        color: green,
        route: '/settings/sales-summary',
      ),
    );
  }

  return features;
}

List<AppFeatureEntry> buildDashboardFeatureEntries(
  AppAccessProfile profile, {
  int pendingQrOrdersCount = 0,
}) {
  final features = buildAvailableFeatures(
    profile,
    pendingQrOrdersCount: pendingQrOrdersCount,
  );
  if (features.length < 8) {
    return features;
  }

  return [
    ...features.take(7),
    const AppFeatureEntry(
      title: 'Lihat Semua',
      subtitle: 'Buka seluruh fitur yang tersedia',
      icon: HeroiconsOutline.squares2x2,
      color: Color(0xFF004B36),
      route: '/features',
    ),
  ];
}
