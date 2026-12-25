import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:heroicons_flutter/heroicons_flutter.dart';
import 'package:restopos_mobile/app/utils/indonesian_number.dart';
import 'package:restopos_mobile/app/widgets/app_back_button.dart';
import 'package:restopos_mobile/app/widgets/app_toast.dart';
import 'package:restopos_mobile/app/widgets/responsive_content.dart';
import 'package:restopos_mobile/app/widgets/swipe_back_wrapper.dart';
import 'package:restopos_mobile/features/settings/data/master_data_repository.dart';
import 'package:restopos_mobile/features/settings/presentation/master_data_shared.dart';

class MasterDataMenusScreen extends ConsumerStatefulWidget {
  const MasterDataMenusScreen({super.key});

  @override
  ConsumerState<MasterDataMenusScreen> createState() =>
      _MasterDataMenusScreenState();
}

class _MasterDataMenusScreenState extends ConsumerState<MasterDataMenusScreen> {
  late Future<_MenuPayload> _future;
  final _searchController = TextEditingController();
  String _selectedCategory = 'Semua';

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<_MenuPayload> _load() async {
    final repo = ref.read(masterDataRepositoryProvider);
    final results = await Future.wait([
      repo.fetchMenus(),
      repo.fetchCategories(),
      repo.fetchIngredients(),
    ]);

    return _MenuPayload(
      menus: results[0] as List<ManageMenuItem>,
      categories: results[1] as List<MenuCategoryItem>,
      ingredients: results[2] as List<ManageIngredientItem>,
    );
  }

  void _refresh() {
    setState(() {
      _future = _load();
    });
  }

