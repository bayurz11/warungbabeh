import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:heroicons_flutter/heroicons_flutter.dart';
import 'package:restopos_mobile/app/widgets/app_back_button.dart';
import 'package:restopos_mobile/app/widgets/app_toast.dart';
import 'package:restopos_mobile/app/widgets/responsive_content.dart';
import 'package:restopos_mobile/app/widgets/swipe_back_wrapper.dart';
import 'package:restopos_mobile/app/utils/indonesian_number.dart';
import 'package:restopos_mobile/features/settings/data/master_data_repository.dart';
import 'package:restopos_mobile/features/settings/presentation/master_data_shared.dart';

class MasterDataShoppingNotesScreen extends ConsumerStatefulWidget {
  const MasterDataShoppingNotesScreen({super.key});

  @override
  ConsumerState<MasterDataShoppingNotesScreen> createState() =>
      _MasterDataShoppingNotesScreenState();
}

class _MasterDataShoppingNotesScreenState
    extends ConsumerState<MasterDataShoppingNotesScreen> {
  late Future<List<ShoppingNoteItem>> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<List<ShoppingNoteItem>> _load() {
    return ref.read(masterDataRepositoryProvider).fetchShoppingNotes();
  }

  void _refresh() {
    setState(() {
      _future = _load();
    });
  }

  @override
  Widget build(BuildContext context) {
    final horizontalPadding = ResponsiveContent.horizontalPagePadding(context);

    return SwipeBackWrapper(
      fallbackRoute: '/settings/master-data',
      child: Scaffold(
        appBar: AppBar(
          automaticallyImplyLeading: false,
          leading: const AppTopBackButton(
            fallbackRoute: '/settings/master-data',
          ),
          title: const Text('Catatan Belanja'),
          actions: [
            IconButton(
              tooltip: 'Ambil dari stok menipis',
              onPressed: _syncLowStock,
              icon: const Icon(HeroiconsOutline.arrowPath),
            ),
          ],
        ),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: _showManualForm,
          icon: const Icon(HeroiconsOutline.plus),
          label: const Text('Tambah Catatan'),
        ),
        body: FutureBuilder<List<ShoppingNoteItem>>(
          future: _future,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snapshot.hasError) {
              return MasterDataErrorState(
                message: snapshot.error.toString(),
                onRetry: _refresh,
              );
            }

            final items = snapshot.data ?? const <ShoppingNoteItem>[];
            final openItems = items.where((item) => item.isOpen).toList();
            final doneItems = items.where((item) => !item.isOpen).toList();

            return RefreshIndicator(
              onRefresh: () async => _refresh(),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(0, 8, 0, 120),
                children: [
                  ResponsiveContent(
                    horizontalPadding: horizontalPadding,
                    child: _ShoppingOverviewCard(
                      title: 'Daftar Belanja Operasional',
                      subtitle:
                          'Catat kebutuhan belanja manual atau tarik otomatis dari stok yang menipis dan habis.',
                      openCount: openItems.length,
                      boughtCount: doneItems
                          .where((item) => item.isBought)
                          .length,
                      cancelledCount: doneItems
                          .where((item) => item.status == 'CANCELLED')
                          .length,
                      onSync: _syncLowStock,
                    ),
                  ),
                  const SizedBox(height: 18),
                  ResponsiveContent(
                    horizontalPadding: horizontalPadding,
                    child: items.isEmpty
                        ? const MasterDataEmptyState(
                            message: 'Belum ada catatan belanja.',
                          )
                        : Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _NotesSection(
                                title: 'Belanja Aktif',
                                subtitle:
                                    'Barang yang masih perlu dibeli atau diperiksa.',
                                emptyMessage:
                                    'Tidak ada belanja aktif saat ini.',
                                items: openItems,
                                cardBuilder: (item) => _ShoppingNoteCard(
                                  item: item,
                                  onMarkBought: () =>
                                      _updateStatus(item, 'BOUGHT'),
                                  onCancel: () =>
                                      _updateStatus(item, 'CANCELLED'),
                                  onDelete: () => _delete(item),
                                ),
                              ),
                              const SizedBox(height: 22),
                              _NotesSection(
                                title: 'Riwayat Belanja',
                                subtitle:
                                    'Barang yang sudah dibeli atau dibatalkan.',
                                emptyMessage: 'Belum ada riwayat belanja.',
                                items: doneItems,
                                cardBuilder: (item) => _ShoppingNoteCard(
                                  item: item,
                                  onMarkBought: null,
                                  onCancel: item.status == 'CANCELLED'
                                      ? null
                                      : () => _updateStatus(item, 'CANCELLED'),
                                  onDelete: () => _delete(item),
                                ),
                              ),
                            ],
                          ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Future<void> _syncLowStock() async {
    try {
      await ref
          .read(masterDataRepositoryProvider)
          .syncShoppingNotesFromLowStock();
      if (!mounted) return;
      AppToast.success(
        context,
        'Catatan belanja dari stok menipis berhasil diperbarui.',
      );
      _refresh();
    } on DioException catch (error) {
      if (!mounted) return;
      AppToast.error(
        context,
        error.response?.data?['message']?.toString() ??
            error.message ??
            'Daftar belanja belum bisa diperbarui.',
      );
    }
  }

  Future<void> _showManualForm() async {
    final parentContext = context;
    final formKey = GlobalKey<FormState>();
    final nameController = TextEditingController();
    final unitController = TextEditingController();
    final qtyController = TextEditingController();
    final priceController = TextEditingController();
    final notesController = TextEditingController();
    var submitting = false;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return Padding(
              padding: EdgeInsets.only(
                bottom: MediaQuery.of(context).viewInsets.bottom,
              ),
              child: Container(
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
                decoration: const BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
                ),
                child: SafeArea(
                  top: false,
                  child: Form(
                    key: formKey,
                    child: SingleChildScrollView(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Tambah Catatan Belanja',
                            style: Theme.of(context).textTheme.titleLarge
                                ?.copyWith(fontWeight: FontWeight.w800),
                          ),
                          const SizedBox(height: 16),
                          TextFormField(
                            controller: nameController,
                            decoration: const InputDecoration(
                              labelText: 'Nama Barang',
                            ),
                            validator: (value) =>
                                value == null || value.trim().isEmpty
                                ? 'Nama barang wajib diisi.'
                                : null,
                          ),
                          const SizedBox(height: 12),
                          TextFormField(
                            controller: unitController,
                            decoration: const InputDecoration(
                              labelText: 'Satuan',
                            ),
                          ),
                          const SizedBox(height: 12),
                          TextFormField(
                            controller: qtyController,
                            decoration: const InputDecoration(
                              labelText: 'Jumlah Dibeli',
                            ),
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            inputFormatters: [
                              IndonesianNumberInputFormatter(
                                allowDecimal: true,
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          TextFormField(
                            controller: priceController,
                            decoration: const InputDecoration(
                              labelText: 'Estimasi Harga per Unit',
                            ),
                            keyboardType: TextInputType.number,
                            inputFormatters: [IndonesianNumberInputFormatter()],
                          ),
                          const SizedBox(height: 12),
                          TextFormField(
                            controller: notesController,
                            decoration: const InputDecoration(
                              labelText: 'Catatan',
                            ),
                            minLines: 2,
                            maxLines: 3,
                          ),
                          const SizedBox(height: 16),
                          SizedBox(
                            width: double.infinity,
                            child: FilledButton(
                              onPressed: submitting
                                  ? null
                                  : () async {
                                      if (!formKey.currentState!.validate()) {
                                        return;
                                      }
                                      setModalState(() => submitting = true);
                                      try {
                                        await ref
                                            .read(masterDataRepositoryProvider)
                                            .createShoppingNote(
                                              itemName: nameController.text
                                                  .trim(),
                                              itemUnit: unitController.text
                                                  .trim(),
                                              requestedQty:
                                                  parseIndonesianNumber(
                                                        qtyController.text,
                                                      ) >
                                                      0
                                                  ? parseIndonesianNumber(
                                                      qtyController.text,
                                                    )
                                                  : null,
                                              estimatedUnitPrice:
                                                  parseIndonesianNumber(
                                                        priceController.text,
                                                      ) >
                                                      0
                                                  ? parseIndonesianNumber(
                                                      priceController.text,
                                                    )
                                                  : null,
                                              notes: notesController.text
                                                  .trim(),
                                            );
                                        if (!sheetContext.mounted ||
                                            !parentContext.mounted) {
                                          return;
                                        }
                                        Navigator.of(sheetContext).pop();
                                        AppToast.success(
                                          parentContext,
                                          'Catatan belanja berhasil ditambahkan.',
                                        );
                                        _refresh();
                                      } on DioException catch (error) {
                                        if (!parentContext.mounted) return;
                                        AppToast.error(
                                          parentContext,
                                          error.response?.data?['message']
                                                  ?.toString() ??
                                              error.message ??
                                              'Gagal menambahkan catatan belanja.',
                                        );
                                      } finally {
                                        if (mounted) {
                                          setModalState(
                                            () => submitting = false,
                                          );
                                        }
                                      }
                                    },
                              child: Text(
                                submitting ? 'Menyimpan...' : 'Simpan Catatan',
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _updateStatus(ShoppingNoteItem item, String status) async {
    try {
      await ref
          .read(masterDataRepositoryProvider)
          .updateShoppingNote(id: item.id, status: status);
      if (!mounted) return;
      AppToast.success(
        context,
        status == 'BOUGHT'
            ? 'Catatan belanja ditandai sudah dibeli.'
            : 'Catatan belanja dibatalkan.',
      );
      _refresh();
    } on DioException catch (error) {
      if (!mounted) return;
      AppToast.error(
        context,
        error.response?.data?['message']?.toString() ??
            error.message ??
            'Gagal memperbarui catatan belanja.',
      );
    }
  }

  Future<void> _delete(ShoppingNoteItem item) async {
    try {
      await ref.read(masterDataRepositoryProvider).deleteShoppingNote(item.id);
      if (!mounted) return;
      AppToast.success(context, 'Catatan belanja berhasil dihapus.');
      _refresh();
    } on DioException catch (error) {
      if (!mounted) return;
      AppToast.error(
        context,
        error.response?.data?['message']?.toString() ??
            error.message ??
            'Gagal menghapus catatan belanja.',
      );
    }
  }
}

class _ShoppingOverviewCard extends StatelessWidget {
  const _ShoppingOverviewCard({
    required this.title,
    required this.subtitle,
    required this.openCount,
    required this.boughtCount,
    required this.cancelledCount,
    required this.onSync,
  });

  final String title;
  final String subtitle;
  final int openCount;
  final int boughtCount;
  final int cancelledCount;
  final VoidCallback onSync;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF0D6B3A), Color(0xFF004B36)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(28),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF004B36).withValues(alpha: 0.14),
            blurRadius: 24,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final compact = constraints.maxWidth < 720;
          final summary = Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              _OverviewMetric(
                icon: HeroiconsOutline.shoppingCart,
                label: 'Perlu dibeli',
                value: '$openCount',
                color: const Color(0xFFFFD23C),
              ),
              _OverviewMetric(
                icon: HeroiconsOutline.checkCircle,
                label: 'Selesai',
                value: '$boughtCount',
                color: const Color(0xFFD8F3E3),
              ),
              _OverviewMetric(
                icon: HeroiconsOutline.xCircle,
                label: 'Dibatalkan',
                value: '$cancelledCount',
                color: const Color(0xFFFFDDD8),
              ),
            ],
          );

          final heading = Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  color: Colors.white,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                subtitle,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: const Color(0xFFFFF6D8),
                  height: 1.45,
                ),
              ),
            ],
          );

          if (compact) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                heading,
                const SizedBox(height: 18),
                summary,
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: onSync,
                    icon: const Icon(HeroiconsOutline.arrowPath),
                    label: const Text('Ambil dari stok menipis'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.white,
                      side: const BorderSide(color: Color(0xFFFFD23C)),
                    ),
                  ),
                ),
              ],
            );
          }

          return Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [heading, const SizedBox(height: 18), summary],
                ),
              ),
              const SizedBox(width: 20),
              OutlinedButton.icon(
                onPressed: onSync,
                icon: const Icon(HeroiconsOutline.arrowPath),
                label: const Text('Ambil dari stok menipis'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.white,
                  side: const BorderSide(color: Color(0xFFFFD23C)),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _OverviewMetric extends StatelessWidget {
  const _OverviewMetric({
    required this.icon,
    required this.label,
    required this.value,
    required this.color,
  });

  final IconData icon;
  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 18, color: color),
          const SizedBox(width: 8),
          Text(
            '$value $label',
            style: Theme.of(context).textTheme.labelLarge?.copyWith(
              color: Colors.white,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _NotesSection extends StatelessWidget {
  const _NotesSection({
    required this.title,
    required this.subtitle,
    required this.emptyMessage,
    required this.items,
    required this.cardBuilder,
  });

  final String title;
  final String subtitle;
  final String emptyMessage;
  final List<ShoppingNoteItem> items;
  final Widget Function(ShoppingNoteItem item) cardBuilder;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: const Color(0xFFFFE8A3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: const Color(0xFF004B36),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      subtitle,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: const Color(0xFF6E776C),
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 11,
                  vertical: 7,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFFF0F6F2),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '${items.length} item',
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    color: const Color(0xFF004B36),
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (items.isEmpty)
            MasterDataEmptyState(message: emptyMessage)
          else
            LayoutBuilder(
              builder: (context, constraints) {
                final columns = constraints.maxWidth >= 1180
                    ? 3
                    : constraints.maxWidth >= 720
                    ? 2
                    : 1;
                final cardWidth = columns == 1
                    ? constraints.maxWidth
                    : (constraints.maxWidth - (14 * (columns - 1))) / columns;

                return Wrap(
                  spacing: 14,
                  runSpacing: 14,
                  children: items
                      .map(
                        (item) => SizedBox(
                          width: cardWidth,
                          child: cardBuilder(item),
                        ),
                      )
                      .toList(),
                );
              },
            ),
        ],
      ),
    );
  }
}

