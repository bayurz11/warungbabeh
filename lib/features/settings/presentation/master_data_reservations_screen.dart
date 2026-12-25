import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:heroicons_flutter/heroicons_flutter.dart';
import 'package:restopos_mobile/app/utils/indonesian_number.dart';
import 'package:restopos_mobile/app/utils/table_display.dart';
import 'package:restopos_mobile/app/session/access_profile.dart';
import 'package:restopos_mobile/app/session/session_controller.dart';
import 'package:restopos_mobile/app/widgets/app_back_button.dart';
import 'package:restopos_mobile/app/widgets/app_toast.dart';
import 'package:restopos_mobile/app/widgets/responsive_content.dart';
import 'package:restopos_mobile/app/widgets/swipe_back_wrapper.dart';
import 'package:restopos_mobile/features/settings/data/master_data_repository.dart';
import 'package:restopos_mobile/features/settings/presentation/master_data_shared.dart';

class MasterDataReservationsScreen extends ConsumerStatefulWidget {
  const MasterDataReservationsScreen({super.key});

  @override
  ConsumerState<MasterDataReservationsScreen> createState() =>
      _MasterDataReservationsScreenState();
}

class _MasterDataReservationsScreenState
    extends ConsumerState<MasterDataReservationsScreen> {
  late Future<_ReservationFormData> _future;
  String _selectedStatus = 'SEMUA';

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<_ReservationFormData> _load() async {
    final repo = ref.read(masterDataRepositoryProvider);
    final results = await Future.wait<dynamic>([
      repo.fetchReservations(
        status: _selectedStatus == 'SEMUA' ? null : _selectedStatus,
      ),
      repo.fetchCustomers(),
      repo.fetchTables(),
    ]);

    return _ReservationFormData(
      reservations: results[0] as List<ManageReservationItem>,
      customers: results[1] as List<ManageCustomerItem>,
      tables: results[2] as List<ManageTableItem>,
    );
  }

  void _refresh() {
    setState(() {
      _future = _load();
    });
  }

  @override
  Widget build(BuildContext context) {
    final horizontalPadding = ResponsiveContent.horizontalPagePadding(context);
    final accessProfile = AppAccessProfile.fromSession(
      ref.watch(sessionControllerProvider).session,
    );

    return SwipeBackWrapper(
      fallbackRoute: '/settings/master-data',
      child: Scaffold(
        appBar: AppBar(
          automaticallyImplyLeading: false,
          leading: const AppTopBackButton(
            fallbackRoute: '/settings/master-data',
          ),
          title: const Text('Data Reservasi'),
        ),
        floatingActionButton: accessProfile.canManageReservations
            ? FloatingActionButton.extended(
                onPressed: () async {
                  final data = await _future;
                  if (!mounted) {
                    return;
                  }
                  await _showCreateForm(data.customers, data.tables);
                },
                icon: const Icon(HeroiconsOutline.plus),
                label: const Text('Tambah Reservasi'),
              )
            : null,
        body: FutureBuilder<_ReservationFormData>(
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

            final data = snapshot.data!;

            return RefreshIndicator(
              onRefresh: () async => _refresh(),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(0, 8, 0, 24),
                children: [
                  ResponsiveContent(
                    horizontalPadding: horizontalPadding,
                    child: const MasterDataHeaderCard(
                      title: 'Kelola Reservasi',
                      subtitle:
                          'Catat jadwal tamu, deposit, dan ubah reservasi menjadi bill saat tamu datang.',
                    ),
                  ),
                  const SizedBox(height: 18),
                  ResponsiveContent(
                    horizontalPadding: horizontalPadding,
                    child: SizedBox(
                      height: 42,
                      child: ListView(
                        scrollDirection: Axis.horizontal,
                        children:
                            [
                              'SEMUA',
                              'PENDING',
                              'CONFIRMED',
                              'ARRIVED',
                              'CONVERTED',
                              'COMPLETED',
                              'CANCELLED',
                              'NO_SHOW',
                            ].map((status) {
                              final selected = status == _selectedStatus;

                              return Padding(
                                padding: const EdgeInsets.only(right: 10),
                                child: InkWell(
                                  borderRadius: BorderRadius.circular(999),
                                  onTap: () {
                                    setState(() {
                                      _selectedStatus = status;
                                      _future = _load();
                                    });
                                  },
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 16,
                                      vertical: 10,
                                    ),
                                    decoration: BoxDecoration(
                                      color: selected
                                          ? const Color(0xFF0D6B3A)
                                          : Colors.white,
                                      borderRadius: BorderRadius.circular(999),
                                      border: Border.all(
                                        color: const Color(0xFFFFE8A3),
                                      ),
                                    ),
                                    child: Text(
                                      status == 'SEMUA'
                                          ? 'Semua'
                                          : _labelForStatus(status),
                                      style: Theme.of(context)
                                          .textTheme
                                          .labelLarge
                                          ?.copyWith(
                                            color: selected
                                                ? Colors.white
                                                : const Color(0xFF004B36),
                                            fontWeight: FontWeight.w700,
                                          ),
                                    ),
                                  ),
                                ),
                              );
                            }).toList(),
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  ResponsiveContent(
                    horizontalPadding: horizontalPadding,
                    child: data.reservations.isEmpty
                        ? const MasterDataEmptyState(
                            message: 'Belum ada data reservasi.',
                          )
                        : LayoutBuilder(
                            builder: (context, constraints) {
                              final width = constraints.maxWidth;
                              final crossAxisCount = width >= 1180 ? 2 : 1;
                              final ratio = width >= 1180 ? 2.18 : 1.42;

                              return GridView.builder(
                                shrinkWrap: true,
                                physics: const NeverScrollableScrollPhysics(),
                                itemCount: data.reservations.length,
                                gridDelegate:
                                    SliverGridDelegateWithFixedCrossAxisCount(
                                      crossAxisCount: crossAxisCount,
                                      crossAxisSpacing: 14,
                                      mainAxisSpacing: 14,
                                      childAspectRatio: ratio,
                                    ),
                                itemBuilder: (context, index) {
                                  final item = data.reservations[index];

                                  return _ReservationCard(
                                    item: item,
                                    onAddDeposit:
                                        accessProfile.canManageDeposits &&
                                            const [
                                              'PENDING',
                                              'CONFIRMED',
                                              'ARRIVED',
                                            ].contains(item.status)
                                        ? () => _showDepositForm(item)
                                        : null,
                                    onConfirm:
                                        accessProfile.canOperateReservations &&
                                            item.status == 'PENDING'
                                        ? () => _performReservationAction(
                                            item,
                                            action: 'confirm',
                                            successMessage:
                                                'Reservasi berhasil dikonfirmasi.',
                                          )
                                        : null,
                                    onCheckIn:
                                        accessProfile.canOperateReservations &&
                                            item.status == 'CONFIRMED'
                                        ? () => _performReservationAction(
                                            item,
                                            action: 'check-in',
                                            successMessage:
                                                'Kedatangan tamu berhasil dicatat.',
                                          )
                                        : null,
                                    onNoShow:
                                        accessProfile.canOperateReservations &&
                                            item.status == 'CONFIRMED'
                                        ? () => _performReservationAction(
                                            item,
                                            action: 'no-show',
                                            successMessage:
                                                'Reservasi ditandai tidak hadir.',
                                          )
                                        : null,
                                    onCancel:
                                        accessProfile.canOperateReservations &&
                                            const [
                                              'PENDING',
                                              'CONFIRMED',
                                              'ARRIVED',
                                            ].contains(item.status)
                                        ? () => _showCancelForm(item)
                                        : null,
                                    onConvert:
                                        accessProfile.canOperateReservations &&
                                            item.status == 'ARRIVED'
                                        ? () => _convertToBill(item)
                                        : null,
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

  Future<void> _showCreateForm(
    List<ManageCustomerItem> customers,
    List<ManageTableItem> tables,
  ) async {
    final parentContext = context;
    final formKey = GlobalKey<FormState>();
    int? selectedCustomerId;
    int? selectedTableId;
    final selectedExtraTableIds = <int>{};
    DateTime reservedAt = DateTime.now().add(const Duration(hours: 1));
    var submitting = false;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        return ModalTextControllerHost(
          initialValues: const ['', '', '2', '120', '0', ''],
          builder: (context, controllers) {
            final guestNameController = controllers[0];
            final guestPhoneController = controllers[1];
            final guestCountController = controllers[2];
            final durationController = controllers[3];
            final depositTargetController = controllers[4];
            final notesController = controllers[5];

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
                                'Tambah Reservasi',
                                style: Theme.of(context).textTheme.titleLarge
                                    ?.copyWith(fontWeight: FontWeight.w800),
                              ),
                              const SizedBox(height: 16),
                              DropdownButtonFormField<int?>(
                                initialValue: selectedCustomerId,
                                decoration: const InputDecoration(
                                  labelText: 'Pelanggan',
                                ),
                                items: [
                                  const DropdownMenuItem<int?>(
                                    value: null,
                                    child: Text('Tanpa pelanggan'),
                                  ),
                                  ...customers.map(
                                    (customer) => DropdownMenuItem<int?>(
                                      value: customer.id,
                                      child: Text(customer.name),
                                    ),
                                  ),
                                ],
                                onChanged: (value) {
                                  setModalState(() {
                                    selectedCustomerId = value;
                                    final matches = customers.where(
                                      (item) => item.id == value,
                                    );
                                    if (matches.isNotEmpty) {
                                      guestNameController.text =
                                          matches.first.name;
                                      guestPhoneController.text =
                                          matches.first.phone ?? '';
                                    }
                                  });
                                },
                              ),
                              const SizedBox(height: 12),
                              TextFormField(
                                controller: guestNameController,
                                decoration: const InputDecoration(
                                  labelText: 'Nama Tamu',
                                ),
                                validator: (value) =>
                                    (value ?? '').trim().isEmpty
                                    ? 'Nama tamu wajib diisi.'
                                    : null,
                              ),
                              const SizedBox(height: 12),
                              TextFormField(
                                controller: guestPhoneController,
                                keyboardType: TextInputType.phone,
                                decoration: const InputDecoration(
                                  labelText: 'Nomor Telepon / WhatsApp',
                                ),
                                validator: (value) =>
                                    (value ?? '').trim().isEmpty
                                    ? 'Nomor telepon wajib diisi.'
                                    : null,
                              ),
                              const SizedBox(height: 12),
                              DropdownButtonFormField<int>(
                                initialValue: selectedTableId,
                                decoration: const InputDecoration(
                                  labelText: 'Meja Utama',
                                ),
                                items: [
                                  ...tables.map(
                                    (table) => DropdownMenuItem<int>(
                                      value: table.id,
                                      child: Text(
                                        tableDisplayTitle(
                                          name: table.name,
                                          code: table.code,
                                          area: table.area,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                                onChanged: (value) {
                                  setModalState(() {
                                    selectedTableId = value;
                                    selectedExtraTableIds.remove(value);
                                  });
                                },
                                validator: (value) =>
                                    value == null ? 'Pilih meja utama.' : null,
                              ),
                              if (selectedTableId != null) ...[
                                const SizedBox(height: 12),
                                Text(
                                  'Gabung Meja (opsional)',
                                  style: Theme.of(context).textTheme.titleSmall
                                      ?.copyWith(fontWeight: FontWeight.w700),
                                ),
                                const SizedBox(height: 8),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 8,
                                  children: tables
                                      .where(
                                        (table) =>
                                            table.isActive &&
                                            table.id != selectedTableId,
                                      )
                                      .map(
                                        (table) => FilterChip(
                                          label: Text(
                                            '${tableDisplayName(name: table.name, code: table.code)} (${table.capacity} kursi)',
                                          ),
                                          selected: selectedExtraTableIds
                                              .contains(table.id),
                                          onSelected: (selected) {
                                            setModalState(() {
                                              if (selected) {
                                                selectedExtraTableIds.add(
                                                  table.id,
                                                );
                                              } else {
                                                selectedExtraTableIds.remove(
                                                  table.id,
                                                );
                                              }
                                            });
                                          },
                                        ),
                                      )
                                      .toList(),
                                ),
                              ],
                              const SizedBox(height: 12),
                              TextFormField(
                                readOnly: true,
                                decoration: InputDecoration(
                                  labelText: 'Jadwal Reservasi',
                                  suffixIcon: const Icon(
                                    HeroiconsOutline.calendar,
                                  ),
                                  helperText: _formatReservedAt(reservedAt),
                                ),
                                onTap: () async {
                                  final pickedDate = await showDatePicker(
                                    context: context,
                                    initialDate: reservedAt,
                                    firstDate: DateTime.now(),
                                    lastDate: DateTime.now().add(
                                      const Duration(days: 365),
                                    ),
                                  );
                                  if (pickedDate == null || !mounted) {
                                    return;
                                  }
                                  if (!context.mounted) {
                                    return;
                                  }
                                  final pickedTime = await showTimePicker(
                                    context: context,
                                    initialTime: TimeOfDay.fromDateTime(
                                      reservedAt,
                                    ),
                                  );
                                  if (pickedTime == null) {
                                    return;
                                  }
                                  setModalState(() {
                                    reservedAt = DateTime(
                                      pickedDate.year,
                                      pickedDate.month,
                                      pickedDate.day,
                                      pickedTime.hour,
                                      pickedTime.minute,
                                    );
                                  });
                                },
                              ),
                              const SizedBox(height: 12),
                              TextFormField(
                                controller: guestCountController,
                                decoration: const InputDecoration(
                                  labelText: 'Jumlah Tamu',
                                ),
                                keyboardType: TextInputType.number,
                                inputFormatters: [
                                  FilteringTextInputFormatter.digitsOnly,
                                ],
                                validator: (value) {
                                  final parsed = int.tryParse(
                                    (value ?? '').trim(),
                                  );
                                  if (parsed == null || parsed < 1) {
                                    return 'Jumlah tamu minimal 1.';
                                  }
                                  return null;
                                },
                              ),
                              const SizedBox(height: 12),
                              Row(
                                children: [
                                  Expanded(
                                    child: TextFormField(
                                      controller: durationController,
                                      keyboardType: TextInputType.number,
                                      inputFormatters: [
                                        FilteringTextInputFormatter.digitsOnly,
                                      ],
                                      decoration: const InputDecoration(
                                        labelText: 'Durasi (menit)',
                                      ),
                                      validator: (value) {
                                        final duration = int.tryParse(
                                          (value ?? '').trim(),
                                        );
                                        return duration == null || duration < 30
                                            ? 'Minimal 30 menit.'
                                            : null;
                                      },
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: TextFormField(
                                      controller: depositTargetController,
                                      keyboardType: TextInputType.number,
                                      inputFormatters: [
                                        IndonesianNumberInputFormatter(),
                                      ],
                                      decoration: const InputDecoration(
                                        labelText: 'Target DP',
                                        prefixText: 'Rp ',
                                      ),
                                    ),
                                  ),
                                ],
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
                                            await ref
                                                .read(
                                                  masterDataRepositoryProvider,
                                                )
                                                .createReservation(
                                                  customerId:
                                                      selectedCustomerId,
                                                  guestName:
                                                      guestNameController.text,
                                                  guestPhone:
                                                      guestPhoneController.text,
                                                  tableId: selectedTableId!,
                                                  extraTableIds:
                                                      selectedExtraTableIds
                                                          .toList(),
                                                  reservedAt: reservedAt,
                                                  guestCount: int.parse(
                                                    guestCountController.text
                                                        .trim(),
                                                  ),
                                                  durationMinutes: int.parse(
                                                    durationController.text,
                                                  ),
                                                  depositRequiredAmount:
                                                      parseIndonesianNumber(
                                                        depositTargetController
                                                            .text,
                                                      ),
                                                  notes: notesController.text
                                                      .trim(),
                                                );

                                            if (!mounted ||
                                                !parentContext.mounted ||
                                                !sheetContext.mounted) {
                                              return;
                                            }

                                            Navigator.of(sheetContext).pop();
                                            AppToast.success(
                                              parentContext,
                                              'Reservasi berhasil dibuat.',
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
                                                'Gagal membuat reservasi.',
                                              ),
                                            );
                                          } finally {
                                            setModalState(
                                              () => submitting = false,
                                            );
                                          }
                                        },
                                  child: const Text('Simpan Reservasi'),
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

  Future<void> _showDepositForm(ManageReservationItem item) async {
    final formKey = GlobalKey<FormState>();
    final parentContext = context;
    var submitting = false;
    var paymentMethod = 'CASH';

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        return ModalTextControllerHost(
          initialValues: const ['', '', ''],
          builder: (context, controllers) {
            final amountController = controllers[0];
            final referenceController = controllers[1];
            final notesController = controllers[2];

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
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Tambah Deposit',
                              style: Theme.of(context).textTheme.titleLarge
                                  ?.copyWith(fontWeight: FontWeight.w800),
                            ),
                            const SizedBox(height: 8),
                            Text(item.reservationCode),
                            const SizedBox(height: 16),
                            TextFormField(
                              controller: amountController,
                              keyboardType: TextInputType.number,
                              inputFormatters: [
                                IndonesianNumberInputFormatter(),
                              ],
                              decoration: const InputDecoration(
                                labelText: 'Nominal Deposit',
                                prefixText: 'Rp ',
                              ),
                              validator: (value) {
                                final parsed = parseIndonesianNumber(value);
                                if (parsed <= 0) {
                                  return 'Nominal deposit wajib diisi.';
                                }
                                return null;
                              },
                            ),
                            const SizedBox(height: 12),
                            DropdownButtonFormField<String>(
                              initialValue: paymentMethod,
                              decoration: const InputDecoration(
                                labelText: 'Metode Pembayaran',
                              ),
                              items:
                                  const {
                                        'CASH': 'Tunai',
                                        'QRIS_MANUAL': 'QRIS Manual',
                                        'TRANSFER': 'Transfer',
                                        'DEBIT': 'Kartu Debit',
                                        'KREDIT': 'Kartu Kredit',
                                        'VOUCHER': 'Voucher',
                                      }.entries
                                      .map(
                                        (entry) => DropdownMenuItem<String>(
                                          value: entry.key,
                                          child: Text(entry.value),
                                        ),
                                      )
                                      .toList(),
                              onChanged: (value) {
                                if (value != null) {
                                  setModalState(() => paymentMethod = value);
                                }
                              },
                            ),
                            if (paymentMethod != 'CASH') ...[
                              const SizedBox(height: 12),
                              TextFormField(
                                controller: referenceController,
                                decoration: const InputDecoration(
                                  labelText: 'Nomor Referensi',
                                ),
                              ),
                            ],
                            const SizedBox(height: 12),
                            TextFormField(
                              controller: notesController,
                              maxLines: 2,
                              decoration: const InputDecoration(
                                labelText: 'Catatan (opsional)',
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
                                          await ref
                                              .read(
                                                masterDataRepositoryProvider,
                                              )
                                              .addReservationDeposit(
                                                reservationId: item.id,
                                                amount: parseIndonesianNumber(
                                                  amountController.text,
                                                ),
                                                paymentMethod: paymentMethod,
                                                referenceNo:
                                                    referenceController.text,
                                                notes: notesController.text,
                                              );

                                          if (!mounted ||
                                              !parentContext.mounted ||
                                              !sheetContext.mounted) {
                                            return;
                                          }

                                          Navigator.of(sheetContext).pop();
                                          AppToast.success(
                                            parentContext,
                                            'Deposit berhasil ditambahkan.',
                                          );
                                        } on DioException catch (error) {
                                          if (!mounted ||
                                              !parentContext.mounted) {
                                            return;
                                          }
                                          AppToast.error(
                                            parentContext,
                                            masterDataDioMessage(
                                              error,
                                              'Gagal menambahkan deposit.',
                                            ),
                                          );
                                        } finally {
                                          setModalState(
                                            () => submitting = false,
                                          );
                                        }
                                      },
                                child: const Text('Simpan Deposit'),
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
      },
    );
  }

  Future<void> _convertToBill(ManageReservationItem item) async {
    final navigator = GoRouter.of(context);

    try {
      final bill = await ref
          .read(masterDataRepositoryProvider)
          .convertReservationToBill(item.id);

      if (!mounted) {
        return;
      }

      AppToast.success(context, 'Reservasi berhasil dikonversi ke bill.');
      _refresh();
      navigator.push('/bills/${bill.id}');
    } on DioException catch (error) {
      if (!mounted) {
        return;
      }
      AppToast.error(
        context,
        masterDataDioMessage(error, 'Gagal mengonversi reservasi ke bill.'),
      );
    }
  }

  Future<void> _performReservationAction(
    ManageReservationItem item, {
    required String action,
    required String successMessage,
  }) async {
    try {
      final repository = ref.read(masterDataRepositoryProvider);
      switch (action) {
        case 'confirm':
          await repository.confirmReservation(item.id);
          break;
        case 'check-in':
          await repository.checkInReservation(item.id);
          break;
        case 'no-show':
          await repository.markReservationNoShow(item.id);
          break;
        default:
          throw ArgumentError.value(action, 'action');
      }
      if (!mounted) return;
      AppToast.success(context, successMessage);
      _refresh();
    } on DioException catch (error) {
      if (!mounted) return;
      AppToast.error(
        context,
        masterDataDioMessage(error, 'Aksi reservasi gagal diproses.'),
      );
    }
  }

  Future<void> _showCancelForm(ManageReservationItem item) async {
    var depositAction = item.depositTotal > 0 ? 'REFUND' : null;
    final reason = await showDialog<String>(
      context: context,
      builder: (dialogContext) => ModalTextControllerHost(
        initialValues: const [''],
        builder: (context, controllers) {
          final reasonController = controllers.first;
          return StatefulBuilder(
            builder: (context, setDialogState) => AlertDialog(
              title: const Text('Batalkan Reservasi'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: reasonController,
                    maxLines: 3,
                    decoration: const InputDecoration(
                      labelText: 'Alasan pembatalan',
                    ),
                  ),
                  if (item.depositTotal > 0) ...[
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      initialValue: depositAction,
                      decoration: const InputDecoration(
                        labelText: 'Penanganan deposit',
                      ),
                      items: const [
                        DropdownMenuItem(
                          value: 'REFUND',
                          child: Text('Dikembalikan'),
                        ),
                        DropdownMenuItem(
                          value: 'FORFEIT',
                          child: Text('Tidak dikembalikan'),
                        ),
                      ],
                      onChanged: (value) =>
                          setDialogState(() => depositAction = value),
                    ),
                  ],
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogContext),
                  child: const Text('Kembali'),
                ),
                FilledButton(
                  onPressed: () => Navigator.pop(
                    dialogContext,
                    reasonController.text.trim(),
                  ),
                  child: const Text('Batalkan Reservasi'),
                ),
              ],
            ),
          );
        },
      ),
    );
    if (reason == null || reason.isEmpty) {
      return;
    }
    try {
      await ref
          .read(masterDataRepositoryProvider)
          .cancelReservation(
            reservationId: item.id,
            reason: reason,
            depositAction: depositAction,
          );
      if (!mounted) return;
      AppToast.success(context, 'Reservasi berhasil dibatalkan.');
      _refresh();
    } on DioException catch (error) {
      if (!mounted) return;
      AppToast.error(
        context,
        masterDataDioMessage(error, 'Gagal membatalkan reservasi.'),
      );
    }
  }

  String _labelForStatus(String status) {
    return switch (status) {
      'PENDING' => 'Menunggu Konfirmasi',
      'CONFIRMED' => 'Terkonfirmasi',
      'ARRIVED' => 'Tamu Datang',
      'CONVERTED' => 'Sudah Jadi Bill',
      'COMPLETED' => 'Selesai',
      'CANCELLED' => 'Dibatalkan',
      'NO_SHOW' => 'Tidak Hadir',
      _ => status,
    };
  }

  String _formatReservedAt(DateTime value) {
    final day = value.day.toString().padLeft(2, '0');
    final month = value.month.toString().padLeft(2, '0');
    final hour = value.hour.toString().padLeft(2, '0');
    final minute = value.minute.toString().padLeft(2, '0');

    return '$day/$month/${value.year} $hour:$minute';
  }
}

class _ReservationFormData {
  const _ReservationFormData({
    required this.reservations,
    required this.customers,
    required this.tables,
  });

  final List<ManageReservationItem> reservations;
  final List<ManageCustomerItem> customers;
  final List<ManageTableItem> tables;
}

class _ReservationCard extends StatelessWidget {
  const _ReservationCard({
    required this.item,
    this.onAddDeposit,
    this.onConfirm,
    this.onCheckIn,
    this.onNoShow,
    this.onCancel,
    this.onConvert,
  });

  final ManageReservationItem item;
  final VoidCallback? onAddDeposit;
  final VoidCallback? onConfirm;
  final VoidCallback? onCheckIn;
  final VoidCallback? onNoShow;
  final VoidCallback? onCancel;
  final VoidCallback? onConvert;

  @override
  Widget build(BuildContext context) {
    final subtitleParts = <String>[
      item.guestName,
      if (item.tables.isNotEmpty)
        item.tables
            .map(
              (table) => tableDisplayName(name: table.name, code: table.code),
            )
            .join(', ')
      else if (item.tableCode != null && item.tableCode!.isNotEmpty)
        tableDisplayName(name: item.tableName, code: item.tableCode),
      '${item.guestCount} tamu',
    ];
    final statusLabel = switch (item.status) {
      'PENDING' => 'Menunggu Konfirmasi',
      'CONFIRMED' => 'Terkonfirmasi',
      'ARRIVED' => 'Tamu Datang',
      'CONVERTED' => 'Sudah Jadi Bill',
      'COMPLETED' => 'Selesai',
      'CANCELLED' => 'Dibatalkan',
      'NO_SHOW' => 'Tidak Hadir',
      _ => item.status,
    };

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
          Text(
            item.reservationCode,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w800,
              color: const Color(0xFF004B36),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            subtitleParts.join(' | '),
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: const Color(0xFF6E776C),
              height: 1.4,
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children:
                [
                  MasterDataBadgeData(
                    statusLabel,
                    const ['PENDING', 'CONFIRMED'].contains(item.status)
                        ? const Color(0xFFE3B51C)
                        : const Color(0xFF0D6B3A),
                  ),
                  MasterDataBadgeData(
                    '${item.durationMinutes} menit',
                    const Color(0xFF0D6B3A),
                  ),
                  MasterDataBadgeData(
                    item.reservedAt == null
                        ? '-'
                        : '${item.reservedAt!.day.toString().padLeft(2, '0')}/${item.reservedAt!.month.toString().padLeft(2, '0')} ${item.reservedAt!.hour.toString().padLeft(2, '0')}:${item.reservedAt!.minute.toString().padLeft(2, '0')}',
                    const Color(0xFF004B36),
                  ),
                ].map((badge) {
                  return Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: badge.color.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      badge.label,
                      style: Theme.of(context).textTheme.labelMedium?.copyWith(
                        color: badge.color,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  );
                }).toList(),
          ),
          if (item.notes != null && item.notes!.trim().isNotEmpty) ...[
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFFFFCF1),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Text(
                item.notes!,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: const Color(0xFF6E776C),
                  height: 1.4,
                ),
              ),
            ),
          ],
          const Spacer(),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (onConfirm != null)
                FilledButton.icon(
                  onPressed: onConfirm,
                  icon: const Icon(HeroiconsOutline.check),
                  label: const Text('Konfirmasi'),
                ),
              if (onCheckIn != null)
                FilledButton.icon(
                  onPressed: onCheckIn,
                  icon: const Icon(HeroiconsOutline.userPlus),
                  label: const Text('Check-in'),
                ),
              if (onConvert != null)
                FilledButton.icon(
                  onPressed: onConvert,
                  icon: const Icon(HeroiconsOutline.receiptPercent),
                  label: const Text('Buat Bill'),
                ),
              if (onAddDeposit != null)
                OutlinedButton.icon(
                  onPressed: onAddDeposit,
                  icon: const Icon(HeroiconsOutline.banknotes),
                  label: Text(item.depositTotal > 0 ? 'Tambah DP' : 'Catat DP'),
                ),
              if (onNoShow != null)
                OutlinedButton(
                  onPressed: onNoShow,
                  child: const Text('Tidak Hadir'),
                ),
              if (onCancel != null)
                TextButton(onPressed: onCancel, child: const Text('Batalkan')),
            ],
          ),
        ],
      ),
    );
  }
}