  Future<String?> _pickImageAsDataUrl() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.image,
      allowMultiple: false,
      withData: true,
    );
    final file = result == null || result.files.isEmpty
        ? null
        : result.files.first;
    final bytes = file?.bytes;

    if (bytes == null || bytes.isEmpty) {
      return null;
    }

    if (bytes.length > 2 * 1024 * 1024) {
      if (mounted) {
        AppToast.error(context, 'Ukuran foto menu maksimal 2 MB.');
      }
      return null;
    }

    final extension = (file?.extension ?? '').toLowerCase();
    final mimeType = switch (extension) {
      'jpg' || 'jpeg' => 'image/jpeg',
      'webp' => 'image/webp',
      'png' => 'image/png',
      _ => null,
    };

    if (mimeType == null) {
      if (mounted) {
        AppToast.error(context, 'Gunakan foto PNG, JPG, atau WEBP.');
      }
      return null;
    }

    return 'data:$mimeType;base64,${base64Encode(bytes)}';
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
          title: const Text('Data Menu'),
        ),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: () async {
            final payload = await _future;
            if (!mounted) return;
            _showForm(
              categories: payload.categories,
              ingredients: payload.ingredients,
            );
          },
          icon: const Icon(HeroiconsOutline.plus),
          label: const Text('Tambah Menu'),
        ),
        body: FutureBuilder<_MenuPayload>(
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

            final payload =
                snapshot.data ??
                const _MenuPayload(menus: [], categories: [], ingredients: []);
            final categoryFilters = <String>[
              'Semua',
              ...{
                ...payload.categories
                    .where((category) => category.isActive)
                    .map((category) => category.name.trim())
                    .where((name) => name.isNotEmpty),
              },
            ];

            if (!categoryFilters.contains(_selectedCategory)) {
              _selectedCategory = 'Semua';
            }

            final searchTerm = _searchController.text.trim().toLowerCase();
            final filteredMenus = payload.menus.where((menu) {
              final matchesCategory =
                  _selectedCategory == 'Semua' ||
                  menu.categoryName.toLowerCase() ==
                      _selectedCategory.toLowerCase();

              if (!matchesCategory) {
                return false;
              }

              if (searchTerm.isEmpty) {
                return true;
              }

              return menu.name.toLowerCase().contains(searchTerm) ||
                  menu.sku.toLowerCase().contains(searchTerm) ||
                  menu.categoryName.toLowerCase().contains(searchTerm) ||
                  (menu.description?.toLowerCase().contains(searchTerm) ??
                      false);
            }).toList();

            return RefreshIndicator(
              onRefresh: () async => _refresh(),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(0, 8, 0, 120),
                children: [
                  ResponsiveContent(
                    horizontalPadding: horizontalPadding,
                    child: const MasterDataHeaderCard(
                      title: 'Kelola Data Menu',
                      subtitle:
                          'Atur nama menu, harga, kategori, foto, dan ketersediaan.',
                    ),
                  ),
                  const SizedBox(height: 14),
                  ResponsiveContent(
                    horizontalPadding: horizontalPadding,
                    child: _MenuFilterPanel(
                      searchController: _searchController,
                      categories: categoryFilters,
                      selectedCategory: _selectedCategory,
                      onSearchChanged: () => setState(() {}),
                      onCategorySelected: (value) {
                        setState(() {
                          _selectedCategory = value;
                        });
                      },
                      onReset: () {
                        setState(() {
                          _selectedCategory = 'Semua';
                          _searchController.clear();
                        });
                      },
                    ),
                  ),
                  const SizedBox(height: 18),
                  ResponsiveContent(
                    horizontalPadding: horizontalPadding,
                    child: filteredMenus.isEmpty
                        ? const MasterDataEmptyState(
                            message: 'Tidak ada menu yang cocok dengan filter.',
                          )
                        : LayoutBuilder(
                            builder: (context, constraints) {
                              final width = constraints.maxWidth;
                              final crossAxisCount = width >= 1180
                                  ? 3
                                  : width >= 760
                                  ? 2
                                  : 1;
                              if (crossAxisCount == 1) {
                                return Column(
                                  children: [
                                    for (
                                      var index = 0;
                                      index < filteredMenus.length;
                                      index++
                                    ) ...[
                                      _ManageMenuCard(
                                        item: filteredMenus[index],
                                        onEdit: () => _showForm(
                                          item: filteredMenus[index],
                                          categories: payload.categories,
                                          ingredients: payload.ingredients,
                                        ),
                                        onToggleAvailability: () =>
                                            _toggleAvailability(
                                              filteredMenus[index],
                                            ),
                                        onDelete: () =>
                                            _delete(filteredMenus[index]),
                                      ),
                                      if (index != filteredMenus.length - 1)
                                        const SizedBox(height: 14),
                                    ],
                                  ],
                                );
                              }

                              final cardWidth =
                                  (width - (14 * (crossAxisCount - 1))) /
                                  crossAxisCount;

                              return Wrap(
                                spacing: 14,
                                runSpacing: 14,
                                children: filteredMenus.map((item) {
                                  return SizedBox(
                                    width: cardWidth,
                                    child: _ManageMenuCard(
                                      item: item,
                                      onEdit: () => _showForm(
                                        item: item,
                                        categories: payload.categories,
                                        ingredients: payload.ingredients,
                                      ),
                                      onToggleAvailability: () =>
                                          _toggleAvailability(item),
                                      onDelete: () => _delete(item),
                                    ),
                                  );
                                }).toList(),
                              );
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

  Future<void> _showForm({
    ManageMenuItem? item,
    required List<MenuCategoryItem> categories,
    required List<ManageIngredientItem> ingredients,
  }) async {
    final parentContext = context;
    final nameController = TextEditingController(text: item?.name ?? '');
    final descriptionController = TextEditingController(
      text: item?.description ?? '',
    );
    final priceController = TextEditingController(
      text: item == null ? '' : formatIndonesianNumber(item.price),
    );
    var stationType = item?.stationType ?? 'KITCHEN';
    var selectedCategoryId =
        item?.categoryId ??
        categories
            .where(
              (element) =>
                  element.stationType == stationType && element.isActive,
            )
            .firstOrNull
            ?.id;
    var isAvailable = item?.isAvailable ?? true;
    var isActive = item?.isActive ?? true;
    int? selectedStockItemId = item?.stockItemId;
    final stockDeductionQtyController = TextEditingController(
      text: formatIndonesianNumber(item?.stockDeductionQty ?? 1),
    );
    var recipeDraft =
        item?.recipeIngredients
            .map(
              (recipeItem) => _EditableMenuRecipe(
                ingredientId: recipeItem.id,
                ingredientName: recipeItem.name,
                ingredientUnit: recipeItem.unit,
                qtyPerPortion: recipeItem.qtyPerPortion,
              ),
            )
            .toList() ??
        <_EditableMenuRecipe>[];
    var optionsDraft =
        item?.options
            .map(
              (option) => _EditableMenuOption(
                id: option.id,
                stockItemId: option.stockItemId,
                stockItemName: option.stockItemName,
                stockItemUnit: option.stockItemUnit,
                stockDeductionQty: option.stockDeductionQty,
                isStockAvailable: option.isStockAvailable,
                name: option.name,
                priceDelta: option.priceDelta,
                isAvailable: option.isAvailable,
                isActive: option.isActive,
                sortOrder: option.sortOrder,
              ),
            )
            .toList() ??
        <_EditableMenuOption>[];
    var imageUrl = item?.imageUrl;
    final formKey = GlobalKey<FormState>();
    var submitting = false;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            final filteredCategories = categories
                .where(
                  (category) =>
                      category.stationType == stationType && category.isActive,
                )
                .toList();
            selectedCategoryId ??= filteredCategories.isEmpty
                ? null
                : filteredCategories.first.id;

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
                            item == null ? 'Tambah Menu' : 'Ubah Menu',
                            style: Theme.of(context).textTheme.titleLarge
                                ?.copyWith(fontWeight: FontWeight.w800),
                          ),
                          const SizedBox(height: 16),
                          TextFormField(
                            controller: nameController,
                            decoration: const InputDecoration(
                              labelText: 'Nama Menu',
                            ),
                            validator: (value) =>
                                (value == null || value.trim().isEmpty)
                                ? 'Nama menu wajib diisi.'
                                : null,
                          ),
                          const SizedBox(height: 12),
                          _MenuImagePickerField(
                            imageUrl: imageUrl,
                            onPick: () async {
                              final picked = await _pickImageAsDataUrl();
                              if (picked == null) return;
                              setModalState(() => imageUrl = picked);
                            },
                            onRemove: imageUrl == null
                                ? null
                                : () => setModalState(() => imageUrl = null),
                          ),
                          const SizedBox(height: 12),
                          DropdownButtonFormField<String>(
                            initialValue: stationType,
                            decoration: const InputDecoration(
                              labelText: 'Bagian Proses',
                            ),
                            items: const [
                              DropdownMenuItem(
                                value: 'KITCHEN',
                                child: Text('Dapur'),
                              ),
                              DropdownMenuItem(
                                value: 'BAR',
                                child: Text('Bar'),
                              ),
                            ],
                            onChanged: (value) {
                              if (value == null) return;
                              setModalState(() {
                                stationType = value;
                                selectedCategoryId = categories
                                    .where(
                                      (category) =>
                                          category.stationType == value &&
                                          category.isActive,
                                    )
                                    .firstOrNull
                                    ?.id;
                              });
                            },
                          ),
                          const SizedBox(height: 12),
                          DropdownButtonFormField<int>(
                            initialValue: selectedCategoryId,
                            decoration: const InputDecoration(
                              labelText: 'Kategori',
                            ),
                            items: filteredCategories
                                .map(
                                  (category) => DropdownMenuItem<int>(
                                    value: category.id,
                                    child: Text(category.name),
                                  ),
                                )
                                .toList(),
                            onChanged: (value) =>
                                setModalState(() => selectedCategoryId = value),
                            validator: (value) =>
                                value == null ? 'Pilih kategori.' : null,
                          ),
                          const SizedBox(height: 12),
                          TextFormField(
                            controller: priceController,
                            decoration: const InputDecoration(
                              labelText: 'Harga',
                            ),
                            keyboardType: TextInputType.number,
                            inputFormatters: [IndonesianNumberInputFormatter()],
                            validator: (value) =>
                                parseIndonesianNumber(value) <= 0
                                ? 'Harga harus angka.'
                                : null,
                          ),
                          const SizedBox(height: 12),
                          DropdownButtonFormField<int?>(
                            initialValue: selectedStockItemId,
                            decoration: const InputDecoration(
                              labelText: 'Stok Barang Terkait',
                            ),
                            items: [
                              const DropdownMenuItem<int?>(
                                value: null,
                                child: Text('Tidak ditautkan'),
                              ),
                              ...ingredients.map(
                                (stockItem) => DropdownMenuItem<int?>(
                                  value: stockItem.id,
                                  child: Text(
                                    '${stockItem.name} • ${formatIndonesianNumber(stockItem.currentStock, decimalDigits: 2)} ${stockItem.unit}',
                                  ),
                                ),
                              ),
                            ],
                            onChanged: (value) => setModalState(() {
                              selectedStockItemId = value;
                              if (value != null) {
                                recipeDraft = [];
                              }
                            }),
                          ),
                          const SizedBox(height: 12),
                          TextFormField(
                            controller: stockDeductionQtyController,
                            decoration: const InputDecoration(
                              labelText: 'Pemakaian Stok per Penjualan',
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
                              if (selectedStockItemId == null) {
                                return null;
                              }

                              return parseIndonesianNumber(value) <= 0
                                  ? 'Isi jumlah pengurang stok.'
                                  : null;
                            },
                          ),
                          const SizedBox(height: 12),
                          _MenuRecipeEditor(
                            ingredients: ingredients,
                            recipes: recipeDraft,
                            isDisabled: selectedStockItemId != null,
                            onChanged: (next) => setModalState(() {
                              recipeDraft = next;
                              if (next.isNotEmpty) {
                                selectedStockItemId = null;
                                stockDeductionQtyController.text =
                                    formatIndonesianNumber(1);
                              }
                            }),
                          ),
                          const SizedBox(height: 12),
                          TextFormField(
                            controller: descriptionController,
                            decoration: const InputDecoration(
                              labelText: 'Deskripsi',
                            ),
                            minLines: 2,
                            maxLines: 3,
                          ),
                          const SizedBox(height: 12),
                          _MenuOptionsEditor(
                            ingredients: ingredients,
                            options: optionsDraft,
                            onChanged: (next) =>
                                setModalState(() => optionsDraft = next),
                          ),
                          const SizedBox(height: 12),
                          SwitchListTile.adaptive(
                            value: isAvailable,
                            onChanged: (value) =>
                                setModalState(() => isAvailable = value),
                            contentPadding: EdgeInsets.zero,
                            title: const Text('Menu tersedia dijual'),
                          ),
                          SwitchListTile.adaptive(
                            value: isActive,
                            onChanged: (value) =>
                                setModalState(() => isActive = value),
                            contentPadding: EdgeInsets.zero,
                            title: const Text('Menu aktif'),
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
                                        final price = parseIndonesianNumber(
                                          priceController.text,
                                        );
                                        final optionsPayload = optionsDraft
                                            .where(
                                              (option) =>
                                                  option.name.trim().isNotEmpty,
                                            )
                                            .toList()
                                            .asMap()
                                            .entries
                                            .map(
                                              (
                                                entry,
                                              ) => ManageMenuOptionItemPayload(
                                                id: entry.value.id,
                                                stockItemId:
                                                    entry.value.stockItemId,
                                                stockDeductionQty:
                                                    entry.value.stockItemId ==
                                                        null
                                                    ? null
                                                    : entry
                                                          .value
                                                          .stockDeductionQty,
                                                name: entry.value.name.trim(),
                                                priceDelta:
                                                    entry.value.priceDelta,
                                                isAvailable:
                                                    entry.value.isAvailable,
                                                isActive: entry.value.isActive,
                                                sortOrder: entry.key,
                                              ),
                                            )
                                            .toList();
                                        final recipePayload = recipeDraft
                                            .where(
                                              (recipe) =>
                                                  recipe.ingredientId != null &&
                                                  recipe.qtyPerPortion > 0,
                                            )
                                            .map(
                                              (recipe) =>
                                                  ManageMenuRecipeItemPayload(
                                                    ingredientId:
                                                        recipe.ingredientId!,
                                                    qtyPerPortion:
                                                        recipe.qtyPerPortion,
                                                  ),
                                            )
                                            .toList();
                                        if (item == null) {
                                          await repo.createMenu(
                                            categoryId: selectedCategoryId!,
                                            name: nameController.text.trim(),
                                            description: descriptionController
                                                .text
                                                .trim(),
                                            imageUrl: imageUrl,
                                            price: price,
                                            stationType: stationType,
                                            stockItemId: selectedStockItemId,
                                            stockDeductionQty:
                                                selectedStockItemId == null
                                                ? null
                                                : parseIndonesianNumber(
                                                    stockDeductionQtyController
                                                        .text,
                                                  ),
                                            isAvailable: isAvailable,
                                            isActive: isActive,
                                            options: optionsPayload,
                                            recipeIngredients: recipePayload,
                                          );
                                        } else {
                                          await repo.updateMenu(
                                            id: item.id,
                                            categoryId: selectedCategoryId!,
                                            name: nameController.text.trim(),
                                            description: descriptionController
                                                .text
                                                .trim(),
                                            imageUrl: imageUrl,
                                            price: price,
                                            stationType: stationType,
                                            stockItemId: selectedStockItemId,
                                            stockDeductionQty:
                                                selectedStockItemId == null
                                                ? null
                                                : parseIndonesianNumber(
                                                    stockDeductionQtyController
                                                        .text,
                                                  ),
                                            isAvailable: isAvailable,
                                            isActive: isActive,
                                            options: optionsPayload,
                                            recipeIngredients: recipePayload,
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
                                              ? 'Menu berhasil ditambahkan.'
                                              : 'Menu berhasil diperbarui.',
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
                                            'Gagal menyimpan menu.',
                                          ),
                                        );
                                      } finally {
                                        setModalState(() => submitting = false);
                                      }
                                    },
                              child: Text(
                                item == null
                                    ? 'Simpan Menu'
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

  Future<void> _delete(ManageMenuItem item) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Hapus menu'),
        content: Text('Hapus menu ${item.name}?'),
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
      await ref.read(masterDataRepositoryProvider).deleteMenu(item.id);
      if (!mounted) return;
      AppToast.success(context, 'Menu berhasil dihapus.');
      _refresh();
    } on DioException catch (error) {
      if (!mounted) return;
      AppToast.error(
        context,
        masterDataDioMessage(error, 'Gagal menghapus menu.'),
      );
    }
  }

  Future<void> _toggleAvailability(ManageMenuItem item) async {
    try {
      await ref
          .read(masterDataRepositoryProvider)
          .updateMenu(
            id: item.id,
            categoryId: item.categoryId,
            name: item.name,
            description: item.description,
            imageUrl: item.imageUrl,
            price: item.price,
            stationType: item.stationType,
            stockItemId: item.stockItemId,
            stockDeductionQty: item.stockDeductionQty,
            isAvailable: !item.isAvailable,
            isActive: item.isActive,
          );

      if (!mounted) return;
      AppToast.success(
        context,
        !item.isAvailable
            ? 'Menu tersedia kembali.'
            : 'Menu ditutup sementara.',
      );
      _refresh();
    } on DioException catch (error) {
      if (!mounted) return;
      AppToast.error(
        context,
        masterDataDioMessage(error, 'Gagal memperbarui status menu.'),
      );
    }
  }
}

class _MenuPayload {
  const _MenuPayload({
    required this.menus,
    required this.categories,
    required this.ingredients,
  });

  final List<ManageMenuItem> menus;
  final List<MenuCategoryItem> categories;
  final List<ManageIngredientItem> ingredients;
}

class _EditableMenuOption {
  const _EditableMenuOption({
    this.id,
    this.stockItemId,
    this.stockItemName,
    this.stockItemUnit,
    required this.stockDeductionQty,
    required this.isStockAvailable,
    required this.name,
    required this.priceDelta,
    required this.isAvailable,
    required this.isActive,
    required this.sortOrder,
  });

  final int? id;
  final int? stockItemId;
  final String? stockItemName;
  final String? stockItemUnit;
  final double stockDeductionQty;
  final bool isStockAvailable;
  final String name;
  final double priceDelta;
  final bool isAvailable;
  final bool isActive;
  final int sortOrder;

  _EditableMenuOption copyWith({
    int? id,
    int? stockItemId,
    String? stockItemName,
    String? stockItemUnit,
    double? stockDeductionQty,
    bool? isStockAvailable,
    String? name,
    double? priceDelta,
    bool? isAvailable,
    bool? isActive,
    int? sortOrder,
  }) {
    return _EditableMenuOption(
      id: id ?? this.id,
      stockItemId: stockItemId ?? this.stockItemId,
      stockItemName: stockItemName ?? this.stockItemName,
      stockItemUnit: stockItemUnit ?? this.stockItemUnit,
      stockDeductionQty: stockDeductionQty ?? this.stockDeductionQty,
      isStockAvailable: isStockAvailable ?? this.isStockAvailable,
      name: name ?? this.name,
      priceDelta: priceDelta ?? this.priceDelta,
      isAvailable: isAvailable ?? this.isAvailable,
      isActive: isActive ?? this.isActive,
      sortOrder: sortOrder ?? this.sortOrder,
    );
  }
}

class _EditableMenuRecipe {
  const _EditableMenuRecipe({
    this.ingredientId,
    this.ingredientName,
    this.ingredientUnit,
    required this.qtyPerPortion,
  });

  final int? ingredientId;
  final String? ingredientName;
  final String? ingredientUnit;
  final double qtyPerPortion;

  _EditableMenuRecipe copyWith({
    int? ingredientId,
    String? ingredientName,
    String? ingredientUnit,
    double? qtyPerPortion,
  }) {
    return _EditableMenuRecipe(
      ingredientId: ingredientId ?? this.ingredientId,
      ingredientName: ingredientName ?? this.ingredientName,
      ingredientUnit: ingredientUnit ?? this.ingredientUnit,
      qtyPerPortion: qtyPerPortion ?? this.qtyPerPortion,
    );
  }
}

class _MenuOptionsEditor extends StatelessWidget {
  const _MenuOptionsEditor({
    required this.ingredients,
    required this.options,
    required this.onChanged,
  });

  final List<ManageIngredientItem> ingredients;
  final List<_EditableMenuOption> options;
  final ValueChanged<List<_EditableMenuOption>> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFFFFCF1),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: const Color(0xFFFFE8A3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Pilihan Menu',
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        color: const Color(0xFF004B36),
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Contoh: dada, paha atas, paha bawah, sayap.',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: const Color(0xFF6E776C),
                        height: 1.45,
                      ),
                    ),
                  ],
                ),
              ),
              OutlinedButton.icon(
                onPressed: () {
                  final next = [...options];
                  next.add(
                    _EditableMenuOption(
                      stockDeductionQty: 1,
                      isStockAvailable: true,
                      name: '',
                      priceDelta: 0,
                      isAvailable: true,
                      isActive: true,
                      sortOrder: next.length,
                    ),
                  );
                  onChanged(next);
                },
                icon: const Icon(HeroiconsOutline.plus, size: 16),
                label: const Text('Tambah'),
              ),
            ],
          ),
          if (options.isEmpty) ...[
            const SizedBox(height: 12),
            const Text(
              'Belum ada pilihan. Menu akan dipesan tanpa varian khusus.',
            ),
          ] else ...[
            const SizedBox(height: 12),
            ...options.asMap().entries.map((entry) {
              final index = entry.key;
              final option = entry.value;

              return Padding(
                padding: EdgeInsets.only(
                  bottom: index == options.length - 1 ? 0 : 12,
                ),
                child: _MenuOptionEditorCard(
                  ingredients: ingredients,
                  option: option,
                  label: 'Pilihan ${index + 1}',
                  onChanged: (nextOption) {
                    final next = [...options];
                    next[index] = nextOption.copyWith(sortOrder: index);
                    onChanged(next);
                  },
                  onDelete: () {
                    final next = [...options]..removeAt(index);
                    onChanged(next);
                  },
                ),
              );
            }),
          ],
        ],
      ),
    );
  }
}

