import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:heroicons_flutter/heroicons_flutter.dart';
import 'package:restopos_mobile/app/debug/app_logger.dart';
import 'package:restopos_mobile/app/widgets/app_back_button.dart';
import 'package:restopos_mobile/app/widgets/app_toast.dart';
import 'package:restopos_mobile/app/widgets/responsive_content.dart';
import 'package:restopos_mobile/app/widgets/swipe_back_wrapper.dart';
import 'package:restopos_mobile/app/utils/indonesian_number.dart';
import 'package:restopos_mobile/features/settings/data/master_data_repository.dart';
import 'package:restopos_mobile/features/settings/presentation/master_data_shared.dart';

class MasterDataIngredientsScreen extends ConsumerStatefulWidget {
  const MasterDataIngredientsScreen({super.key});

  @override
  ConsumerState<MasterDataIngredientsScreen> createState() =>
      _MasterDataIngredientsScreenState();
}

class _MasterDataIngredientsScreenState
    extends ConsumerState<MasterDataIngredientsScreen> {
  static const _adjustmentTypeLabels = <String, String>{
    'RESTOCK': 'Belanja masuk',
    'OPNAME_ADD': 'Opname lebih',
    'OPNAME_SUBTRACT': 'Opname kurang',
    'DAMAGED': 'Barang rusak',
    'LOST': 'Barang hilang',
    'MANUAL_ADD': 'Tambah manual',
    'MANUAL_SUBTRACT': 'Kurangi manual',
  };

  late Future<List<ManageIngredientItem>> _future;
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  String _stockFilter = 'ALL';

  @override
  void initState() {
    super.initState();
    AppLogger.log('STOK_BARANG', 'screen init');
    _future = _load();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<List<ManageIngredientItem>> _load() {
    AppLogger.log('STOK_BARANG', 'load requested');
    return ref
        .read(masterDataRepositoryProvider)
        .fetchIngredients()
        .then((items) {
          AppLogger.log('STOK_BARANG', 'load success | items=${items.length}');
          return items;
        })
        .catchError((error, stackTrace) {
          AppLogger.logError(
            'STOK_BARANG',
            error,
            stackTrace: stackTrace,
            message: 'load failed',
          );
          throw error;
        });
  }

  void _refresh() {
    AppLogger.log('STOK_BARANG', 'refresh requested');
    setState(() {
      _future = _load();
    });
  }

  Future<void> _openShoppingNotes() async {
    await context.push('/settings/master-data/shopping-notes');
    if (mounted) {
      _refresh();
    }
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
          title: const Text('Stok Barang'),
          actions: [
            IconButton(
              tooltip: 'Catatan Belanja',
              onPressed: _openShoppingNotes,
              icon: const Icon(HeroiconsOutline.clipboardDocumentList),
            ),
          ],
        ),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: () => _showForm(),
          icon: const Icon(HeroiconsOutline.plus),
          label: const Text('Tambah Barang'),
        ),
        body: FutureBuilder<List<ManageIngredientItem>>(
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

            final items = snapshot.data ?? const <ManageIngredientItem>[];
            final filteredItems = items.where((item) {
              final keyword = _searchQuery.toLowerCase();
              final matchesSearch =
                  keyword.isEmpty ||
                  item.name.toLowerCase().contains(keyword) ||
                  item.unit.toLowerCase().contains(keyword) ||
                  (item.notes?.toLowerCase().contains(keyword) ?? false);

              if (!matchesSearch) {
                return false;
              }

              return switch (_stockFilter) {
                'EMPTY' => item.currentStock <= 0,
                'LOW' => item.isLowStock,
                'ACTIVE' => item.isActive,
                'INACTIVE' => !item.isActive,
                _ => true,
              };
            }).toList();
            final totalItems = items.length;
            final lowStockItems = items.where((item) => item.isLowStock).length;
            final outOfStockItems = items
                .where((item) => item.currentStock <= 0)
                .length;
            final totalInventoryValue = items.fold<double>(
              0,
              (sum, item) => sum + (item.currentStock * item.purchasePrice),
            );
            return RefreshIndicator(
              onRefresh: () async => _refresh(),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(0, 8, 0, 120),
                children: [
                  ResponsiveContent(
                    horizontalPadding: horizontalPadding,
                    child: const MasterDataHeaderCard(
                      title: 'Kelola Stok Barang',
                      subtitle:
                          'Catat barang belanja, stok tersedia, harga modal, dan batas minimum.',
                    ),
                  ),
                  const SizedBox(height: 18),
                  ResponsiveContent(
                    horizontalPadding: horizontalPadding,
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        final stockSection = _StockSectionCard(
                          totalItems: totalItems,
                          lowStockItems: lowStockItems,
                          outOfStockItems: outOfStockItems,
                          totalInventoryValue: totalInventoryValue,
                          filteredCount: filteredItems.length,
                          onAddItem: () => _showForm(),
                          tools: _StockFilterToolbar(
                            searchController: _searchController,
                            stockFilter: _stockFilter,
                            onSearchChanged: (value) {
                              setState(() {
                                _searchQuery = value.trim();
                              });
                            },
                            onFilterChanged: (value) {
                              setState(() {
                                _stockFilter = value;
                              });
                            },
                            onReset: () {
                              setState(() {
                                _searchController.clear();
                                _searchQuery = '';
                                _stockFilter = 'ALL';
                              });
                            },
                          ),
                          child: filteredItems.isEmpty
                              ? _InventoryEmptyState(onAddItem: _showForm)
                              : LayoutBuilder(
                                  builder: (context, constraints) {
                                    final width = constraints.maxWidth;
                                    final crossAxisCount = width >= 1180
                                        ? 3
                                        : width >= 760
                                        ? 2
                                        : 1;
                                    final mainAxisExtent = width >= 1180
                                        ? 320.0
                                        : width >= 760
                                        ? 320.0
                                        : 1.0;

                                    if (crossAxisCount == 1) {
                                      return Column(
                                        children: [
                                          for (
                                            var index = 0;
                                            index < filteredItems.length;
                                            index++
                                          ) ...[
                                            _IngredientCard(
                                              item: filteredItems[index],
                                              onEdit: () => _showForm(
                                                item: filteredItems[index],
                                              ),
                                              onAdjustStock: () =>
                                                  _showAdjustStockForm(
                                                    filteredItems[index],
                                                  ),
                                              onViewHistory: () =>
                                                  _showStockHistory(
                                                    filteredItems[index],
                                                  ),
                                              onDelete: () =>
                                                  _delete(filteredItems[index]),
                                            ),
                                            if (index !=
                                                filteredItems.length - 1)
                                              const SizedBox(height: 14),
                                          ],
                                        ],
                                      );
                                    }

                                    return GridView.builder(
                                      shrinkWrap: true,
                                      physics:
                                          const NeverScrollableScrollPhysics(),
                                      itemCount: filteredItems.length,
                                      gridDelegate:
                                          SliverGridDelegateWithFixedCrossAxisCount(
                                            crossAxisCount: crossAxisCount,
                                            crossAxisSpacing: 14,
                                            mainAxisSpacing: 14,
                                            mainAxisExtent: mainAxisExtent,
                                          ),
                                      itemBuilder: (context, index) {
                                        final item = filteredItems[index];
                                        return _IngredientCard(
                                          item: item,
                                          onEdit: () => _showForm(item: item),
                                          onAdjustStock: () =>
                                              _showAdjustStockForm(item),
                                          onViewHistory: () =>
                                              _showStockHistory(item),
                                          onDelete: () => _delete(item),
                                        );
                                      },
                                    );
                                  },
                                ),
                        );

                        return stockSection;
                      },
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

  Future<void> _showForm({ManageIngredientItem? item}) async {
    final parentContext = context;
    final formKey = GlobalKey<FormState>();
    final nameController = TextEditingController(text: item?.name ?? '');
    final unitController = TextEditingController(text: item?.unit ?? '');
    final currentStockController = TextEditingController(
      text: item == null
          ? ''
          : formatIndonesianNumber(item.currentStock, decimalDigits: 2),
    );
    final minimumStockController = TextEditingController(
      text: item == null
          ? ''
          : formatIndonesianNumber(item.minimumStock, decimalDigits: 2),
    );
    final purchasePriceController = TextEditingController(
      text: item == null ? '' : formatIndonesianNumber(item.purchasePrice),
    );
    final notesController = TextEditingController(text: item?.notes ?? '');
    var isActive = item?.isActive ?? true;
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
                            item == null
                                ? 'Tambah Stok Barang'
                                : 'Ubah Stok Barang',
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
                                (value == null || value.trim().isEmpty)
                                ? 'Nama barang wajib diisi.'
                                : null,
                          ),
                          const SizedBox(height: 12),
                          TextFormField(
                            controller: unitController,
                            decoration: const InputDecoration(
                              labelText: 'Satuan',
                            ),
                            validator: (value) =>
                                (value == null || value.trim().isEmpty)
                                ? 'Satuan wajib diisi.'
                                : null,
                          ),
                          if (item == null) ...[
                            const SizedBox(height: 12),
                            TextFormField(
                              controller: currentStockController,
                              decoration: const InputDecoration(
                                labelText: 'Stok Awal',
                              ),
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                              inputFormatters: [
                                IndonesianNumberInputFormatter(
                                  allowDecimal: true,
                                ),
                              ],
                              validator: (value) =>
                                  parseIndonesianNumber(value) <= 0
                                  ? 'Stok awal harus angka.'
                                  : null,
                            ),
                          ],
                          const SizedBox(height: 12),
                          TextFormField(
                            controller: minimumStockController,
                            decoration: const InputDecoration(
                              labelText: 'Batas Minimum',
                            ),
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            inputFormatters: [
                              IndonesianNumberInputFormatter(
                                allowDecimal: true,
                              ),
                            ],
                            validator: (value) =>
                                parseIndonesianNumber(value) <= 0
                                ? 'Batas minimum harus angka.'
                                : null,
                          ),
                          const SizedBox(height: 12),
                          TextFormField(
                            controller: purchasePriceController,
                            decoration: const InputDecoration(
                              labelText: 'Harga Modal per Unit',
                            ),
                            keyboardType: TextInputType.number,
                            inputFormatters: [IndonesianNumberInputFormatter()],
                            validator: (value) =>
                                parseIndonesianNumber(value) < 0
                                ? 'Harga modal harus angka.'
                                : null,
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
                          SwitchListTile.adaptive(
                            value: isActive,
                            onChanged: (value) =>
                                setModalState(() => isActive = value),
                            contentPadding: EdgeInsets.zero,
                            title: const Text('Barang aktif'),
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
                                        final repo = ref.read(
                                          masterDataRepositoryProvider,
                                        );
                                        if (item == null) {
                                          await repo.createIngredient(
                                            name: nameController.text.trim(),
                                            unit: unitController.text.trim(),
                                            currentStock: parseIndonesianNumber(
                                              currentStockController.text,
                                            ),
                                            minimumStock: parseIndonesianNumber(
                                              minimumStockController.text,
                                            ),
                                            purchasePrice:
                                                parseIndonesianNumber(
                                                  purchasePriceController.text,
                                                ),
                                            notes: notesController.text.trim(),
                                            isActive: isActive,
                                          );
                                        } else {
                                          await repo.updateIngredient(
                                            id: item.id,
                                            name: nameController.text.trim(),
                                            unit: unitController.text.trim(),
                                            minimumStock: parseIndonesianNumber(
                                              minimumStockController.text,
                                            ),
                                            purchasePrice:
                                                parseIndonesianNumber(
                                                  purchasePriceController.text,
                                                ),
                                            notes: notesController.text.trim(),
                                            isActive: isActive,
                                          );
                                        }

                                        if (!mounted ||
                                            !parentContext.mounted ||
                                            !sheetContext.mounted) {
                                          return;
                                        }

                                        Navigator.of(sheetContext).pop();
                                        AppToast.success(
                                          parentContext,
                                          item == null
                                              ? 'Stok barang berhasil ditambahkan.'
                                              : 'Stok barang berhasil diperbarui.',
                                        );
                                        _refresh();
                                      } on DioException catch (error) {
                                        if (!mounted ||
                                            !parentContext.mounted) {
                                          return;
                                        }
                                        AppToast.error(
                                          parentContext,
                                          masterDataDioMessage(
                                            error,
                                            'Gagal menyimpan stok barang.',
                                          ),
                                        );
                                      } finally {
                                        setModalState(() => submitting = false);
                                      }
                                    },
                              child: Text(
                                item == null
                                    ? 'Simpan Stok Barang'
                                    : 'Simpan Perubahan',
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

  Future<void> _showAdjustStockForm(ManageIngredientItem item) async {
    final parentContext = context;
    final formKey = GlobalKey<FormState>();
    final qtyController = TextEditingController();
    final reasonController = TextEditingController();
    final unitCostController = TextEditingController(
      text: item.lastPurchasePrice > 0
          ? formatIndonesianNumber(item.lastPurchasePrice)
          : formatIndonesianNumber(item.purchasePrice),
    );
    var adjustmentType = 'RESTOCK';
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
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'Penyesuaian Stok',
                            style: Theme.of(context).textTheme.titleLarge
                                ?.copyWith(fontWeight: FontWeight.w800),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            '${item.name} • stok saat ini ${formatIndonesianNumber(item.currentStock, decimalDigits: 2)} ${item.unit}',
                            style: Theme.of(context).textTheme.bodyMedium,
                          ),
                          const SizedBox(height: 16),
                          DropdownButtonFormField<String>(
                            initialValue: adjustmentType,
                            decoration: const InputDecoration(
                              labelText: 'Jenis Penyesuaian',
                            ),
                            items: _adjustmentTypeLabels.entries
                                .map(
                                  (entry) => DropdownMenuItem(
                                    value: entry.key,
                                    child: Text(entry.value),
                                  ),
                                )
                                .toList(),
                            onChanged: (value) {
                              if (value == null) return;
                              setModalState(() => adjustmentType = value);
                            },
                          ),
                          const SizedBox(height: 12),
                          TextFormField(
                            controller: qtyController,
                            decoration: InputDecoration(
                              labelText: _isPositiveAdjustment(adjustmentType)
                                  ? 'Jumlah masuk'
                                  : 'Jumlah keluar',
                            ),
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            inputFormatters: [
                              IndonesianNumberInputFormatter(
                                allowDecimal: true,
                              ),
                            ],
                            validator: (value) {
                              final qty = parseIndonesianNumber(value);
                              if (qty <= 0) {
                                return 'Jumlah harus lebih dari 0.';
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: 12),
                          if (adjustmentType == 'RESTOCK') ...[
                            TextFormField(
                              controller: unitCostController,
                              decoration: const InputDecoration(
                                labelText: 'Harga Modal per Unit',
                              ),
                              keyboardType: TextInputType.number,
                              inputFormatters: [
                                IndonesianNumberInputFormatter(),
                              ],
                              validator: (value) {
                                if (parseIndonesianNumber(value) <= 0) {
                                  return 'Harga modal wajib diisi saat tambah stok.';
                                }
                                return null;
                              },
                            ),
                            const SizedBox(height: 12),
                          ],
                          TextFormField(
                            controller: reasonController,
                            decoration: const InputDecoration(
                              labelText: 'Catatan opsional',
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            _defaultAdjustmentNote(adjustmentType),
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(
                                  color: const Color(0xFF6E776C),
                                  height: 1.45,
                                ),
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
                                        final rawQty = parseIndonesianNumber(
                                          qtyController.text,
                                        );
                                        final qtyDelta =
                                            _isPositiveAdjustment(
                                              adjustmentType,
                                            )
                                            ? rawQty
                                            : -rawQty;
                                        await ref
                                            .read(masterDataRepositoryProvider)
                                            .adjustIngredientStock(
                                              id: item.id,
                                              qtyDelta: qtyDelta,
                                              adjustmentType: adjustmentType,
                                              reason: reasonController.text
                                                  .trim(),
                                              unitCost:
                                                  adjustmentType == 'RESTOCK'
                                                  ? parseIndonesianNumber(
                                                      unitCostController.text,
                                                    )
                                                  : null,
                                            );

                                        if (!mounted ||
                                            !parentContext.mounted ||
                                            !sheetContext.mounted) {
                                          return;
                                        }

                                        Navigator.of(sheetContext).pop();
                                        AppToast.success(
                                          parentContext,
                                          'Stok barang berhasil diperbarui.',
                                        );
                                        _refresh();
                                      } on DioException catch (error) {
                                        if (!mounted ||
                                            !parentContext.mounted) {
                                          return;
                                        }
                                        AppToast.error(
                                          parentContext,
                                          masterDataDioMessage(
                                            error,
                                            'Gagal memperbarui stok barang.',
                                          ),
                                        );
                                      } finally {
                                        setModalState(() => submitting = false);
                                      }
                                    },
                              child: const Text('Simpan Penyesuaian'),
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

  Future<void> _showStockHistory(ManageIngredientItem item) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        return Container(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
          ),
          child: SafeArea(
            top: false,
            child: SizedBox(
              height: MediaQuery.of(sheetContext).size.height * 0.74,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Riwayat Stok',
                    style: Theme.of(sheetContext).textTheme.titleLarge
                        ?.copyWith(fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    item.name,
                    style: Theme.of(sheetContext).textTheme.bodyMedium
                        ?.copyWith(color: const Color(0xFF6E776C)),
                  ),
                  const SizedBox(height: 16),
                  Expanded(
                    child: FutureBuilder<List<IngredientStockMovementItem>>(
                      future: ref
                          .read(masterDataRepositoryProvider)
                          .fetchIngredientMovements(item.id),
                      builder: (context, snapshot) {
                        if (snapshot.connectionState ==
                            ConnectionState.waiting) {
                          return const Center(
                            child: CircularProgressIndicator(),
                          );
                        }
                        if (snapshot.hasError) {
                          return MasterDataErrorState(
                            message: snapshot.error.toString(),
                            onRetry: () => Navigator.of(sheetContext).pop(),
                          );
                        }

                        final movements = snapshot.data ?? const [];
                        if (movements.isEmpty) {
                          return const Center(
                            child: Text(
                              'Belum ada riwayat stok untuk barang ini.',
                            ),
                          );
                        }

                        return ListView.separated(
                          itemCount: movements.length,
                          separatorBuilder: (_, _) =>
                              const SizedBox(height: 10),
                          itemBuilder: (context, index) {
                            final movement = movements[index];
                            final isIn = movement.qtyDelta > 0;
                            final accent = isIn
                                ? const Color(0xFF0D6B3A)
                                : const Color(0xFFA94438);

                            return Container(
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: accent.withValues(alpha: 0.07),
                                borderRadius: BorderRadius.circular(18),
                                border: Border.all(
                                  color: accent.withValues(alpha: 0.18),
                                ),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          _movementTypeLabel(
                                            movement.movementType,
                                          ),
                                          style: Theme.of(context)
                                              .textTheme
                                              .titleSmall
                                              ?.copyWith(
                                                color: const Color(0xFF004B36),
                                                fontWeight: FontWeight.w800,
                                              ),
                                        ),
                                      ),
                                      Text(
                                        '${isIn ? '+' : ''}${formatIndonesianNumber(movement.qtyDelta, decimalDigits: 2)} ${item.unit}',
                                        style: Theme.of(context)
                                            .textTheme
                                            .titleSmall
                                            ?.copyWith(
                                              color: accent,
                                              fontWeight: FontWeight.w900,
                                            ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 8),
                                  Wrap(
                                    spacing: 8,
                                    runSpacing: 8,
                                    children: [
                                      _historyBadge(
                                        context,
                                        _formatDateTimeCompact(
                                          movement.createdAt,
                                        ),
                                      ),
                                      _historyBadge(
                                        context,
                                        'Stok ${formatIndonesianNumber(movement.stockBefore, decimalDigits: 2)} → ${formatIndonesianNumber(movement.stockAfter, decimalDigits: 2)}',
                                      ),
                                      if (movement.userName != null &&
                                          movement.userName!.trim().isNotEmpty)
                                        _historyBadge(
                                          context,
                                          movement.userName!,
                                        ),
                                    ],
                                  ),
                                  if (movement.unitCost != null ||
                                      movement.totalCost != null) ...[
                                    const SizedBox(height: 10),
                                    Text(
                                      'Modal: ${movement.unitCost == null ? '-' : formatRupiah(movement.unitCost!)}${movement.totalCost == null ? '' : ' • Total ${formatRupiah(movement.totalCost!)}'}',
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodySmall
                                          ?.copyWith(
                                            color: const Color(0xFF6E776C),
                                          ),
                                    ),
                                  ],
                                  if (movement.reason != null &&
                                      movement.reason!.trim().isNotEmpty) ...[
                                    const SizedBox(height: 8),
                                    Text(
                                      movement.reason!,
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodySmall
                                          ?.copyWith(
                                            color: const Color(0xFF6E776C),
                                            height: 1.45,
                                          ),
                                    ),
                                  ],
                                ],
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
      },
    );
  }

  Future<void> _delete(ManageIngredientItem item) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Hapus stok barang'),
        content: Text('Hapus stok barang ${item.name}?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;
    try {
      await ref.read(masterDataRepositoryProvider).deleteIngredient(item.id);
      if (!mounted) return;
      AppToast.success(context, 'Stok barang berhasil dihapus.');
      _refresh();
    } on DioException catch (error) {
      if (!mounted) return;
      AppToast.error(
        context,
        masterDataDioMessage(error, 'Gagal menghapus stok barang.'),
      );
    }
  }
}

bool _isPositiveAdjustment(String adjustmentType) {
  return switch (adjustmentType) {
    'RESTOCK' || 'OPNAME_ADD' || 'MANUAL_ADD' => true,
    _ => false,
  };
}

String _defaultAdjustmentNote(String adjustmentType) {
  return switch (adjustmentType) {
    'RESTOCK' => 'Gunakan untuk stok yang baru datang dari pembelian.',
    'OPNAME_ADD' =>
      'Gunakan jika hasil hitung fisik lebih banyak dari catatan sistem.',
    'OPNAME_SUBTRACT' =>
      'Gunakan jika hasil hitung fisik lebih sedikit dari catatan sistem.',
    'DAMAGED' =>
      'Gunakan untuk barang rusak, basi, tumpah, atau tidak layak pakai.',
    'LOST' => 'Gunakan untuk barang hilang atau susut yang tidak bisa dijual.',
    'MANUAL_ADD' =>
      'Gunakan untuk koreksi tambah di luar proses belanja normal.',
    'MANUAL_SUBTRACT' =>
      'Gunakan untuk koreksi kurang di luar proses rusak atau hilang.',
    _ => 'Catatan akan tersimpan di riwayat stok.',
  };
}

String _movementTypeLabel(String movementType) {
  return switch (movementType) {
    'INITIAL' => 'Stok awal',
    'RESTOCK_IN' => 'Belanja masuk',
    'OPNAME_IN' => 'Opname lebih',
    'OPNAME_OUT' => 'Opname kurang',
    'DAMAGED_OUT' => 'Barang rusak',
    'LOST_OUT' => 'Barang hilang',
    'ADJUST_IN' => 'Tambah manual',
    'ADJUST_OUT' => 'Kurangi manual',
    'ORDER_OUT' => 'Terpakai untuk pesanan',
    'ORDER_RESTORE' => 'Dikembalikan dari pembatalan',
    _ => movementType,
  };
}

String _formatDateTimeCompact(DateTime? value) {
  if (value == null) {
    return '-';
  }

  final local = value.toLocal();
  final day = local.day.toString().padLeft(2, '0');
  final month = local.month.toString().padLeft(2, '0');
  final year = local.year.toString();
  final hour = local.hour.toString().padLeft(2, '0');
  final minute = local.minute.toString().padLeft(2, '0');

  return '$day/$month/$year $hour:$minute';
}

Widget _historyBadge(BuildContext context, String label) {
  return Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
    decoration: BoxDecoration(
      color: const Color(0xFFF3F7F4),
      borderRadius: BorderRadius.circular(999),
    ),
    child: Text(
      label,
      style: Theme.of(context).textTheme.labelMedium?.copyWith(
        color: const Color(0xFF004B36),
        fontWeight: FontWeight.w700,
      ),
    ),
  );
}

class _StockSectionCard extends StatelessWidget {
  const _StockSectionCard({
    required this.totalItems,
    required this.lowStockItems,
    required this.outOfStockItems,
    required this.totalInventoryValue,
    required this.filteredCount,
    required this.child,
    required this.onAddItem,
    this.tools,
  });

  final int totalItems;
  final int lowStockItems;
  final int outOfStockItems;
  final double totalInventoryValue;
  final int filteredCount;
  final Widget child;
  final VoidCallback onAddItem;
  final Widget? tools;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: const Color(0xFFFFE8A3)),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF004B36).withValues(alpha: 0.05),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          LayoutBuilder(
            builder: (context, constraints) {
              final titleBlock = Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Ringkasan Stok',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      color: const Color(0xFF004B36),
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Pantau barang aktif, stok menipis, nilai modal, lalu lanjutkan ke daftar item yang perlu dicek.',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: const Color(0xFF6E776C),
                      height: 1.45,
                    ),
                  ),
                ],
              );
              return titleBlock;
            },
          ),
          const SizedBox(height: 14),
          LayoutBuilder(
            builder: (context, constraints) {
              final width = constraints.maxWidth;
              final crossAxisCount = width >= 980 ? 4 : 2;
              return GridView.count(
                crossAxisCount: crossAxisCount,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisSpacing: 10,
                mainAxisSpacing: 10,
                childAspectRatio: width >= 640 ? 2.5 : 2.15,
                children: [
                  _InventoryMetricCard(
                    label: 'Total barang',
                    value: '$totalItems item',
                    icon: HeroiconsOutline.archiveBox,
                    color: const Color(0xFF004B36),
                  ),
                  _InventoryMetricCard(
                    label: 'Stok habis',
                    value: '$outOfStockItems item',
                    icon: HeroiconsOutline.noSymbol,
                    color: outOfStockItems > 0
                        ? const Color(0xFFA94438)
                        : const Color(0xFF6E776C),
                  ),
                  _InventoryMetricCard(
                    label: 'Stok menipis',
                    value: '$lowStockItems item',
                    icon: HeroiconsOutline.exclamationTriangle,
                    color: lowStockItems > 0
                        ? const Color(0xFFA94438)
                        : const Color(0xFFE3B51C),
                  ),
                  _InventoryMetricCard(
                    label: 'Nilai modal',
                    value: formatRupiah(totalInventoryValue),
                    icon: HeroiconsOutline.banknotes,
                    color: const Color(0xFFE3B51C),
                  ),
                ],
              );
            },
          ),
          if (lowStockItems > 0) ...[
            const SizedBox(height: 14),
            _LowStockCallout(
              lowStockItems: lowStockItems,
              onAddItem: onAddItem,
            ),
          ],
          const SizedBox(height: 18),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Daftar Stok',
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    color: const Color(0xFF004B36),
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              Text(
                filteredCount == totalItems
                    ? '$totalItems barang'
                    : '$filteredCount dari $totalItems barang',
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  color: const Color(0xFF6E776C),
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (tools != null) ...[tools!, const SizedBox(height: 14)],
          child,
        ],
      ),
    );
  }
}

