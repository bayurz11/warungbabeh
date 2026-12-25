import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:restopos_mobile/app/widgets/app_back_button.dart';
import 'package:restopos_mobile/app/widgets/app_toast.dart';
import 'package:restopos_mobile/app/widgets/responsive_content.dart';
import 'package:restopos_mobile/app/widgets/swipe_back_wrapper.dart';
import 'package:restopos_mobile/features/settings/data/master_data_repository.dart';

class TaxSettingsScreen extends ConsumerStatefulWidget {
  const TaxSettingsScreen({super.key});

  @override
  ConsumerState<TaxSettingsScreen> createState() => _TaxSettingsScreenState();
}

class _TaxSettingsScreenState extends ConsumerState<TaxSettingsScreen> {
  final _rateController = TextEditingController();
  bool _loading = true;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _rateController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final rate = await ref.read(masterDataRepositoryProvider).fetchTaxRatePercent();
      if (mounted) _rateController.text = rate.toStringAsFixed(2).replaceFirst(RegExp(r'\.00$'), '');
    } catch (_) {
      if (mounted) AppToast.error(context, 'Pengaturan pajak belum dapat dimuat.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _save() async {
    final rate = double.tryParse(_rateController.text.trim().replaceAll(',', '.'));
    if (rate == null || rate < 0 || rate > 100) {
      AppToast.error(context, 'Masukkan tarif pajak antara 0 dan 100%.');
      return;
    }
    setState(() => _saving = true);
    try {
      final saved = await ref.read(masterDataRepositoryProvider).updateTaxRatePercent(rate);
      if (!mounted) return;
      _rateController.text = saved.toStringAsFixed(2).replaceFirst(RegExp(r'\.00$'), '');
      AppToast.success(context, 'Tarif pajak berhasil disimpan untuk tagihan baru.');
    } catch (_) {
      if (mounted) AppToast.error(context, 'Tarif pajak gagal disimpan.');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return SwipeBackWrapper(
      fallbackRoute: '/settings',
      child: Scaffold(
        appBar: AppBar(
          automaticallyImplyLeading: false,
          leading: AppTopBackButton(fallbackRoute: '/settings'),
          title: const Text('Pengaturan Pajak'),
        ),
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : ListView(
                padding: EdgeInsets.symmetric(
                  horizontal: ResponsiveContent.horizontalPagePadding(context),
                  vertical: 20,
                ),
                children: [
                  const Text('Tarif pajak berlaku untuk semua pesanan pada cabang aktif. Tagihan yang sudah dibuat tetap memakai tarif saat tagihan dibuka.'),
                  const SizedBox(height: 20),
                  TextField(
                    controller: _rateController,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(
                      labelText: 'Tarif pajak',
                      suffixText: '%',
                      border: OutlineInputBorder(),
                      helperText: 'Isi 0 untuk menonaktifkan pajak.',
                    ),
                  ),
                  const SizedBox(height: 16),
                  FilledButton.icon(
                    onPressed: _saving ? null : _save,
                    icon: _saving
                        ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                        : const Icon(Icons.save_outlined),
                    label: const Text('Simpan Pengaturan'),
                  ),
                ],
              ),
      ),
    );
  }
}