class _MenuRecipeEditor extends StatelessWidget {
  const _MenuRecipeEditor({
    required this.ingredients,
    required this.recipes,
    required this.isDisabled,
    required this.onChanged,
  });

  final List<ManageIngredientItem> ingredients;
  final List<_EditableMenuRecipe> recipes;
  final bool isDisabled;
  final ValueChanged<List<_EditableMenuRecipe>> onChanged;

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: isDisabled ? 0.6 : 1,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: const Color(0xFFFFFCF1),
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: const Color(0xFFFFE8A3)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Resep / BOM Menu',
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          color: const Color(0xFF004B36),
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        isDisabled
                            ? 'Nonaktif saat menu memakai stok tunggal.'
                            : 'Gunakan jika 1 porsi menu mengurangi beberapa bahan baku sekaligus.',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: const Color(0xFF6E776C),
                          height: 1.45,
                        ),
                      ),
                    ],
                  ),
                ),
                OutlinedButton.icon(
                  onPressed: isDisabled
                      ? null
                      : () {
                          final next = [...recipes];
                          next.add(const _EditableMenuRecipe(qtyPerPortion: 1));
                          onChanged(next);
                        },
                  icon: const Icon(HeroiconsOutline.plus, size: 16),
                  label: const Text('Tambah Bahan'),
                ),
              ],
            ),
            if (recipes.isEmpty) ...[
              const SizedBox(height: 12),
              const Text('Belum ada bahan pada resep menu ini.'),
            ] else ...[
              const SizedBox(height: 12),
              ...recipes.asMap().entries.map((entry) {
                final index = entry.key;
                final recipe = entry.value;

                return Padding(
                  padding: EdgeInsets.only(
                    bottom: index == recipes.length - 1 ? 0 : 12,
                  ),
                  child: _MenuRecipeEditorCard(
                    ingredients: ingredients,
                    recipe: recipe,
                    isDisabled: isDisabled,
                    label: 'Bahan ${index + 1}',
                    onChanged: (nextRecipe) {
                      final next = [...recipes];
                      next[index] = nextRecipe;
                      onChanged(next);
                    },
                    onDelete: () {
                      final next = [...recipes]..removeAt(index);
                      onChanged(next);
                    },
                  ),
                );
              }),
            ],
          ],
        ),
      ),
    );
  }
}