class _LowStockCallout extends StatelessWidget {
  const _LowStockCallout({
    required this.lowStockItems,
    required this.onAddItem,
  });

  final int lowStockItems;
  final VoidCallback onAddItem;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 560;
        final content = Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: const Color(0xFFA94438).withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(13),
              ),
              child: const Icon(
                HeroiconsOutline.exclamationTriangle,
                color: Color(0xFFA94438),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '$lowStockItems barang perlu perhatian',
                    style: Theme.of(context).textTheme.labelLarge?.copyWith(
                      color: const Color(0xFF004B36),
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    'Periksa stok dan siapkan pembelian agar menu tetap tersedia.',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: const Color(0xFF6E776C),
                      height: 1.35,
                    ),
                  ),
                ],
              ),
            ),
          ],
        );

        return Container(
          width: double.infinity,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: const Color(0xFFFFF7F4),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: const Color(0xFFFFD0C8)),
          ),
          child: compact
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    content,
                    const SizedBox(height: 10),
                    FilledButton.tonal(
                      onPressed: onAddItem,
                      child: const Text('Tambah Barang'),
                    ),
                  ],
                )
              : Row(
                  children: [
                    Expanded(child: content),
                    const SizedBox(width: 12),
                    FilledButton.tonal(
                      onPressed: onAddItem,
                      child: const Text('Tambah Barang'),
                    ),
                  ],
                ),
        );
      },
    );
  }
}

