import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:heroicons_flutter/heroicons_flutter.dart';
import 'package:restopos_mobile/app/widgets/app_back_button.dart';
import 'package:restopos_mobile/app/widgets/app_toast.dart';
import 'package:restopos_mobile/app/widgets/responsive_content.dart';
import 'package:restopos_mobile/app/widgets/swipe_back_wrapper.dart';
import 'package:restopos_mobile/features/settings/data/master_data_repository.dart';
import 'package:restopos_mobile/features/settings/presentation/master_data_shared.dart';

class MasterDataCustomersScreen extends ConsumerStatefulWidget {
  const MasterDataCustomersScreen({super.key});

  @override
  ConsumerState<MasterDataCustomersScreen> createState() =>
      _MasterDataCustomersScreenState();
}

class _MasterDataCustomersScreenState
    extends ConsumerState<MasterDataCustomersScreen> {
  late Future<List<ManageCustomerItem>> _future;
  final _searchController = TextEditingController();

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

  Future<List<ManageCustomerItem>> _load() {
    return ref
        .read(masterDataRepositoryProvider)
        .fetchCustomers(search: _searchController.text);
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
          title: const Text('Data Pelanggan'),
        ),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: () => _showForm(),
          icon: const Icon(HeroiconsOutline.plus),
          label: const Text('Tambah Pelanggan'),
        ),
        body: FutureBuilder<List<ManageCustomerItem>>(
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
                      title: 'Kelola Data Pelanggan',
                      subtitle:
                          'Kelola kontak pelanggan dan tinjau riwayat transaksi dari satu halaman.',
                    ),
                  ),
                  const SizedBox(height: 18),
                  ResponsiveContent(
                    horizontalPadding: horizontalPadding,
                    child: TextField(
                      controller: _searchController,
                      textInputAction: TextInputAction.search,
                      onSubmitted: (_) => _refresh(),
                      decoration: InputDecoration(
                        hintText: 'Cari nama atau nomor telepon',
                        prefixIcon: const Icon(
                          HeroiconsOutline.magnifyingGlass,
                        ),
                        suffixIcon: IconButton(
                          onPressed: _refresh,
                          tooltip: 'Cari pelanggan',
                          icon: const Icon(HeroiconsOutline.magnifyingGlass),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  ResponsiveContent(
                    horizontalPadding: horizontalPadding,
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Daftar Pelanggan',
                            style: Theme.of(context).textTheme.titleLarge
                                ?.copyWith(
                                  color: const Color(0xFF004B36),
                                  fontWeight: FontWeight.w800,
                                ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 7,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(
                              0xFF0D6B3A,
                            ).withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            '${items.length} pelanggan',
                            style: const TextStyle(
                              color: Color(0xFF0D6B3A),
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  ResponsiveContent(
                    horizontalPadding: horizontalPadding,
                    child: items.isEmpty
                        ? const MasterDataEmptyState(
                            message: 'Belum ada data pelanggan.',
                          )
                        : LayoutBuilder(
                            builder: (context, constraints) {
                              final columns = constraints.maxWidth >= 1120
                                  ? 3
                                  : constraints.maxWidth >= 700
                                  ? 2
                                  : 1;
                              const spacing = 14.0;
                              final itemWidth =
                                  (constraints.maxWidth -
                                      (spacing * (columns - 1))) /
                                  columns;

                              return Wrap(
                                spacing: spacing,
                                runSpacing: spacing,
                                children: items
                                    .map(
                                      (item) => SizedBox(
                                        width: itemWidth,
                                        child: _CustomerCard(
                                          item: item,
                                          onHistory: () => context.push(
                                            '/settings/master-data/customers/${item.id}/history',
                                          ),
                                          onEdit: () => _showForm(item: item),
                                          onDelete: () => _delete(item),
                                        ),
                                      ),
                                    )
                                    .toList(growable: false),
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

  Future<void> _showForm({ManageCustomerItem? item}) async {
    final parentContext = context;
    final formKey = GlobalKey<FormState>();
    var submitting = false;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        return ModalTextControllerHost(
          initialValues: [
            item?.name ?? '',
            item?.phone ?? '',
            item?.email ?? '',
            item?.notes ?? '',
          ],
          builder: (context, controllers) {
            final nameController = controllers[0];
            final phoneController = controllers[1];
            final emailController = controllers[2];
            final notesController = controllers[3];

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
                      borderRadius: BorderRadius.vertical(
                        top: Radius.circular(28),
                      ),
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
                                    ? 'Tambah Pelanggan'
                                    : 'Ubah Pelanggan',
                                style: Theme.of(context).textTheme.titleLarge
                                    ?.copyWith(fontWeight: FontWeight.w800),
                              ),
                              const SizedBox(height: 16),
                              TextFormField(
                                controller: nameController,
                                decoration: const InputDecoration(
                                  labelText: 'Nama',
                                ),
                                validator: (value) =>
                                    (value == null || value.trim().isEmpty)
                                    ? 'Nama wajib diisi.'
                                    : null,
                              ),
                              const SizedBox(height: 12),
                              TextFormField(
                                controller: phoneController,
                                decoration: const InputDecoration(
                                  labelText: 'Telepon',
                                ),
                              ),
                              const SizedBox(height: 12),
                              TextFormField(
                                controller: emailController,
                                decoration: const InputDecoration(
                                  labelText: 'Email',
                                ),
                              ),
                              const SizedBox(height: 12),
                              TextFormField(
                                controller: notesController,
                                minLines: 2,
                                maxLines: 3,
                                decoration: const InputDecoration(
                                  labelText: 'Catatan',
                                ),
                              ),
                              const SizedBox(height: 16),
                              SizedBox(
                                width: double.infinity,
                                child: FilledButton(
                                  onPressed: submitting
                                      ? null
                                      : () async {
                                          if (!formKey.currentState!
                                              .validate()) {
                                            return;
                                          }

                                          setModalState(
                                            () => submitting = true,
                                          );
                                          try {
                                            final repo = ref.read(
                                              masterDataRepositoryProvider,
                                            );

                                            if (item == null) {
                                              await repo.createCustomer(
                                                name: nameController.text
                                                    .trim(),
                                                phone: phoneController.text
                                                    .trim(),
                                                email: emailController.text
                                                    .trim(),
                                                notes: notesController.text
                                                    .trim(),
                                              );
                                            } else {
                                              await repo.updateCustomer(
                                                id: item.id,
                                                name: nameController.text
                                                    .trim(),
                                                phone: phoneController.text
                                                    .trim(),
                                                email: emailController.text
                                                    .trim(),
                                                notes: notesController.text
                                                    .trim(),
                                                rewardPoints: item.rewardPoints,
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
                                                  ? 'Pelanggan berhasil ditambahkan.'
                                                  : 'Pelanggan berhasil diperbarui.',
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
                                                'Gagal menyimpan pelanggan.',
                                              ),
                                            );
                                          } finally {
                                            setModalState(
                                              () => submitting = false,
                                            );
                                          }
                                        },
                                  child: Text(
                                    item == null
                                        ? 'Simpan Pelanggan'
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
      },
    );
  }

  Future<void> _delete(ManageCustomerItem item) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Hapus pelanggan'),
        content: Text('Hapus data pelanggan ${item.name}?'),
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

    if (confirmed != true) {
      return;
    }

    try {
      await ref.read(masterDataRepositoryProvider).deleteCustomer(item.id);
      if (!mounted) {
        return;
      }
      AppToast.success(context, 'Pelanggan berhasil dihapus.');
      _refresh();
    } on DioException catch (error) {
      if (!mounted) {
        return;
      }
      AppToast.error(
        context,
        masterDataDioMessage(error, 'Gagal menghapus pelanggan.'),
      );
    }
  }
}

class _CustomerCard extends StatelessWidget {
  const _CustomerCard({
    required this.item,
    required this.onHistory,
    required this.onEdit,
    required this.onDelete,
  });

  final ManageCustomerItem item;
  final VoidCallback onHistory;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final contact = [
      if (item.phone?.trim().isNotEmpty == true) item.phone!.trim(),
      if (item.email?.trim().isNotEmpty == true) item.email!.trim(),
    ];

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: const Color(0xFFFFE8A3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: const Color(0xFF0D6B3A).withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: const Icon(
                  HeroiconsOutline.user,
                  color: Color(0xFF0D6B3A),
                ),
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
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        color: const Color(0xFF004B36),
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      contact.isEmpty
                          ? 'Kontak belum dilengkapi'
                          : contact.join(' • '),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: const Color(0xFF6E776C),
                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (item.notes?.trim().isNotEmpty == true) ...[
            const SizedBox(height: 13),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              decoration: BoxDecoration(
                color: const Color(0xFFFFF6D8),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Text(
                item.notes!.trim(),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(
                  context,
                ).textTheme.bodySmall?.copyWith(color: const Color(0xFF596057)),
              ),
            ),
          ],
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: onHistory,
              icon: const Icon(HeroiconsOutline.shoppingCart),
              label: const Text('Riwayat Belanja'),
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(44),
              ),
            ),
          ),
          const SizedBox(height: 9),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: onEdit,
                  icon: const Icon(HeroiconsOutline.pencilSquare),
                  label: const Text('Ubah'),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(42),
                  ),
                ),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: onDelete,
                  icon: const Icon(HeroiconsOutline.trash),
                  label: const Text('Hapus'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFFB43C2D),
                    minimumSize: const Size.fromHeight(42),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