class _MenuOptionEditorCard extends StatefulWidget {
  const _MenuOptionEditorCard({
    required this.ingredients,
    required this.option,
    required this.label,
    required this.onChanged,
    required this.onDelete,
  });

  final List<ManageIngredientItem> ingredients;
  final _EditableMenuOption option;
  final String label;
  final ValueChanged<_EditableMenuOption> onChanged;
  final VoidCallback onDelete;

  @override
  State<_MenuOptionEditorCard> createState() => _MenuOptionEditorCardState();
}

class _MenuOptionEditorCardState extends State<_MenuOptionEditorCard> {
  late final TextEditingController _nameController;
  late final TextEditingController _priceController;
  late final TextEditingController _stockQtyController;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.option.name);
    _priceController = TextEditingController(
      text: widget.option.priceDelta <= 0
          ? ''
          : formatIndonesianNumber(widget.option.priceDelta),
    );
    _stockQtyController = TextEditingController(
      text: formatIndonesianNumber(widget.option.stockDeductionQty),
    );
  }

  @override
  void didUpdateWidget(covariant _MenuOptionEditorCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.option.name != widget.option.name &&
        _nameController.text != widget.option.name) {
      _nameController.text = widget.option.name;
    }
    final nextPriceText = widget.option.priceDelta <= 0
        ? ''
        : formatIndonesianNumber(widget.option.priceDelta);
    if (oldWidget.option.priceDelta != widget.option.priceDelta &&
        _priceController.text != nextPriceText) {
      _priceController.text = nextPriceText;
    }
    final nextStockQtyText = formatIndonesianNumber(
      widget.option.stockDeductionQty,
    );
    if (oldWidget.option.stockDeductionQty != widget.option.stockDeductionQty &&
        _stockQtyController.text != nextStockQtyText) {
      _stockQtyController.text = nextStockQtyText;
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _priceController.dispose();
    _stockQtyController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFFFE8A3)),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  widget.label,
                  style: Theme.of(context).textTheme.labelLarge?.copyWith(
                    color: const Color(0xFF004B36),
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              IconButton(
                onPressed: widget.onDelete,
                icon: const Icon(
                  HeroiconsOutline.trash,
                  color: Color(0xFFA94438),
                ),
              ),
            ],
          ),
          TextFormField(
            controller: _nameController,
            decoration: const InputDecoration(labelText: 'Nama pilihan'),
            onChanged: (value) =>
                widget.onChanged(widget.option.copyWith(name: value)),
          ),
          const SizedBox(height: 10),
          TextFormField(
            controller: _priceController,
            decoration: const InputDecoration(
              labelText: 'Tambahan harga',
              hintText: 'Kosongkan jika tidak ada tambahan',
            ),
            keyboardType: TextInputType.number,
            inputFormatters: [IndonesianNumberInputFormatter()],
            onChanged: (value) => widget.onChanged(
              widget.option.copyWith(priceDelta: parseIndonesianNumber(value)),
            ),
          ),
          const SizedBox(height: 10),
          DropdownButtonFormField<int?>(
            initialValue: widget.option.stockItemId,
            decoration: const InputDecoration(labelText: 'Stok varian terkait'),
            items: [
              const DropdownMenuItem<int?>(
                value: null,
                child: Text('Tidak ditautkan'),
              ),
              ...widget.ingredients.map(
                (stockItem) => DropdownMenuItem<int?>(
                  value: stockItem.id,
                  child: Text(
                    '${stockItem.name} • ${formatIndonesianNumber(stockItem.currentStock, decimalDigits: 2)} ${stockItem.unit}',
                  ),
                ),
              ),
            ],
            onChanged: (value) {
              final stockItem = widget.ingredients
                  .where((item) => item.id == value)
                  .firstOrNull;
              widget.onChanged(
                widget.option.copyWith(
                  stockItemId: value,
                  stockItemName: stockItem?.name,
                  stockItemUnit: stockItem?.unit,
                  stockDeductionQty: value == null
                      ? 1
                      : widget.option.stockDeductionQty,
                ),
              );
            },
          ),
          const SizedBox(height: 10),
          TextFormField(
            controller: _stockQtyController,
            decoration: const InputDecoration(
              labelText: 'Pemakaian stok varian',
            ),
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [
              IndonesianNumberInputFormatter(allowDecimal: true),
            ],
            onChanged: (value) => widget.onChanged(
              widget.option.copyWith(
                stockDeductionQty: parseIndonesianNumber(value),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Tersedia'),
                  value: widget.option.isAvailable,
                  onChanged: (value) => widget.onChanged(
                    widget.option.copyWith(isAvailable: value),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Aktif'),
                  value: widget.option.isActive,
                  onChanged: (value) =>
                      widget.onChanged(widget.option.copyWith(isActive: value)),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MenuRecipeEditorCard extends StatefulWidget {
  const _MenuRecipeEditorCard({
    required this.ingredients,
    required this.recipe,
    required this.isDisabled,
    required this.label,
    required this.onChanged,
    required this.onDelete,
  });

  final List<ManageIngredientItem> ingredients;
  final _EditableMenuRecipe recipe;
  final bool isDisabled;
  final String label;
  final ValueChanged<_EditableMenuRecipe> onChanged;
  final VoidCallback onDelete;

  @override
  State<_MenuRecipeEditorCard> createState() => _MenuRecipeEditorCardState();
}

class _MenuRecipeEditorCardState extends State<_MenuRecipeEditorCard> {
  late final TextEditingController _qtyController;

  @override
  void initState() {
    super.initState();
    _qtyController = TextEditingController(
      text: formatIndonesianNumber(widget.recipe.qtyPerPortion),
    );
  }

  @override
  void didUpdateWidget(covariant _MenuRecipeEditorCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    final nextText = formatIndonesianNumber(widget.recipe.qtyPerPortion);
    if (oldWidget.recipe.qtyPerPortion != widget.recipe.qtyPerPortion &&
        _qtyController.text != nextText) {
      _qtyController.text = nextText;
    }
  }

  @override
  void dispose() {
    _qtyController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFFFE8A3)),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  widget.label,
                  style: Theme.of(context).textTheme.labelLarge?.copyWith(
                    color: const Color(0xFF004B36),
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              IconButton(
                onPressed: widget.onDelete,
                icon: const Icon(
                  HeroiconsOutline.trash,
                  color: Color(0xFFA94438),
                ),
              ),
            ],
          ),
          DropdownButtonFormField<int?>(
            initialValue: widget.recipe.ingredientId,
            decoration: const InputDecoration(labelText: 'Bahan baku'),
            items: widget.ingredients
                .map(
                  (ingredient) => DropdownMenuItem<int?>(
                    value: ingredient.id,
                    child: Text(
                      '${ingredient.name} • ${formatIndonesianNumber(ingredient.currentStock, decimalDigits: 2)} ${ingredient.unit}',
                    ),
                  ),
                )
                .toList(),
            onChanged: widget.isDisabled
                ? null
                : (value) {
                    final ingredient = widget.ingredients
                        .where((item) => item.id == value)
                        .firstOrNull;
                    widget.onChanged(
                      widget.recipe.copyWith(
                        ingredientId: value,
                        ingredientName: ingredient?.name,
                        ingredientUnit: ingredient?.unit,
                      ),
                    );
                  },
          ),
          const SizedBox(height: 10),
          TextFormField(
            controller: _qtyController,
            decoration: InputDecoration(
              labelText: widget.recipe.ingredientUnit == null
                  ? 'Pemakaian per porsi'
                  : 'Pemakaian per porsi (${widget.recipe.ingredientUnit})',
            ),
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [
              IndonesianNumberInputFormatter(allowDecimal: true),
            ],
            onChanged: widget.isDisabled
                ? null
                : (value) => widget.onChanged(
                    widget.recipe.copyWith(
                      qtyPerPortion: parseIndonesianNumber(value),
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

class _MenuFilterPanel extends StatelessWidget {
  const _MenuFilterPanel({
    required this.searchController,
    required this.categories,
    required this.selectedCategory,
    required this.onSearchChanged,
    required this.onCategorySelected,
    required this.onReset,
  });

  final TextEditingController searchController;
  final List<String> categories;
  final String selectedCategory;
  final VoidCallback onSearchChanged;
  final ValueChanged<String> onCategorySelected;
  final VoidCallback onReset;

  @override
  Widget build(BuildContext context) {
    final hasFilter =
        selectedCategory != 'Semua' || searchController.text.trim().isNotEmpty;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: const Color(0xFFFFE8A3)),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF004B36).withValues(alpha: 0.05),
            blurRadius: 18,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Cari & filter menu',
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
              color: const Color(0xFF004B36),
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: searchController,
            onChanged: (_) => onSearchChanged(),
            textInputAction: TextInputAction.search,
            decoration: const InputDecoration(
              hintText: 'Cari nama menu, SKU, kategori, atau deskripsi',
              prefixIcon: Icon(HeroiconsOutline.magnifyingGlass),
            ),
          ),
          const SizedBox(height: 14),
          SizedBox(
            height: 44,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: categories.length,
              separatorBuilder: (_, _) => const SizedBox(width: 10),
              itemBuilder: (context, index) {
                final category = categories[index];
                final selected = category == selectedCategory;

                return InkWell(
                  borderRadius: BorderRadius.circular(999),
                  onTap: () => onCategorySelected(category),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: selected ? const Color(0xFF0D6B3A) : Colors.white,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: selected
                            ? const Color(0xFF0D6B3A)
                            : const Color(0xFFFFE8A3),
                      ),
                    ),
                    child: Center(
                      child: Text(
                        category,
                        style: Theme.of(context).textTheme.labelLarge?.copyWith(
                          color: selected
                              ? Colors.white
                              : const Color(0xFF004B36),
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          if (hasFilter) ...[
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: onReset,
                icon: const Icon(HeroiconsOutline.arrowPath, size: 16),
                label: const Text('Reset'),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _ManageMenuCard extends StatelessWidget {
  const _ManageMenuCard({
    required this.item,
    required this.onEdit,
    required this.onToggleAvailability,
    required this.onDelete,
  });

  final ManageMenuItem item;
  final VoidCallback onEdit;
  final VoidCallback onToggleAvailability;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(28),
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
                _MenuImagePreview(
                  imageUrl: item.imageUrl,
                  width: 84,
                  height: 84,
                  borderRadius: BorderRadius.circular(20),
                ),
                const SizedBox(width: 14),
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
                        item.sku,
                        style: Theme.of(context).textTheme.labelLarge?.copyWith(
                          color: const Color(0xFF6E776C),
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        _currency(item.price),
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          color: const Color(0xFFE3B51C),
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Text(
              item.categoryName,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: const Color(0xFF004B36),
                fontWeight: FontWeight.w700,
              ),
            ),
            if (item.description != null &&
                item.description!.trim().isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                item.description!,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: const Color(0xFF6E776C),
                  height: 1.45,
                ),
              ),
            ],
            const SizedBox(height: 14),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _badge(
                  item.stationType == 'BAR' ? 'Bar' : 'Dapur',
                  const Color(0xFF004B36),
                ),
                _badge(
                  item.stockItemName == null
                      ? 'Tanpa stok terkait'
                      : '${item.stockItemName} • ${formatIndonesianNumber(item.stockDeductionQty, decimalDigits: 2)} ${item.stockItemUnit ?? ''}',
                  item.stockItemName == null
                      ? const Color(0xFF6E776C)
                      : const Color(0xFFE3B51C),
                ),
                _badge(
                  item.isAvailable ? 'Tersedia' : 'Tidak tersedia',
                  item.isAvailable
                      ? const Color(0xFF0D6B3A)
                      : const Color(0xFFA94438),
                ),
                _badge(
                  item.isStockAvailable ? 'Stok aman' : 'Stok habis',
                  item.isStockAvailable
                      ? const Color(0xFF0D6B3A)
                      : const Color(0xFFA94438),
                ),
                _badge(
                  item.isActive ? 'Aktif' : 'Nonaktif',
                  item.isActive
                      ? const Color(0xFF0D6B3A)
                      : const Color(0xFFA94438),
                ),
                if (item.options.isNotEmpty)
                  _badge(
                    '${item.options.length} pilihan',
                    const Color(0xFF004B36),
                  ),
              ],
            ),
            const SizedBox(height: 14),
            if (item.options.isNotEmpty) ...[
              Text(
                'Pilihan menu',
                style: Theme.of(context).textTheme.labelLarge?.copyWith(
                  color: const Color(0xFF004B36),
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: item.options
                    .map(
                      (option) => _badge(
                        option.priceDelta > 0
                            ? '${option.name} (+${formatIndonesianNumber(option.priceDelta)})'
                            : option.name,
                        option.canOrder
                            ? const Color(0xFF0D6B3A)
                            : const Color(0xFFA94438),
                      ),
                    )
                    .toList(),
              ),
              const SizedBox(height: 14),
            ],
            LayoutBuilder(
              builder: (context, constraints) {
                final buttonWidth = constraints.maxWidth >= 420
                    ? (constraints.maxWidth - 20) / 3
                    : constraints.maxWidth >= 280
                    ? (constraints.maxWidth - 10) / 2
                    : constraints.maxWidth;

                return Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    SizedBox(
                      width: buttonWidth,
                      child: FilledButton.icon(
                        onPressed: onToggleAvailability,
                        icon: Icon(
                          item.isAvailable
                              ? HeroiconsOutline.pauseCircle
                              : HeroiconsOutline.playCircle,
                          size: 18,
                        ),
                        label: Text(item.isAvailable ? 'Tutup' : 'Buka'),
                        style: FilledButton.styleFrom(
                          backgroundColor: item.isAvailable
                              ? const Color(0xFFFFF3E0)
                              : const Color(0xFFE8F5EC),
                          foregroundColor: item.isAvailable
                              ? const Color(0xFFA94438)
                              : const Color(0xFF0D6B3A),
                        ),
                      ),
                    ),
                    SizedBox(
                      width: buttonWidth,
                      child: OutlinedButton.icon(
                        onPressed: onEdit,
                        icon: const Icon(
                          HeroiconsOutline.pencilSquare,
                          size: 18,
                        ),
                        label: const Text('Ubah'),
                      ),
                    ),
                    SizedBox(
                      width: buttonWidth,
                      child: OutlinedButton.icon(
                        onPressed: onDelete,
                        icon: const Icon(HeroiconsOutline.trash, size: 18),
                        label: const Text('Hapus'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: const Color(0xFFA94438),
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ],
        ),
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

class _MenuImagePickerField extends StatelessWidget {
  const _MenuImagePickerField({
    required this.imageUrl,
    required this.onPick,
    required this.onRemove,
  });

  final String? imageUrl;
  final Future<void> Function() onPick;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFFFFCF1),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFFFE8A3)),
      ),
      child: Row(
        children: [
          _MenuImagePreview(
            imageUrl: imageUrl,
            width: 76,
            height: 76,
            borderRadius: BorderRadius.circular(18),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Foto Menu',
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: const Color(0xFF004B36),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  imageUrl == null
                      ? 'Tambahkan foto agar kartu menu lebih menarik saat dipilih kasir.'
                      : 'Foto sudah dipilih dan siap disimpan ke data menu.',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: const Color(0xFF6E776C),
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    FilledButton.tonalIcon(
                      onPressed: onPick,
                      icon: Icon(
                        imageUrl == null
                            ? HeroiconsOutline.photo
                            : HeroiconsOutline.arrowPathRoundedSquare,
                        size: 18,
                      ),
                      label: Text(
                        imageUrl == null ? 'Pilih Foto' : 'Ganti Foto',
                      ),
                    ),
                    if (onRemove != null)
                      TextButton.icon(
                        onPressed: onRemove,
                        icon: const Icon(HeroiconsOutline.trash, size: 18),
                        label: const Text('Hapus'),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MenuImagePreview extends StatelessWidget {
  const _MenuImagePreview({
    required this.imageUrl,
    required this.width,
    required this.height,
    required this.borderRadius,
  });

  final String? imageUrl;
  final double width;
  final double height;
  final BorderRadius borderRadius;

  @override
  Widget build(BuildContext context) {
    final source = imageUrl?.trim();

    return Container(
      width: width,
      height: height,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: borderRadius,
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0x140D6B3A), Color(0x26E3B51C)],
        ),
      ),
      child: source == null || source.isEmpty
          ? const _MenuPlaceholderImage()
          : _buildImage(source),
    );
  }

  Widget _buildImage(String source) {
    if (source.startsWith('data:')) {
      final bytes = _decodeDataUrl(source);
      if (bytes != null) {
        return Image.memory(bytes, fit: BoxFit.cover);
      }
    }

    return Image.network(
      source,
      fit: BoxFit.cover,
      errorBuilder: (_, _, _) => const _MenuPlaceholderImage(),
    );
  }
}

class _MenuPlaceholderImage extends StatelessWidget {
  const _MenuPlaceholderImage();

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: Icon(HeroiconsOutline.photo, color: Color(0xFF0D6B3A), size: 28),
    );
  }
}

String _currency(double value) {
  return formatRupiah(value);
}

Uint8List? _decodeDataUrl(String value) {
  final separatorIndex = value.indexOf(',');
  if (separatorIndex < 0 || separatorIndex == value.length - 1) {
    return null;
  }

  try {
    return base64Decode(value.substring(separatorIndex + 1));
  } catch (_) {
    return null;
  }
}

extension<T> on Iterable<T> {
  T? get firstOrNull => isEmpty ? null : first;
}