class _InventoryMetricCard extends StatelessWidget {
  const _InventoryMetricCard({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
  });

  final String label;
  final String value;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(icon, color: color, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    color: const Color(0xFF6E776C),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    color: const Color(0xFF004B36),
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

class _InventoryEmptyState extends StatelessWidget {
  const _InventoryEmptyState({required this.onAddItem});

  final VoidCallback onAddItem;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(28),
      decoration: BoxDecoration(
        color: const Color(0xFFFFFCF1),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: const Color(0xFFFFE8A3)),
      ),
      child: Column(
        children: [
          Container(
            width: 68,
            height: 68,
            decoration: BoxDecoration(
              color: const Color(0xFF0D6B3A).withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(22),
            ),
            child: const Icon(
              HeroiconsOutline.archiveBox,
              color: Color(0xFF004B36),
              size: 28,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'Belum ada stok barang',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              color: const Color(0xFF004B36),
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Tambahkan barang belanja utama seperti bahan baku, bumbu, atau kebutuhan harian agar pemantauan stok bisa dimulai.',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: const Color(0xFF6E776C),
              height: 1.45,
            ),
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: onAddItem,
            icon: const Icon(HeroiconsOutline.plus, size: 18),
            label: const Text('Tambah Barang Pertama'),
          ),
        ],
      ),
    );
  }
}

