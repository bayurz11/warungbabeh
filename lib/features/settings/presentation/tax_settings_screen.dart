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
  static const _defaultReceiptTaxNote =
      'Pajak atas transaksi ini ditanggung dan disetorkan oleh restoran sesuai ketentuan yang berlaku.';
  String _receiptTaxNote = _defaultReceiptTaxNote;
  bool _receiptTaxNoteEnabled = true;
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
      final settings = await ref
          .read(masterDataRepositoryProvider)
          .fetchTaxSettings();
      if (mounted) {
        setState(() {
          _rateController.text = _formatRate(settings.rate);
          _receiptTaxNote = settings.receiptTaxNote;
          _receiptTaxNoteEnabled = settings.receiptTaxNoteEnabled;
        });
      }
    } catch (_) {
      if (mounted) {
        AppToast.error(context, 'Pengaturan pajak belum dapat dimuat.');
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _save() async {
    final rate = double.tryParse(
      _rateController.text.trim().replaceAll(',', '.'),
    );
    if (rate == null || rate < 0 || rate > 100) {
      AppToast.error(context, 'Masukkan tarif pajak antara 0 dan 100%.');
      return;
    }
    setState(() => _saving = true);
    try {
      final saved = await ref
          .read(masterDataRepositoryProvider)
          .updateTaxSettings(
            rate: rate,
            receiptTaxNote: _receiptTaxNote,
            receiptTaxNoteEnabled: _receiptTaxNoteEnabled,
          );
      if (!mounted) return;
      setState(() {
        _rateController.text = _formatRate(saved.rate);
        _receiptTaxNote = saved.receiptTaxNote;
        _receiptTaxNoteEnabled = saved.receiptTaxNoteEnabled;
      });
      AppToast.success(
        context,
        'Pengaturan pajak dan struk berhasil disimpan.',
      );
    } catch (_) {
      if (mounted) AppToast.error(context, 'Tarif pajak gagal disimpan.');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  String _formatRate(double value) => value
      .toStringAsFixed(2)
      .replaceFirst(RegExp(r'0+$'), '')
      .replaceFirst(RegExp(r'\.$'), '')
      .replaceAll('.', ',');

  Future<void> _editReceiptTaxNote() async {
    final controller = TextEditingController(text: _receiptTaxNote);
    final updatedText = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Edit keterangan pajak struk'),
        content: TextField(
          controller: controller,
          autofocus: true,
          minLines: 3,
          maxLines: 6,
          maxLength: 500,
          decoration: const InputDecoration(
            labelText: 'Keterangan pada struk',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () =>
                Navigator.pop(dialogContext, controller.text.trim()),
            child: const Text('Simpan Teks'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (updatedText != null && mounted) {
      setState(() => _receiptTaxNote = updatedText);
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
                  const Text(
                    'Tarif pajak berlaku untuk semua tagihan baru pada cabang aktif. Tagihan yang sudah dibuat tetap memakai tarif saat tagihan dibuka.',
                  ),
                  const SizedBox(height: 20),
                  TextField(
                    controller: _rateController,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: const InputDecoration(
                      labelText: 'Tarif pajak',
                      suffixText: ' %',
                      border: OutlineInputBorder(),
                      helperText:
                          'Isi 0 untuk menonaktifkan pajak. Contoh: 10 %.',
                    ),
                  ),
                  const SizedBox(height: 16),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Keterangan pajak pada struk',
                            style: Theme.of(context).textTheme.titleMedium
                                ?.copyWith(fontWeight: FontWeight.w700),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            _receiptTaxNote.isEmpty
                                ? 'Belum ada teks keterangan.'
                                : _receiptTaxNote,
                          ),
                          const SizedBox(height: 8),
                          OutlinedButton.icon(
                            onPressed: _saving ? null : _editReceiptTaxNote,
                            icon: const Icon(Icons.edit_outlined),
                            label: const Text('Edit Teks'),
                          ),
                          SwitchListTile.adaptive(
                            contentPadding: EdgeInsets.zero,
                            title: const Text('Tampilkan di struk'),
                            subtitle: Text(
                              _receiptTaxNoteEnabled
                                  ? 'Keterangan pajak dicetak pada struk pembayaran.'
                                  : 'Keterangan pajak disembunyikan dari struk.',
                            ),
                            value: _receiptTaxNoteEnabled,
                            onChanged: _saving
                                ? null
                                : (value) => setState(
                                    () => _receiptTaxNoteEnabled = value,
                                  ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  FilledButton.icon(
                    onPressed: _saving ? null : _save,
                    icon: _saving
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.save_outlined),
                    label: const Text('Simpan Pengaturan'),
                  ),
                ],
              ),
      ),
    );
  }
}
