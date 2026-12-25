import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:heroicons_flutter/heroicons_flutter.dart';
import 'package:restopos_mobile/app/widgets/app_back_button.dart';
import 'package:restopos_mobile/app/widgets/app_toast.dart';
import 'package:restopos_mobile/app/widgets/responsive_content.dart';
import 'package:restopos_mobile/app/widgets/swipe_back_wrapper.dart';
import 'package:restopos_mobile/features/settings/data/master_data_repository.dart';
import 'package:restopos_mobile/features/settings/presentation/master_data_shared.dart';

class MasterDataCategoriesScreen extends ConsumerStatefulWidget {
  const MasterDataCategoriesScreen({super.key});

  @override
  ConsumerState<MasterDataCategoriesScreen> createState() =>
      _MasterDataCategoriesScreenState();
}

class _MasterDataCategoriesScreenState
    extends ConsumerState<MasterDataCategoriesScreen> {
  late Future<List<MenuCategoryItem>> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<List<MenuCategoryItem>> _load() {
    return ref.read(masterDataRepositoryProvider).fetchCategories();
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
          title: const Text('Kategori Menu'),
          actions: [
            IconButton(
              tooltip: 'Atur urutan filter menu',
              onPressed: _showReorderSheet,
              icon: const Icon(Icons.sort),
            ),
          ],
        ),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: () => _showForm(),
          icon: const Icon(HeroiconsOutline.plus),
          label: const Text('Tambah Kategori'),
        ),
        body: FutureBuilder<List<MenuCategoryItem>>(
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

            final items = snapshot.data ?? const [];

            return RefreshIndicator(
              onRefresh: () async => _refresh(),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(0, 8, 0, 24),
                children: [
                  ResponsiveContent(
                    horizontalPadding: horizontalPadding,
                    child: const MasterDataHeaderCard(
                      title: 'Kelola Kategori Menu',
                      subtitle:
                          'Kelompokkan menu dan atur urutan filter di pesanan.',
                    ),
                  ),
                  const SizedBox(height: 18),
                  ResponsiveContent(
                    horizontalPadding: horizontalPadding,
                    child: items.isEmpty
                        ? const MasterDataEmptyState(
                            message: 'Belum ada kategori menu.',
                          )
                        : LayoutBuilder(
                            builder: (context, constraints) {
                              final width = constraints.maxWidth;
                              final crossAxisCount = width >= 1180
                                  ? 3
                                  : width >= 760
                                  ? 2
                                  : 1;
                              final mainAxisExtent = width >= 1180
                                  ? 186.0
                                  : width >= 760
                                  ? 178.0
                                  : 172.0;

                              if (crossAxisCount == 1) {
                                return Column(
                                  children: [
                                    for (
                                      var index = 0;
                                      index < items.length;
                                      index++
                                    ) ...[
                                      MasterDataCard(
                                        title: items[index].name,
                                        subtitle:
                                            'Urutan ${items[index].sortOrder} • ${items[index].menuCount} menu terhubung',
                                        badges: [
                                          MasterDataBadgeData(
                                            items[index].stationType == 'BAR'
                                                ? 'Bar'
                                                : 'Dapur',
                                            const Color(0xFF004B36),
                                          ),
                                          MasterDataBadgeData(
                                            items[index].isActive
                                                ? 'Aktif'
                                                : 'Nonaktif',
                                            items[index].isActive
                                                ? const Color(0xFF0D6B3A)
                                                : const Color(0xFFA94438),
                                          ),
                                        ],
                                        onEdit: () =>
                                            _showForm(item: items[index]),
                                        onDelete: () => _delete(items[index]),
                                      ),
                                      if (index < items.length - 1)
                                        const SizedBox(height: 14),
                                    ],
                                  ],
                                );
                              }

                              return GridView.builder(
                                shrinkWrap: true,
                                physics: const NeverScrollableScrollPhysics(),
                                itemCount: items.length,
                                gridDelegate:
                                    SliverGridDelegateWithFixedCrossAxisCount(
                                      crossAxisCount: crossAxisCount,
                                      crossAxisSpacing: 14,
                                      mainAxisSpacing: 14,
                                      mainAxisExtent: mainAxisExtent,
                                    ),
                                itemBuilder: (context, index) {
                                  final item = items[index];
                                  return MasterDataCard(
                                    title: item.name,
                                    subtitle:
                                        'Urutan ${item.sortOrder} • ${item.menuCount} menu terhubung',
                                    badges: [
                                      MasterDataBadgeData(
                                        item.stationType == 'BAR'
                                            ? 'Bar'
                                            : 'Dapur',
                                        const Color(0xFF004B36),
                                      ),
                                      MasterDataBadgeData(
                                        item.isActive ? 'Aktif' : 'Nonaktif',
                                        item.isActive
                                            ? const Color(0xFF0D6B3A)
                                            : const Color(0xFFA94438),
                                      ),
                                    ],
                                    onEdit: () => _showForm(item: item),
                                    onDelete: () => _delete(item),
                                  );
                                },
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

  Future<void> _showReorderSheet() async {
    final parentContext = context;
    late final List<MenuCategoryItem> loadedItems;
    try {
      loadedItems = await _load();
    } on DioException catch (error) {
      if (!mounted) return;
      AppToast.error(
        context,
        masterDataDioMessage(error, 'Gagal memuat kategori menu.'),
      );
      return;
    }

    if (!mounted) return;
    if (loadedItems.isEmpty) {
      AppToast.info(context, 'Belum ada kategori menu untuk diurutkan.');
      return;
    }

    final items = [...loadedItems];
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        var submitting = false;
        return StatefulBuilder(
          builder: (context, setSheetState) {
            return SafeArea(
              top: false,
              child: Container(
                height: MediaQuery.sizeOf(context).height * 0.78,
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
                decoration: const BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Atur Urutan Filter Menu',
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 6),
                    const Text('Seret kategori untuk mengubah posisinya.'),
                    const SizedBox(height: 14),
                    Expanded(
                      child: ReorderableListView.builder(
                        itemCount: items.length,
                        buildDefaultDragHandles: false,
                        onReorder: (oldIndex, newIndex) {
                          if (newIndex > oldIndex) newIndex--;
                          setSheetState(() {
                            final item = items.removeAt(oldIndex);
                            items.insert(newIndex, item);
                          });
                        },
                        itemBuilder: (context, index) {
                          final item = items[index];
                          return Card(
                            key: ValueKey(item.id),
                            margin: const EdgeInsets.only(bottom: 8),
                            child: ListTile(
                              leading: CircleAvatar(
                                child: Text('${index + 1}'),
                              ),
                              title: Text(item.name),
                              subtitle: Text(
                                item.stationType == 'BAR' ? 'Bar' : 'Dapur',
                              ),
                              trailing: ReorderableDragStartListener(
                                index: index,
                                child: const Padding(
                                  padding: EdgeInsets.all(8),
                                  child: Icon(Icons.drag_handle),
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: submitting
                            ? null
                            : () async {
                                setSheetState(() => submitting = true);
                                try {
                                  await ref
                                      .read(masterDataRepositoryProvider)
                                      .reorderCategories(items);
                                  if (sheetContext.mounted) {
                                    Navigator.of(sheetContext).pop(true);
                                  }
                                } on DioException catch (error) {
                                  if (parentContext.mounted) {
                                    AppToast.error(
                                      parentContext,
                                      masterDataDioMessage(
                                        error,
                                        'Gagal menyimpan urutan kategori.',
                                      ),
                                    );
                                    _refresh();
                                  }
                                  if (sheetContext.mounted) {
                                    setSheetState(() => submitting = false);
                                  }
                                }
                              },
                        icon: submitting
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.save_outlined),
                        label: Text(
                          submitting ? 'Menyimpan...' : 'Simpan Urutan',
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );

    if (saved == true && mounted) {
      AppToast.success(parentContext, 'Urutan filter menu berhasil disimpan.');
      _refresh();
    }
  }

  Future<void> _showForm({MenuCategoryItem? item}) async {
    final parentContext = context;
    final nameController = TextEditingController(text: item?.name ?? '');
    final sortController = TextEditingController(
      text: '${item?.sortOrder ?? 0}',
    );
    var stationType = item?.stationType ?? 'KITCHEN';
    var isActive = item?.isActive ?? true;
    final formKey = GlobalKey<FormState>();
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
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item == null ? 'Tambah Kategori' : 'Ubah Kategori',
                          style: Theme.of(context).textTheme.titleLarge
                              ?.copyWith(fontWeight: FontWeight.w800),
                        ),
                        const SizedBox(height: 16),
                        TextFormField(
                          controller: nameController,
                          decoration: const InputDecoration(
                            labelText: 'Nama Kategori',
                          ),
                          validator: (value) =>
                              (value == null || value.trim().isEmpty)
                              ? 'Nama wajib diisi.'
                              : null,
                        ),
                        const SizedBox(height: 12),
                        DropdownButtonFormField<String>(
                          initialValue: stationType,
                          items: const [
                            DropdownMenuItem(
                              value: 'KITCHEN',
                              child: Text('Dapur'),
                            ),
                            DropdownMenuItem(value: 'BAR', child: Text('Bar')),
                          ],
                          onChanged: (value) {
                            if (value == null) return;
                            setModalState(() => stationType = value);
                          },
                          decoration: const InputDecoration(
                            labelText: 'Bagian Proses',
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: sortController,
                          decoration: const InputDecoration(
                            labelText: 'Urutan',
                          ),
                          keyboardType: TextInputType.number,
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                          ],
                          validator: (value) =>
                              int.tryParse((value ?? '').trim()) == null
                              ? 'Urutan harus angka.'
                              : null,
                        ),
                        const SizedBox(height: 12),
                        SwitchListTile.adaptive(
                          value: isActive,
                          onChanged: (value) =>
                              setModalState(() => isActive = value),
                          contentPadding: EdgeInsets.zero,
                          title: const Text('Kategori aktif'),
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
                                      final sortOrder = int.parse(
                                        sortController.text.trim(),
                                      );
                                      if (item == null) {
                                        await repo.createCategory(
                                          name: nameController.text.trim(),
                                          stationType: stationType,
                                          sortOrder: sortOrder,
                                          isActive: isActive,
                                        );
                                      } else {
                                        await repo.updateCategory(
                                          id: item.id,
                                          name: nameController.text.trim(),
                                          stationType: stationType,
                                          sortOrder: sortOrder,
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
                                            ? 'Kategori berhasil ditambahkan.'
                                            : 'Kategori berhasil diperbarui.',
                                      );
                                      _refresh();
                                    } on DioException catch (error) {
                                      if (!mounted || !parentContext.mounted) {
                                        return;
                                      }
                                      AppToast.error(
                                        parentContext,
                                        masterDataDioMessage(
                                          error,
                                          'Gagal menyimpan kategori.',
                                        ),
                                      );
                                    } finally {
                                      setModalState(() => submitting = false);
                                    }
                                  },
                            child: Text(
                              item == null
                                  ? 'Simpan Kategori'
                                  : 'Simpan Perubahan',
                            ),
                          ),
                        ),
                      ],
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

  Future<void> _delete(MenuCategoryItem item) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Hapus kategori'),
        content: Text('Hapus kategori ${item.name}?'),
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
      await ref.read(masterDataRepositoryProvider).deleteCategory(item.id);
      if (!mounted) return;
      AppToast.success(context, 'Kategori berhasil dihapus.');
      _refresh();
    } on DioException catch (error) {
      if (!mounted) return;
      AppToast.error(
        context,
        masterDataDioMessage(error, 'Gagal menghapus kategori.'),
      );
    }
  }
}