class _StockFilterToolbar extends StatelessWidget {
  const _StockFilterToolbar({
    required this.searchController,
    required this.stockFilter,
    required this.onSearchChanged,
    required this.onFilterChanged,
    required this.onReset,
  });

  final TextEditingController searchController;
  final String stockFilter;
  final ValueChanged<String> onSearchChanged;
  final ValueChanged<String> onFilterChanged;
  final VoidCallback onReset;

  @override
  Widget build(BuildContext context) {
    const filters = <MapEntry<String, String>>[
      MapEntry('ALL', 'Semua'),
      MapEntry('EMPTY', 'Stok Habis'),
      MapEntry('LOW', 'Stok Menipis'),
      MapEntry('ACTIVE', 'Aktif'),
      MapEntry('INACTIVE', 'Nonaktif'),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextFormField(
          controller: searchController,
          onChanged: onSearchChanged,
          decoration: InputDecoration(
            hintText: 'Cari nama barang, satuan, atau catatan',
            prefixIcon: const Icon(HeroiconsOutline.magnifyingGlass),
            suffixIcon: (searchController.text.isEmpty && stockFilter == 'ALL')
                ? null
                : IconButton(
                    tooltip: 'Reset filter',
                    onPressed: onReset,
                    icon: const Icon(HeroiconsOutline.xMark),
                  ),
          ),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: filters.map((entry) {
            final selected = stockFilter == entry.key;
            return ChoiceChip(
              label: Text(entry.value),
              selected: selected,
              onSelected: (_) => onFilterChanged(entry.key),
            );
          }).toList(),
        ),
      ],
    );
  }
}

