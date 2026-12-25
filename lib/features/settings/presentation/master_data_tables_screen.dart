import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:heroicons_flutter/heroicons_flutter.dart';
import 'package:restopos_mobile/app/widgets/app_back_button.dart';
import 'package:restopos_mobile/app/widgets/app_toast.dart';
import 'package:restopos_mobile/app/widgets/responsive_content.dart';
import 'package:restopos_mobile/app/widgets/swipe_back_wrapper.dart';
import 'package:restopos_mobile/features/settings/data/master_data_repository.dart';
import 'package:restopos_mobile/features/settings/presentation/master_data_shared.dart';

class MasterDataTablesScreen extends ConsumerStatefulWidget {
  const MasterDataTablesScreen({super.key});

  @override
  ConsumerState<MasterDataTablesScreen> createState() =>
      _MasterDataTablesScreenState();
}

class _MasterDataTablesScreenState
    extends ConsumerState<MasterDataTablesScreen> {
  late Future<List<ManageTableItem>> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<List<ManageTableItem>> _load() {
    return ref.read(masterDataRepositoryProvider).fetchTables();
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
          title: const Text('Data Meja'),
          actions: [
            IconButton(
              tooltip: 'QR Meja',
              onPressed: () => context.push('/settings/master-data/table-qrs'),
              icon: const Icon(HeroiconsOutline.qrCode),
            ),
          ],
        ),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: () => _showForm(),
          icon: const Icon(HeroiconsOutline.plus),
          label: const Text('Tambah Meja'),
        ),
        body: FutureBuilder<List<ManageTableItem>>(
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
                      title: 'Kelola Data Meja',
                      subtitle:
                          'Tambah atau perbarui meja sesuai area operasional restoran.',
                    ),
                  ),
                  const SizedBox(height: 18),
                  ResponsiveContent(
                    horizontalPadding: horizontalPadding,
                    child: items.isEmpty
                        ? const MasterDataEmptyState(
                            message: 'Belum ada data meja.',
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
                                  ? 190.0
                                  : width >= 760
                                  ? 182.0
                                  : 176.0;

                              if (crossAxisCount == 1) {
                                return Column(
                                  children: [
                                    for (
                                      var index = 0;
                                      index < items.length;
                                      index++
                                    ) ...[
                                      MasterDataCard(
                                        title:
                                            '${items[index].code} • ${items[index].name}',
                                        subtitle:
                                            'Kapasitas ${items[index].capacity} kursi'
                                            '${items[index].area == null || items[index].area!.isEmpty ? '' : ' • ${items[index].area}'}',
                                        badges: [
                                          MasterDataBadgeData(
                                            items[index].status,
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
                                    title: '${item.code} • ${item.name}',
                                    subtitle:
                                        'Kapasitas ${item.capacity} kursi'
                                        '${item.area == null || item.area!.isEmpty ? '' : ' • ${item.area}'}',
                                    badges: [
                                      MasterDataBadgeData(
                                        item.status,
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

  Future<void> _showForm({ManageTableItem? item}) async {
    final parentContext = context;
    final nameController = TextEditingController(text: item?.name ?? '');
    final capacityController = TextEditingController(
      text: '${item?.capacity ?? 1}',
    );
    final areaController = TextEditingController(text: item?.area ?? '');
    var status = item?.status ?? 'AVAILABLE';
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
                    child: SingleChildScrollView(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            item == null ? 'Tambah Meja' : 'Ubah Meja',
                            style: Theme.of(context).textTheme.titleLarge
                                ?.copyWith(fontWeight: FontWeight.w800),
                          ),
                          const SizedBox(height: 16),
                          TextFormField(
                            controller: nameController,
                            decoration: const InputDecoration(
                              labelText: 'Nama Meja',
                            ),
                            validator: (value) =>
                                (value == null || value.trim().isEmpty)
                                ? 'Nama wajib diisi.'
                                : null,
                          ),
                          const SizedBox(height: 12),
                          TextFormField(
                            controller: capacityController,
                            decoration: const InputDecoration(
                              labelText: 'Kapasitas',
                            ),
                            keyboardType: TextInputType.number,
                            inputFormatters: [
                              FilteringTextInputFormatter.digitsOnly,
                            ],
                            validator: (value) {
                              final parsed = int.tryParse((value ?? '').trim());
                              if (parsed == null || parsed < 1) {
                                return 'Kapasitas minimal 1.';
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: 12),
                          TextFormField(
                            controller: areaController,
                            decoration: const InputDecoration(
                              labelText: 'Area',
                            ),
                          ),
                          const SizedBox(height: 12),
                          DropdownButtonFormField<String>(
                            initialValue: status,
                            items: const [
                              DropdownMenuItem(
                                value: 'AVAILABLE',
                                child: Text('Tersedia'),
                              ),
                              DropdownMenuItem(
                                value: 'OPEN_BILL',
                                child: Text('Bill Aktif'),
                              ),
                              DropdownMenuItem(
                                value: 'RESERVED',
                                child: Text('Reservasi'),
                              ),
                              DropdownMenuItem(
                                value: 'CLEANING',
                                child: Text('Pembersihan'),
                              ),
                              DropdownMenuItem(
                                value: 'OUT_OF_SERVICE',
                                child: Text('Tidak Aktif'),
                              ),
                            ],
                            onChanged: (value) {
                              if (value == null) return;
                              setModalState(() => status = value);
                            },
                            decoration: const InputDecoration(
                              labelText: 'Status',
                            ),
                          ),
                          const SizedBox(height: 12),
                          SwitchListTile.adaptive(
                            value: isActive,
                            onChanged: (value) =>
                                setModalState(() => isActive = value),
                            contentPadding: EdgeInsets.zero,
                            title: const Text('Aktifkan meja'),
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
                                        final capacity = int.parse(
                                          capacityController.text.trim(),
                                        );

                                        if (item == null) {
                                          await repo.createTable(
                                            name: nameController.text.trim(),
                                            capacity: capacity,
                                            area: areaController.text.trim(),
                                            status: status,
                                            isActive: isActive,
                                          );
                                        } else {
                                          await repo.updateTable(
                                            id: item.id,
                                            code: item.code,
                                            name: nameController.text.trim(),
                                            capacity: capacity,
                                            area: areaController.text.trim(),
                                            status: status,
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
                                              ? 'Meja berhasil ditambahkan.'
                                              : 'Meja berhasil diperbarui.',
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
                                            'Gagal menyimpan meja.',
                                          ),
                                        );
                                      } finally {
                                        setModalState(() => submitting = false);
                                      }
                                    },
                              child: Text(
                                item == null
                                    ? 'Simpan Meja'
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

  Future<void> _delete(ManageTableItem item) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Hapus meja'),
        content: Text('Hapus ${item.code} - ${item.name}?'),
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
      await ref.read(masterDataRepositoryProvider).deleteTable(item.id);
      if (!mounted) return;
      AppToast.success(context, 'Meja berhasil dihapus.');
      _refresh();
    } on DioException catch (error) {
      if (!mounted) return;
      AppToast.error(
        context,
        masterDataDioMessage(error, 'Gagal menghapus meja.'),
      );
    }
  }
}