class _ShoppingNoteCard extends StatelessWidget {
  const _ShoppingNoteCard({
    required this.item,
    required this.onDelete,
    required this.onMarkBought,
    required this.onCancel,
  });

  final ShoppingNoteItem item;
  final VoidCallback onDelete;
  final VoidCallback? onMarkBought;
  final VoidCallback? onCancel;

  @override
  Widget build(BuildContext context) {
    final statusColor = item.isOpen
        ? const Color(0xFFE3B51C)
        : item.isBought
        ? const Color(0xFF0D6B3A)
        : const Color(0xFFA94438);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: const Color(0xFFFFE8A3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  item.itemName,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    color: const Color(0xFF004B36),
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: statusColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  item.status == 'OPEN'
                      ? 'Belum dibeli'
                      : item.status == 'BOUGHT'
                      ? 'Sudah dibeli'
                      : 'Dibatalkan',
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    color: statusColor,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (item.ingredientCode != null)
                _pill(context, item.ingredientCode!, const Color(0xFF004B36)),
              _pill(
                context,
                item.source == 'AUTO' ? 'Dari stok' : 'Manual',
                const Color(0xFF0D6B3A),
              ),
              if (item.itemUnit != null && item.itemUnit!.trim().isNotEmpty)
                _pill(context, item.itemUnit!, const Color(0xFF6E776C)),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 14,
            runSpacing: 10,
            children: [
              if (item.requestedQty != null)
                _kv(
                  context,
                  'Jumlah',
                  '${formatIndonesianNumber(item.requestedQty!, decimalDigits: 2)} ${item.itemUnit ?? ''}'
                      .trim(),
                ),
              if (item.currentStock != null)
                _kv(
                  context,
                  'Stok saat ini',
                  '${formatIndonesianNumber(item.currentStock!, decimalDigits: 2)} ${item.itemUnit ?? ''}'
                      .trim(),
                ),
              if (item.minimumStock != null)
                _kv(
                  context,
                  'Batas minimum',
                  '${formatIndonesianNumber(item.minimumStock!, decimalDigits: 2)} ${item.itemUnit ?? ''}'
                      .trim(),
                ),
              if (item.estimatedUnitPrice != null)
                _kv(
                  context,
                  'Estimasi harga',
                  formatRupiah(item.estimatedUnitPrice!),
                ),
            ],
          ),
          if (item.notes != null && item.notes!.trim().isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(
              item.notes!,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: const Color(0xFF6E776C),
                height: 1.45,
              ),
            ),
          ],
          const SizedBox(height: 14),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              if (onMarkBought != null)
                FilledButton.icon(
                  onPressed: onMarkBought,
                  icon: const Icon(HeroiconsOutline.check, size: 18),
                  label: const Text('Sudah Dibeli'),
                ),
              if (onCancel != null)
                OutlinedButton.icon(
                  onPressed: onCancel,
                  icon: const Icon(HeroiconsOutline.xMark, size: 18),
                  label: const Text('Batalkan'),
                ),
              OutlinedButton.icon(
                onPressed: onDelete,
                icon: const Icon(HeroiconsOutline.trash, size: 18),
                label: const Text('Hapus'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFFA94438),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _pill(BuildContext context, String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        text,
        style: Theme.of(context).textTheme.labelMedium?.copyWith(
          color: color,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  Widget _kv(BuildContext context, String label, String value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: Theme.of(
            context,
          ).textTheme.labelMedium?.copyWith(color: const Color(0xFF6E776C)),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
            color: const Color(0xFF004B36),
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }
}