enum _IngredientAction { edit, history, delete }

class _IngredientCard extends StatelessWidget {
  const _IngredientCard({
    required this.item,
    required this.onEdit,
    required this.onAdjustStock,
    required this.onViewHistory,
    required this.onDelete,
  });

  final ManageIngredientItem item;
  final VoidCallback onEdit;
  final VoidCallback onAdjustStock;
  final VoidCallback onViewHistory;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final stockColor = item.isLowStock
        ? const Color(0xFFA94438)
        : const Color(0xFF0D6B3A);

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: const Color(0xFFFFE8A3)),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF004B36).withValues(alpha: 0.06),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 50,
                  height: 50,
                  decoration: BoxDecoration(
                    color: stockColor.withValues(alpha: 0.10),
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Icon(HeroiconsOutline.archiveBox, color: stockColor),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(
                              fontWeight: FontWeight.w800,
                              color: const Color(0xFF004B36),
                            ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Satuan ${item.unit}',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: const Color(0xFF6E776C),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          _badge(
                            item.isLowStock ? 'Stok rendah' : 'Stok aman',
                            stockColor,
                          ),
                          _badge(
                            item.isActive ? 'Aktif' : 'Nonaktif',
                            item.isActive
                                ? const Color(0xFF0D6B3A)
                                : const Color(0xFFA94438),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            LayoutBuilder(
              builder: (context, constraints) {
                final compact = constraints.maxWidth < 300;
                final tileWidth = compact
                    ? constraints.maxWidth
                    : (constraints.maxWidth - 10) / 2;

                return Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    _infoTile(
                      context,
                      width: tileWidth,
                      label: 'Stok Tersedia',
                      value:
                          '${formatIndonesianNumber(item.currentStock, decimalDigits: 2)} ${item.unit}',
                      valueColor: stockColor,
                    ),
                    _infoTile(
                      context,
                      width: tileWidth,
                      label: 'Batas Minimum',
                      value:
                          '${formatIndonesianNumber(item.minimumStock, decimalDigits: 2)} ${item.unit}',
                    ),
                    _infoTile(
                      context,
                      width: tileWidth,
                      label: 'Harga Modal',
                      value: formatRupiah(item.purchasePrice),
                    ),
                    _infoTile(
                      context,
                      width: tileWidth,
                      label: 'Dipakai di Menu',
                      value: '${item.totalMenuUsageCount} menu',
                    ),
                  ],
                );
              },
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: FilledButton.tonalIcon(
                    onPressed: onAdjustStock,
                    icon: const Icon(
                      HeroiconsOutline.arrowsRightLeft,
                      size: 18,
                    ),
                    label: const Text('Sesuaikan Stok'),
                  ),
                ),
                const SizedBox(width: 10),
                PopupMenuButton<_IngredientAction>(
                  tooltip: 'Tindakan lainnya',
                  onSelected: (action) {
                    switch (action) {
                      case _IngredientAction.edit:
                        onEdit();
                        break;
                      case _IngredientAction.history:
                        onViewHistory();
                        break;
                      case _IngredientAction.delete:
                        onDelete();
                        break;
                    }
                  },
                  itemBuilder: (context) => const [
                    PopupMenuItem(
                      value: _IngredientAction.edit,
                      child: ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(HeroiconsOutline.pencilSquare),
                        title: Text('Ubah barang'),
                      ),
                    ),
                    PopupMenuItem(
                      value: _IngredientAction.history,
                      child: ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(HeroiconsOutline.clock),
                        title: Text('Riwayat stok'),
                      ),
                    ),
                    PopupMenuItem(
                      value: _IngredientAction.delete,
                      child: ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(
                          HeroiconsOutline.trash,
                          color: Color(0xFFA94438),
                        ),
                        title: Text(
                          'Hapus barang',
                          style: TextStyle(color: Color(0xFFA94438)),
                        ),
                      ),
                    ),
                  ],
                  child: Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      border: Border.all(color: const Color(0xFFFFE19A)),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: const Icon(
                      HeroiconsOutline.ellipsisHorizontal,
                      color: Color(0xFF004B36),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _infoTile(
    BuildContext context, {
    required double width,
    required String label,
    required String value,
    Color valueColor = const Color(0xFF004B36),
  }) {
    return Container(
      width: width,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
      decoration: BoxDecoration(
        color: const Color(0xFFF9FBEF),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: Theme.of(
              context,
            ).textTheme.labelMedium?.copyWith(color: const Color(0xFF6E776C)),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
              color: valueColor,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }

  Widget _badge(String label, Color color) {
    return Builder(
      builder: (context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(999),
        ),
        child: Text(
          label,
          style: Theme.of(context).textTheme.labelMedium?.copyWith(
            color: color,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}
