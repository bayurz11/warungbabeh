import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:heroicons_flutter/heroicons_flutter.dart';
import 'package:restopos_mobile/app/widgets/app_back_button.dart';
import 'package:restopos_mobile/app/widgets/app_toast.dart';
import 'package:restopos_mobile/app/widgets/responsive_content.dart';
import 'package:restopos_mobile/app/widgets/swipe_back_wrapper.dart';
import 'package:restopos_mobile/features/settings/data/master_data_repository.dart';

class PushNotificationSettingsScreen extends ConsumerStatefulWidget {
  const PushNotificationSettingsScreen({super.key});

  @override
  ConsumerState<PushNotificationSettingsScreen> createState() =>
      _PushNotificationSettingsScreenState();
}

class _PushNotificationSettingsScreenState
    extends ConsumerState<PushNotificationSettingsScreen> {
  PushNotificationSettingsData _settings = const PushNotificationSettingsData(
    enabled: true,
    kitchenNew: true,
    barNew: true,
    waiterReady: true,
    qrPending: true,
    cashierBill: true,
    operationalReminders: true,
  );
  bool _loading = true;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final settings = await ref
          .read(masterDataRepositoryProvider)
          .fetchPushNotificationSettings();
      if (mounted) setState(() => _settings = settings);
    } catch (_) {
      if (mounted)
        AppToast.error(context, 'Pengaturan notifikasi gagal dimuat.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _save(PushNotificationSettingsData next) async {
    setState(() {
      _settings = next;
      _saving = true;
    });
    try {
      final saved = await ref
          .read(masterDataRepositoryProvider)
          .updatePushNotificationSettings(next);
      if (mounted) setState(() => _settings = saved);
    } catch (_) {
      if (mounted) {
        AppToast.error(context, 'Pengaturan notifikasi gagal disimpan.');
        await _load();
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    const deepGreen = Color(0xFF004B36);
    const green = Color(0xFF0D6B3A);
    const outline = Color(0xFFFFE8A3);

    return SwipeBackWrapper(
      fallbackRoute: '/settings',
      child: Scaffold(
        appBar: AppBar(
          automaticallyImplyLeading: false,
          leading: const AppTopBackButton(),
          title: const Text('Notifikasi Pesanan'),
        ),
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : ResponsiveContent(
                horizontalPadding: ResponsiveContent.horizontalPagePadding(
                  context,
                ),
                child: ListView(
                  padding: const EdgeInsets.only(top: 12, bottom: 28),
                  children: [
                    Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: deepGreen,
                        borderRadius: BorderRadius.circular(24),
                      ),
                      child: const Text(
                        'Atur pemberitahuan saat pesanan baru masuk atau perlu ditindaklanjuti. Pengaturan berlaku untuk cabang yang sedang aktif.',
                        style: TextStyle(color: Colors.white, height: 1.5),
                      ),
                    ),
                    const SizedBox(height: 16),
                    _switchTile(
                      title: 'Notifikasi push aktif',
                      subtitle:
                          'Aktifkan atau hentikan semua notifikasi operasional.',
                      value: _settings.enabled,
                      onChanged: (value) =>
                          _save(_settings.copyWith(enabled: value)),
                      green: green,
                      outline: outline,
                    ),
                    const SizedBox(height: 10),
                    _switchTile(
                      title: 'Pesanan baru untuk dapur',
                      subtitle:
                          'Kirim saat item pesanan masuk ke antrean dapur.',
                      value: _settings.kitchenNew,
                      onChanged: (value) =>
                          _save(_settings.copyWith(kitchenNew: value)),
                      green: green,
                      outline: outline,
                    ),
                    _switchTile(
                      title: 'Pesanan baru untuk bar',
                      subtitle: 'Kirim saat item pesanan masuk ke antrean bar.',
                      value: _settings.barNew,
                      onChanged: (value) =>
                          _save(_settings.copyWith(barNew: value)),
                      green: green,
                      outline: outline,
                    ),
                    _switchTile(
                      title: 'Pesanan siap untuk waiter',
                      subtitle:
                          'Kirim saat item selesai dibuat dan siap disajikan.',
                      value: _settings.waiterReady,
                      onChanged: (value) =>
                          _save(_settings.copyWith(waiterReady: value)),
                      green: green,
                      outline: outline,
                    ),
                    _switchTile(
                      title: 'Pesanan QR masuk',
                      subtitle:
                          'Kirim saat pelanggan mengirim pesanan dari QR.',
                      value: _settings.qrPending,
                      onChanged: (value) =>
                          _save(_settings.copyWith(qrPending: value)),
                      green: green,
                      outline: outline,
                    ),
                    _switchTile(
                      title: 'Tagihan perlu tindakan kasir',
                      subtitle:
                          'Kirim saat tagihan siap dibayar atau masih memiliki sisa pembayaran.',
                      value: _settings.cashierBill,
                      onChanged: (value) =>
                          _save(_settings.copyWith(cashierBill: value)),
                      green: green,
                      outline: outline,
                    ),
                    _switchTile(
                      title: 'Reminder operasional',
                      subtitle:
                          'Kirim pengingat reservasi dan katering/event yang segera dimulai sesuai jadwal reminder.',
                      value: _settings.operationalReminders,
                      onChanged: (value) => _save(
                        _settings.copyWith(operationalReminders: value),
                      ),
                      green: green,
                      outline: outline,
                    ),
                    if (_saving)
                      const Padding(
                        padding: EdgeInsets.only(top: 14),
                        child: LinearProgressIndicator(),
                      ),
                    const SizedBox(height: 14),
                    const Row(
                      children: [
                        Icon(
                          HeroiconsOutline.informationCircle,
                          size: 18,
                          color: deepGreen,
                        ),
                        SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Petugas menerima notifikasi sesuai akses dan perannya di cabang aktif.',
                            style: TextStyle(color: deepGreen, height: 1.4),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
      ),
    );
  }

  Widget _switchTile({
    required String title,
    required String subtitle,
    required bool value,
    required ValueChanged<bool> onChanged,
    required Color green,
    required Color outline,
  }) => Card(
    color: const Color(0xFFFFFCF1),
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(18),
      side: BorderSide(color: outline),
    ),
    child: SwitchListTile.adaptive(
      value: value,
      onChanged: _saving ? null : onChanged,
      activeColor: green,
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
      subtitle: Text(subtitle),
    ),
  );
}
