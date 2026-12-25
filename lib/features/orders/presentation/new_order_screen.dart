import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:heroicons_flutter/heroicons_flutter.dart';
import 'package:restopos_mobile/app/utils/table_display.dart';
import 'package:restopos_mobile/app/widgets/app_back_button.dart';
import 'package:restopos_mobile/app/widgets/app_toast.dart';
import 'package:restopos_mobile/app/widgets/swipe_back_wrapper.dart';
import 'package:restopos_mobile/features/bills/data/bills_repository.dart';
import 'package:restopos_mobile/features/settings/data/master_data_repository.dart';
import 'package:restopos_mobile/features/tables/data/tables_repository.dart';

class NewOrderScreen extends ConsumerStatefulWidget {
  const NewOrderScreen({super.key});

  @override
  ConsumerState<NewOrderScreen> createState() => _NewOrderScreenState();
}

class _NewOrderScreenState extends ConsumerState<NewOrderScreen> {
  static const _brandGreen = Color(0xFF0D6B3A);
  static const _brandDeepGreen = Color(0xFF004B36);
  static const _brandCream = Color(0xFFFFF6D8);
  static const _outline = Color(0xFFFFE8A3);

  final _formKey = GlobalKey<FormState>();
  final _guestCountController = TextEditingController(text: '1');
  final _manualCustomerNameController = TextEditingController();
  final _eventDateController = TextEditingController();
  final _eventTimeController = TextEditingController();
  final _paymentDueController = TextEditingController();
  final _cancellationPolicyController = TextEditingController();
  final _manualCustomerFocusNode = FocusNode();

  late Future<_OrderReferencePayload> _referenceFuture;

  String _billType = 'DINE_IN';
  int? _selectedTableId;
  final Set<int> _selectedExtraTableIds = <int>{};
  int? _selectedCustomerId;
  int? _selectedReservationId;
  DateTime? _eventScheduledAt;
  DateTime? _paymentDueAt;
  int _depositRequiredPercent = 30;
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    _referenceFuture = _loadReferences();
  }

  @override
  void dispose() {
    _guestCountController.dispose();
    _manualCustomerNameController.dispose();
    _eventDateController.dispose();
    _eventTimeController.dispose();
    _paymentDueController.dispose();
    _cancellationPolicyController.dispose();
    _manualCustomerFocusNode.dispose();
    super.dispose();
  }

  Future<_OrderReferencePayload> _loadReferences() async {
    final repo = ref.read(masterDataRepositoryProvider);
    final results = await Future.wait([
      repo.fetchCustomers(),
      repo.fetchReservations(status: 'ARRIVED'),
    ]);

    return _OrderReferencePayload(
      customers: results[0] as List<ManageCustomerItem>,
      reservations: results[1] as List<ManageReservationItem>,
    );
  }

  void _refreshReferences() {
    setState(() {
      _referenceFuture = _loadReferences();
    });
  }

  @override
  Widget build(BuildContext context) {
    final tablesState = ref.watch(tablesListProvider);
    final availableTables = tablesState.maybeWhen(
      data: (tables) =>
          tables.where((table) => table.status == 'AVAILABLE').toList(),
      orElse: () => const <TableSummary>[],
    );
    final requiresTable = _billType == 'DINE_IN';
    final requiresReservation = _billType == 'RESERVATION';
    final requiresEventSchedule = _billType == 'CATERING';
    final guestCount = int.tryParse(_guestCountController.text) ?? 1;
    final selectedPrimaryTable = availableTables
        .where((table) => table.id == _selectedTableId)
        .firstOrNull;
    final extraTableCandidates = availableTables
        .where((table) => table.id != _selectedTableId)
        .toList();
    final selectedExtraTables = extraTableCandidates
        .where((table) => _selectedExtraTableIds.contains(table.id))
        .toList();
    final combinedCapacity =
        (selectedPrimaryTable?.capacity ?? 0) +
        selectedExtraTables.fold<int>(
          0,
          (total, table) => total + table.capacity,
        );
    final needsMultiTableSuggestion =
        requiresTable &&
        selectedPrimaryTable != null &&
        guestCount > selectedPrimaryTable.capacity;

    return SwipeBackWrapper(
      child: Scaffold(
        appBar: AppBar(
          automaticallyImplyLeading: false,
          leading: const AppTopBackButton(),
          title: const Text('Pesanan Baru'),
        ),
        body: RefreshIndicator(
          onRefresh: () async {
            final _ = await ref.refresh(tablesListProvider.future);
            _refreshReferences();
          },
          child: FutureBuilder<_OrderReferencePayload>(
            future: _referenceFuture,
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator());
              }

              if (snapshot.hasError) {
                return ListView(
                  padding: const EdgeInsets.fromLTRB(20, 40, 20, 24),
                  children: [
                    Text(
                      'Gagal memuat referensi pesanan.',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      snapshot.error.toString(),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 16),
                    FilledButton(
                      onPressed: _refreshReferences,
                      child: const Text('Coba lagi'),
                    ),
                  ],
                );
              }

              final references =
                  snapshot.data ??
                  const _OrderReferencePayload(customers: [], reservations: []);
              final selectedReservation = references.reservations
                  .where(
                    (reservation) => reservation.id == _selectedReservationId,
                  )
                  .firstOrNull;

              if (selectedReservation != null) {
                _guestCountController.text = selectedReservation.guestCount
                    .toString();
                _selectedCustomerId = selectedReservation.customerId;
                _selectedTableId = selectedReservation.tableId;
              }

              return ListView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                children: [
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [_brandGreen, _brandDeepGreen],
                      ),
                      borderRadius: BorderRadius.circular(26),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Buka transaksi baru',
                          style: Theme.of(context).textTheme.titleLarge
                              ?.copyWith(
                                color: Colors.white,
                                fontWeight: FontWeight.w800,
                              ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Gunakan halaman ini untuk membuka tagihan take away, makan di tempat, katering/event, atau reservasi yang akan dilanjutkan ke transaksi aktif.',
                          style: Theme.of(context).textTheme.bodyMedium
                              ?.copyWith(
                                color: _brandCream.withValues(alpha: 0.95),
                                height: 1.45,
                              ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),
                  Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(color: _outline),
                    ),
                    child: Form(
                      key: _formKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Jenis Pesanan',
                            style: Theme.of(context).textTheme.titleMedium
                                ?.copyWith(fontWeight: FontWeight.w800),
                          ),
                          const SizedBox(height: 14),
                          Wrap(
                            spacing: 10,
                            runSpacing: 10,
                            children: [
                              _TypeChip(
                                label: 'Makan di Tempat',
                                icon: HeroiconsOutline.buildingStorefront,
                                selected: _billType == 'DINE_IN',
                                onTap: () => _changeBillType('DINE_IN'),
                              ),
                              _TypeChip(
                                label: 'Take Away',
                                icon: HeroiconsOutline.archiveBox,
                                selected: _billType == 'TAKE_AWAY',
                                onTap: () => _changeBillType('TAKE_AWAY'),
                              ),
                              _TypeChip(
                                label: 'Reservasi',
                                icon: HeroiconsOutline.calendarDays,
                                selected: _billType == 'RESERVATION',
                                onTap: () => _changeBillType('RESERVATION'),
                              ),
                              _TypeChip(
                                label: 'Katering/Event',
                                icon: HeroiconsOutline.truck,
                                selected: _billType == 'CATERING',
                                onTap: () => _changeBillType('CATERING'),
                              ),
                            ],
                          ),
                          const SizedBox(height: 18),
                          if (requiresReservation) ...[
                            _ReservationSection(
                              reservations: references.reservations,
                              selectedReservationId: _selectedReservationId,
                              onChanged: (value) {
                                setState(() {
                                  _selectedReservationId = value;
                                });
                              },
                              selectedReservation: selectedReservation,
                            ),
                            const SizedBox(height: 18),
                          ] else ...[
                            _CustomerInputSection(
                              controller: _manualCustomerNameController,
                              focusNode: _manualCustomerFocusNode,
                              customers: references.customers,
                              selectedCustomerId: _selectedCustomerId,
                              onSelected: (customer) {
                                setState(() {
                                  _selectedCustomerId = customer?.id;
                                  _manualCustomerNameController.text =
                                      customer?.name ?? '';
                                });
                              },
                              onManualChanged: (value) {
                                final trimmed = value.trim();
                                final selectedCustomer = references.customers
                                    .where(
                                      (customer) =>
                                          customer.id == _selectedCustomerId,
                                    )
                                    .firstOrNull;

                                setState(() {
                                  if (selectedCustomer != null &&
                                      trimmed != selectedCustomer.name) {
                                    _selectedCustomerId = null;
                                  }
                                });
                              },
                              onClearSelection: () {
                                setState(() {
                                  _selectedCustomerId = null;
                                  _manualCustomerNameController.clear();
                                });
                              },
                            ),
                            const SizedBox(height: 18),
                          ],
                          if (requiresEventSchedule) ...[
                            _EventScheduleSection(
                              dateController: _eventDateController,
                              timeController: _eventTimeController,
                              scheduledAt: _eventScheduledAt,
                              onPickDate: _pickEventDate,
                              onPickTime: _pickEventTime,
                            ),
                            const SizedBox(height: 16),
                            _CateringPaymentSection(
                              depositPercent: _depositRequiredPercent,
                              paymentDueController: _paymentDueController,
                              cancellationPolicyController:
                                  _cancellationPolicyController,
                              onDepositPercentChanged: (value) {
                                setState(() => _depositRequiredPercent = value);
                              },
                              onPickPaymentDue: _pickPaymentDueDate,
                            ),
                            const SizedBox(height: 18),
                          ],
                          TextFormField(
                            controller: _guestCountController,
                            readOnly: requiresReservation,
                            keyboardType: TextInputType.number,
                            decoration: InputDecoration(
                              labelText: requiresReservation
                                  ? 'Jumlah Tamu'
                                  : 'Jumlah Tamu / Porsi',
                            ),
                            validator: (value) {
                              final guestCount = int.tryParse(value ?? '');
                              if (guestCount == null || guestCount < 1) {
                                return 'Nilai minimum adalah 1.';
                              }

                              return null;
                            },
                          ),
                          if (requiresTable) ...[
                            const SizedBox(height: 18),
                            _TableSection(
                              tablesState: tablesState,
                              availableTables: availableTables,
                              selectedTableId: _selectedTableId,
                              onChanged: (value) {
                                setState(() {
                                  _selectedTableId = value;
                                  _selectedExtraTableIds.clear();
                                });
                              },
                              validator: (value) {
                                if (requiresTable && value == null) {
                                  return 'Pilih meja untuk pesanan makan di tempat.';
                                }

                                return null;
                              },
                            ),
                            if (selectedPrimaryTable != null) ...[
                              const SizedBox(height: 16),
                              _CapacitySummaryCard(
                                guestCount: guestCount,
                                primaryTable: selectedPrimaryTable,
                                selectedExtraTables: selectedExtraTables,
                                combinedCapacity: combinedCapacity,
                                needsMultiTableSuggestion:
                                    needsMultiTableSuggestion,
                              ),
                            ],
                            if (needsMultiTableSuggestion) ...[
                              const SizedBox(height: 16),
                              _MultiTableSection(
                                extraTableCandidates: extraTableCandidates,
                                selectedExtraTableIds: _selectedExtraTableIds,
                                onToggleTable: (tableId) {
                                  setState(() {
                                    if (_selectedExtraTableIds.contains(
                                      tableId,
                                    )) {
                                      _selectedExtraTableIds.remove(tableId);
                                    } else {
                                      _selectedExtraTableIds.add(tableId);
                                    }
                                  });
                                },
                              ),
                            ],
                          ],
                          if (requiresReservation &&
                              selectedReservation != null) ...[
                            const SizedBox(height: 18),
                            _ReservationInfoCard(
                              reservation: selectedReservation,
                            ),
                          ],
                          const SizedBox(height: 22),
                          SizedBox(
                            width: double.infinity,
                            child: FilledButton.icon(
                              onPressed: _isSubmitting
                                  ? null
                                  : () => _submit(
                                      selectedReservation: selectedReservation,
                                    ),
                              icon: _isSubmitting
                                  ? const SizedBox(
                                      width: 18,
                                      height: 18,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                      ),
                                    )
                                  : const Icon(HeroiconsOutline.plusCircle),
                              label: Text(
                                _isSubmitting
                                    ? 'Membuka tagihan...'
                                    : requiresReservation
                                    ? 'Konversi Reservasi dan Lanjutkan'
                                    : 'Buka Tagihan dan Tambah Item',
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  void _changeBillType(String billType) {
    setState(() {
      _billType = billType;
      if (_billType != 'DINE_IN') {
        _selectedTableId = null;
        _selectedExtraTableIds.clear();
      }
      if (_billType != 'RESERVATION') {
        _selectedReservationId = null;
      }
      if (_billType != 'CATERING') {
        _eventScheduledAt = null;
        _eventDateController.clear();
        _eventTimeController.clear();
        _paymentDueAt = null;
        _paymentDueController.clear();
        _cancellationPolicyController.clear();
      }
    });
  }

  Future<void> _submit({
    required ManageReservationItem? selectedReservation,
  }) async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    if (_billType == 'RESERVATION' && selectedReservation == null) {
      AppToast.info(context, 'Pilih data reservasi terlebih dahulu.');
      return;
    }

    if (_billType == 'CATERING' && _eventScheduledAt == null) {
      AppToast.info(context, 'Pilih tanggal dan jam acara terlebih dahulu.');
      return;
    }

    if (_billType == 'CATERING' &&
        (_paymentDueAt == null || _paymentDueAt!.isAfter(_eventScheduledAt!))) {
      AppToast.info(
        context,
        'Pilih jatuh tempo pelunasan yang tidak melewati waktu acara.',
      );
      return;
    }

    if (_billType == 'DINE_IN') {
      final guestCount = int.tryParse(_guestCountController.text) ?? 1;
      final tables = ref
          .read(tablesListProvider)
          .maybeWhen(
            data: (tables) => tables,
            orElse: () => const <TableSummary>[],
          );
      final selectedTables = tables
          .where(
            (table) =>
                table.id == _selectedTableId ||
                _selectedExtraTableIds.contains(table.id),
          )
          .toList();
      final totalCapacity = selectedTables.fold<int>(
        0,
        (total, table) => total + table.capacity,
      );

      if (guestCount > totalCapacity) {
        AppToast.info(
          context,
          'Jumlah tamu melebihi kapasitas meja. Tambahkan meja gabungan terlebih dahulu.',
        );
        return;
      }
    }

    setState(() {
      _isSubmitting = true;
    });

    try {
      final guestCount = int.tryParse(_guestCountController.text) ?? 1;
      final currentTables = ref
          .read(tablesListProvider)
          .maybeWhen(
            data: (tables) => tables,
            orElse: () => const <TableSummary>[],
          );
      final currentPrimaryTable = currentTables
          .where((table) => table.id == _selectedTableId)
          .firstOrNull;
      final submittedExtraTableIds =
          _billType == 'DINE_IN' &&
              currentPrimaryTable != null &&
              guestCount > currentPrimaryTable.capacity
          ? _selectedExtraTableIds.toList()
          : const <int>[];

      final bill = _billType == 'RESERVATION'
          ? await ref
                .read(masterDataRepositoryProvider)
                .convertReservationToBill(selectedReservation!.id)
          : await ref
                .read(billsRepositoryProvider)
                .createBill(
                  billType: _billType,
                  tableId: _selectedTableId,
                  extraTableIds: submittedExtraTableIds,
                  customerId: _selectedCustomerId,
                  customerName: _selectedCustomerId == null
                      ? _manualCustomerNameController.text.trim().isEmpty
                            ? null
                            : _manualCustomerNameController.text.trim()
                      : null,
                  guestCount: guestCount,
                  eventScheduledAt: _eventScheduledAt,
                  depositRequiredPercent: _billType == 'CATERING'
                      ? _depositRequiredPercent
                      : null,
                  paymentDueAt: _billType == 'CATERING' ? _paymentDueAt : null,
                  cancellationPolicy: _billType == 'CATERING'
                      ? _cancellationPolicyController.text
                      : null,
                );

      ref.invalidate(activeBillsProvider);
      ref.invalidate(recentBillsProvider);
      ref.invalidate(tablesListProvider);

      if (!mounted) {
        return;
      }

      final result = await context.push<bool>('/bills/${bill.id}/add-order');

      if (!mounted) {
        return;
      }

      if (result == true) {
        ref.invalidate(activeBillsProvider);
        AppToast.success(
          context,
          'Tagihan baru berhasil dibuka. Lanjutkan transaksi.',
        );
      } else {
        AppToast.info(
          context,
          'Tagihan berhasil dibuka. Lanjutkan dari halaman detail tagihan.',
        );
      }

      context.go('/bills/${bill.id}');
    } on DioException catch (error) {
      if (!mounted) {
        return;
      }

      final data = error.response?.data;
      final message = data is Map<String, dynamic> && data['message'] is String
          ? data['message'] as String
          : 'Gagal membuat tagihan baru.';

      AppToast.error(context, message);
    } finally {
      if (mounted) {
        setState(() {
          _isSubmitting = false;
        });
      }
    }
  }

  Future<void> _pickEventDate() async {
    final initial =
        _eventScheduledAt ?? DateTime.now().add(const Duration(days: 1));
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime.now().subtract(const Duration(days: 1)),
      lastDate: DateTime.now().add(const Duration(days: 3650)),
    );

    if (picked == null || !mounted) {
      return;
    }

    final existing = _eventScheduledAt ?? initial;
    final next = DateTime(
      picked.year,
      picked.month,
      picked.day,
      existing.hour,
      existing.minute,
    );

    setState(() {
      _eventScheduledAt = next;
      _paymentDueAt ??= next.subtract(const Duration(days: 1));
      _syncEventScheduleControllers();
    });
  }

  Future<void> _pickEventTime() async {
    final current =
        _eventScheduledAt ?? DateTime.now().add(const Duration(hours: 1));
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: current.hour, minute: current.minute),
    );

    if (picked == null || !mounted) {
      return;
    }

    final base =
        _eventScheduledAt ?? DateTime.now().add(const Duration(days: 1));
    final next = DateTime(
      base.year,
      base.month,
      base.day,
      picked.hour,
      picked.minute,
    );

    setState(() {
      _eventScheduledAt = next;
      if (_paymentDueAt == null || _paymentDueAt!.isAfter(next)) {
        _paymentDueAt = next.subtract(const Duration(days: 1));
      }
      _syncEventScheduleControllers();
    });
  }

  void _syncEventScheduleControllers() {
    if (_eventScheduledAt == null) {
      _eventDateController.clear();
      _eventTimeController.clear();
      return;
    }

    _eventDateController.text = _formatDateOnly(_eventScheduledAt!);
    _eventTimeController.text = _formatTimeOnly(_eventScheduledAt!);
    if (_paymentDueAt != null) {
      _paymentDueController.text = _formatDateTime(_paymentDueAt!);
    }
  }

  Future<void> _pickPaymentDueDate() async {
    final eventAt = _eventScheduledAt;
    if (eventAt == null) {
      AppToast.info(context, 'Pilih jadwal acara terlebih dahulu.');
      return;
    }

    final initial = _paymentDueAt ?? eventAt.subtract(const Duration(days: 1));
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime.now().subtract(const Duration(days: 1)),
      lastDate: eventAt,
    );

    if (picked == null || !mounted) {
      return;
    }

    final next = DateTime(
      picked.year,
      picked.month,
      picked.day,
      eventAt.hour,
      eventAt.minute,
    );

    setState(() {
      _paymentDueAt = next.isAfter(eventAt) ? eventAt : next;
      _paymentDueController.text = _formatDateTime(_paymentDueAt!);
    });
  }
}

class _OrderReferencePayload {
  const _OrderReferencePayload({
    required this.customers,
    required this.reservations,
  });

  final List<ManageCustomerItem> customers;
  final List<ManageReservationItem> reservations;
}

class _CustomerInputSection extends StatelessWidget {
  const _CustomerInputSection({
    required this.controller,
    required this.focusNode,
    required this.customers,
    required this.selectedCustomerId,
    required this.onSelected,
    required this.onManualChanged,
    required this.onClearSelection,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final List<ManageCustomerItem> customers;
  final int? selectedCustomerId;
  final ValueChanged<ManageCustomerItem?> onSelected;
  final ValueChanged<String> onManualChanged;
  final VoidCallback onClearSelection;

  @override
  Widget build(BuildContext context) {
    final selectedCustomer = customers
        .where((customer) => customer.id == selectedCustomerId)
        .firstOrNull;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Pelanggan',
          style: Theme.of(
            context,
          ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 8),
        Text(
          'Ketik nama pelanggan secara manual atau pilih dari data pelanggan yang sudah tersimpan.',
          style: Theme.of(context).textTheme.bodySmall?.copyWith(height: 1.4),
        ),
        const SizedBox(height: 14),
        RawAutocomplete<ManageCustomerItem>(
          textEditingController: controller,
          focusNode: focusNode,
          displayStringForOption: (option) => option.name,
          optionsBuilder: (textEditingValue) {
            final keyword = textEditingValue.text.trim().toLowerCase();

            if (keyword.isEmpty) {
              return customers.take(8);
            }

            return customers
                .where((customer) {
                  final name = customer.name.toLowerCase();
                  final phone = customer.phone?.toLowerCase() ?? '';

                  return name.contains(keyword) || phone.contains(keyword);
                })
                .take(8);
          },
          onSelected: onSelected,
          fieldViewBuilder:
              (context, textEditingController, focusNode, onFieldSubmitted) {
                return TextFormField(
                  controller: textEditingController,
                  focusNode: focusNode,
                  textInputAction: TextInputAction.next,
                  onChanged: onManualChanged,
                  validator: (value) {
                    if ((value ?? '').trim().isEmpty) {
                      return 'Nama pelanggan wajib diisi.';
                    }

                    return null;
                  },
                  decoration: InputDecoration(
                    labelText: 'Nama pelanggan',
                    hintText: 'Ketik nama atau pilih dari database',
                    suffixIcon: textEditingController.text.trim().isEmpty
                        ? null
                        : IconButton(
                            tooltip: 'Bersihkan',
                            onPressed: onClearSelection,
                            icon: const Icon(HeroiconsOutline.xMark),
                          ),
                  ),
                );
              },
          optionsViewBuilder: (context, onSelected, options) {
            final items = options.toList();

            return Align(
              alignment: Alignment.topLeft,
              child: Material(
                elevation: 6,
                borderRadius: BorderRadius.circular(18),
                child: Container(
                  width: MediaQuery.of(context).size.width - 40,
                  constraints: const BoxConstraints(maxHeight: 260),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: const Color(0xFFFFE8A3)),
                  ),
                  child: ListView.separated(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    shrinkWrap: true,
                    itemCount: items.length,
                    separatorBuilder: (context, index) =>
                        const Divider(height: 1),
                    itemBuilder: (context, index) {
                      final customer = items[index];
                      final subtitleParts = <String>[
                        if (customer.phone != null &&
                            customer.phone!.trim().isNotEmpty)
                          customer.phone!,
                      ];

                      return ListTile(
                        dense: true,
                        title: Text(customer.name),
                        subtitle: subtitleParts.isEmpty
                            ? null
                            : Text(subtitleParts.join(' | ')),
                        onTap: () => onSelected(customer),
                      );
                    },
                  ),
                ),
              ),
            );
          },
        ),
        const SizedBox(height: 10),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: const Color(0xFFFFFCF1),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFFFFE8A3)),
          ),
          child: Row(
            children: [
              Icon(
                selectedCustomer != null
                    ? HeroiconsOutline.userCircle
                    : HeroiconsOutline.pencilSquare,
                size: 18,
                color: const Color(0xFF004B36),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  selectedCustomer != null
                      ? 'Menggunakan data pelanggan: ${selectedCustomer.name}'
                      : controller.text.trim().isEmpty
                      ? 'Field ini opsional. Bisa dibiarkan kosong.'
                      : 'Menggunakan nama manual: ${controller.text.trim()}',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: const Color(0xFF004B36),
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ReservationSection extends StatelessWidget {
  const _ReservationSection({
    required this.reservations,
    required this.selectedReservationId,
    required this.onChanged,
    required this.selectedReservation,
  });

  final List<ManageReservationItem> reservations;
  final int? selectedReservationId;
  final ValueChanged<int?> onChanged;
  final ManageReservationItem? selectedReservation;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Data Reservasi',
          style: Theme.of(
            context,
          ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 8),
        Text(
          'Pilih reservasi yang sudah dicatat agar meja, jumlah tamu, dan pelanggan terisi otomatis.',
          style: Theme.of(context).textTheme.bodySmall?.copyWith(height: 1.4),
        ),
        const SizedBox(height: 14),
        if (reservations.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFFFFFCF1),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: const Color(0xFFFFE8A3)),
            ),
            child: const Text('Belum ada reservasi aktif yang siap dibuka.'),
          )
        else
          DropdownButtonFormField<int>(
            initialValue: selectedReservationId,
            decoration: const InputDecoration(labelText: 'Reservasi'),
            items: reservations
                .map(
                  (reservation) => DropdownMenuItem<int>(
                    value: reservation.id,
                    child: Text(
                      '${reservation.reservationCode} | ${reservation.customerName ?? 'Pelanggan umum'}',
                    ),
                  ),
                )
                .toList(),
            onChanged: onChanged,
            validator: (value) =>
                value == null ? 'Pilih reservasi terlebih dahulu.' : null,
          ),
      ],
    );
  }
}

class _EventScheduleSection extends StatelessWidget {
  const _EventScheduleSection({
    required this.dateController,
    required this.timeController,
    required this.scheduledAt,
    required this.onPickDate,
    required this.onPickTime,
  });

  final TextEditingController dateController;
  final TextEditingController timeController;
  final DateTime? scheduledAt;
  final VoidCallback onPickDate;
  final VoidCallback onPickTime;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Jadwal Acara',
          style: Theme.of(
            context,
          ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 8),
        Text(
          'Isi tanggal dan jam acara agar pengingat muncul tepat waktu.',
          style: Theme.of(context).textTheme.bodySmall?.copyWith(height: 1.4),
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: TextFormField(
                controller: dateController,
                readOnly: true,
                onTap: onPickDate,
                validator: (value) {
                  if ((value ?? '').trim().isEmpty) {
                    return 'Pilih tanggal acara.';
                  }

                  return null;
                },
                decoration: const InputDecoration(
                  labelText: 'Tanggal acara',
                  suffixIcon: Icon(HeroiconsOutline.calendarDays),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: TextFormField(
                controller: timeController,
                readOnly: true,
                onTap: onPickTime,
                validator: (value) {
                  if ((value ?? '').trim().isEmpty) {
                    return 'Pilih jam acara.';
                  }

                  return null;
                },
                decoration: const InputDecoration(
                  labelText: 'Jam acara',
                  suffixIcon: Icon(HeroiconsOutline.clock),
                ),
              ),
            ),
          ],
        ),
        if (scheduledAt != null) ...[
          const SizedBox(height: 10),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFFFFFCF1),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFFFFE8A3)),
            ),
            child: Row(
              children: [
                const Icon(
                  HeroiconsOutline.bellAlert,
                  size: 18,
                  color: Color(0xFF004B36),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Acara dijadwalkan pada ${_formatDateTime(scheduledAt!)}.',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: const Color(0xFF004B36),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _CateringPaymentSection extends StatelessWidget {
  const _CateringPaymentSection({
    required this.depositPercent,
    required this.paymentDueController,
    required this.cancellationPolicyController,
    required this.onDepositPercentChanged,
    required this.onPickPaymentDue,
  });

  final int depositPercent;
  final TextEditingController paymentDueController;
  final TextEditingController cancellationPolicyController;
  final ValueChanged<int> onDepositPercentChanged;
  final VoidCallback onPickPaymentDue;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFFFFCF1),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Ketentuan Pembayaran',
            style: Theme.of(
              context,
            ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 14),
          DropdownButtonFormField<int>(
            initialValue: depositPercent,
            decoration: const InputDecoration(labelText: 'Target DP'),
            items: const [20, 30, 40, 50]
                .map(
                  (value) => DropdownMenuItem<int>(
                    value: value,
                    child: Text('$value% dari total pesanan'),
                  ),
                )
                .toList(),
            onChanged: (value) {
              if (value != null) {
                onDepositPercentChanged(value);
              }
            },
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: paymentDueController,
            readOnly: true,
            onTap: onPickPaymentDue,
            decoration: const InputDecoration(
              labelText: 'Jatuh Tempo Pelunasan',
              suffixIcon: Icon(HeroiconsOutline.calendarDays),
            ),
            validator: (value) => (value ?? '').trim().isEmpty
                ? 'Pilih jatuh tempo pelunasan.'
                : null,
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: cancellationPolicyController,
            maxLines: 2,
            maxLength: 2000,
            decoration: const InputDecoration(
              labelText: 'Ketentuan Pembatalan (opsional)',
              hintText: 'Contoh: DP tidak dapat dikembalikan setelah H-2.',
            ),
          ),
        ],
      ),
    );
  }
}

class _ReservationInfoCard extends StatelessWidget {
  const _ReservationInfoCard({required this.reservation});

  final ManageReservationItem reservation;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFFFFCF1),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFFFE8A3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Ringkasan Reservasi',
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w800,
              color: const Color(0xFF004B36),
            ),
          ),
          const SizedBox(height: 12),
          _infoRow('Kode reservasi', reservation.reservationCode),
          _infoRow('Pelanggan', reservation.customerName ?? 'Pelanggan umum'),
          _infoRow(
            'Meja',
            reservation.tableCode == null
                ? 'Belum ditentukan'
                : tableDisplayName(
                    name: reservation.tableName,
                    code: reservation.tableCode,
                  ),
          ),
          _infoRow('Jumlah tamu', '${reservation.guestCount} orang'),
          _infoRow(
            'Waktu reservasi',
            reservation.reservedAt == null
                ? '-'
                : _formatDateTime(reservation.reservedAt!),
          ),
          if (reservation.notes != null && reservation.notes!.trim().isNotEmpty)
            _infoRow('Catatan', reservation.notes!),
        ],
      ),
    );
  }

  Widget _infoRow(String label, String value) {
    return Builder(
      builder: (context) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 108,
              child: Text(
                label,
                style: Theme.of(
                  context,
                ).textTheme.bodySmall?.copyWith(color: const Color(0xFF6E776C)),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                value,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: const Color(0xFF004B36),
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TableSection extends StatelessWidget {
  const _TableSection({
    required this.tablesState,
    required this.availableTables,
    required this.selectedTableId,
    required this.onChanged,
    required this.validator,
  });

  final AsyncValue<List<TableSummary>> tablesState;
  final List<TableSummary> availableTables;
  final int? selectedTableId;
  final ValueChanged<int?> onChanged;
  final String? Function(int?) validator;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Pilih Meja',
          style: Theme.of(
            context,
          ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 8),
        Text(
          'Hanya meja yang tersedia yang bisa dipakai untuk membuka tagihan baru.',
          style: Theme.of(context).textTheme.bodySmall?.copyWith(height: 1.4),
        ),
        const SizedBox(height: 14),
        tablesState.when(
          data: (_) {
            if (availableTables.isEmpty) {
              return const Text('Belum ada meja yang tersedia saat ini.');
            }

            return DropdownButtonFormField<int>(
              initialValue: selectedTableId,
              decoration: const InputDecoration(labelText: 'Meja'),
              selectedItemBuilder: (context) => availableTables
                  .map(
                    (table) => Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        '${tableDisplayTitle(name: table.name, code: table.code, area: table.area)} | ${tableCapacityLabel(table.capacity)}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  )
                  .toList(),
              items: availableTables
                  .map(
                    (table) => DropdownMenuItem<int>(
                      value: table.id,
                      child: _TableDropdownItem(table: table),
                    ),
                  )
                  .toList(),
              onChanged: onChanged,
              validator: validator,
            );
          },
          loading: () => const Padding(
            padding: EdgeInsets.symmetric(vertical: 12),
            child: Center(child: CircularProgressIndicator()),
          ),
          error: (error, _) => Text(error.toString()),
        ),
      ],
    );
  }
}

class _CapacitySummaryCard extends StatelessWidget {
  const _CapacitySummaryCard({
    required this.guestCount,
    required this.primaryTable,
    required this.selectedExtraTables,
    required this.combinedCapacity,
    required this.needsMultiTableSuggestion,
  });

  final int guestCount;
  final TableSummary primaryTable;
  final List<TableSummary> selectedExtraTables;
  final int combinedCapacity;
  final bool needsMultiTableSuggestion;

  @override
  Widget build(BuildContext context) {
    final combinedTableLabel = [
      tableDisplayName(name: primaryTable.name, code: primaryTable.code),
      ...selectedExtraTables.map(
        (table) => tableDisplayName(name: table.name, code: table.code),
      ),
    ].join(' + ');

    final isEnough = combinedCapacity >= guestCount;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFFFFCF1),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: isEnough ? const Color(0xFFFFE8A3) : const Color(0xFFE3B51C),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            selectedExtraTables.isEmpty
                ? 'Kapasitas meja utama ${primaryTable.capacity} kursi.'
                : 'Gabung meja aktif: $combinedTableLabel',
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: const Color(0xFF004B36),
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Jumlah tamu $guestCount orang | kapasitas terpilih $combinedCapacity kursi',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: const Color(0xFF6E776C),
              height: 1.4,
            ),
          ),
          if (needsMultiTableSuggestion) ...[
            const SizedBox(height: 10),
            Text(
              isEnough
                  ? 'Kapasitas sudah cukup untuk satu rombongan.'
                  : 'Jumlah tamu melebihi kursi meja utama. Tambahkan meja lain untuk Multi-table bill.',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: const Color(0xFF004B36),
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _MultiTableSection extends StatelessWidget {
  const _MultiTableSection({
    required this.extraTableCandidates,
    required this.selectedExtraTableIds,
    required this.onToggleTable,
  });

  final List<TableSummary> extraTableCandidates;
  final Set<int> selectedExtraTableIds;
  final ValueChanged<int> onToggleTable;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Gabung Meja',
          style: Theme.of(
            context,
          ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 8),
        Text(
          'Pilih meja tambahan untuk satu rombongan jika jumlah tamu melebihi kursi meja utama.',
          style: Theme.of(context).textTheme.bodySmall?.copyWith(height: 1.4),
        ),
        const SizedBox(height: 14),
        if (extraTableCandidates.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFFFFFCF1),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: const Color(0xFFFFE8A3)),
            ),
            child: const Text(
              'Tidak ada meja tambahan yang tersedia saat ini.',
            ),
          )
        else
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: extraTableCandidates
                .map(
                  (table) => _MultiTableChip(
                    table: table,
                    selected: selectedExtraTableIds.contains(table.id),
                    onTap: () => onToggleTable(table.id),
                  ),
                )
                .toList(),
          ),
      ],
    );
  }
}

class _MultiTableChip extends StatelessWidget {
  const _MultiTableChip({
    required this.table,
    required this.selected,
    required this.onTap,
  });

  final TableSummary table;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: onTap,
      child: Container(
        width: 160,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: selected ? const Color(0x140D6B3A) : const Color(0xFFFFFCF1),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: selected ? const Color(0xFF0D6B3A) : const Color(0xFFFFE8A3),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              tableDisplayTitle(
                name: table.name,
                code: table.code,
                area: table.area,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: const Color(0xFF004B36),
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              tableCapacityLabel(table.capacity),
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
    );
  }
}

class _TableDropdownItem extends StatelessWidget {
  const _TableDropdownItem({required this.table});

  final TableSummary table;

  static const _brandDeepGreen = Color(0xFF004B36);
  static const _textMuted = Color(0xFF6E776C);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            tableDisplayTitle(
              name: table.name,
              code: table.code,
              area: table.area,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              color: _brandDeepGreen,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            tableCapacityLabel(table.capacity),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(
              context,
            ).textTheme.bodySmall?.copyWith(color: _textMuted),
          ),
        ],
      ),
    );
  }
}

class _TypeChip extends StatelessWidget {
  const _TypeChip({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final foreground = selected ? Colors.white : const Color(0xFF004B36);

    return InkWell(
      borderRadius: BorderRadius.circular(999),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: selected ? const Color(0xFF0D6B3A) : const Color(0xFFFFF6D8),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: selected ? const Color(0xFF0D6B3A) : const Color(0xFFFFE8A3),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 16, color: foreground),
            const SizedBox(width: 8),
            Text(
              label,
              style: Theme.of(context).textTheme.labelLarge?.copyWith(
                color: foreground,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

String _formatDateTime(DateTime value) {
  String twoDigits(int number) => number.toString().padLeft(2, '0');

  return '${twoDigits(value.day)}/${twoDigits(value.month)}/${value.year} ${twoDigits(value.hour)}:${twoDigits(value.minute)}';
}

String _formatDateOnly(DateTime value) {
  String twoDigits(int number) => number.toString().padLeft(2, '0');

  return '${twoDigits(value.day)}/${twoDigits(value.month)}/${value.year}';
}

String _formatTimeOnly(DateTime value) {
  String twoDigits(int number) => number.toString().padLeft(2, '0');

  return '${twoDigits(value.hour)}:${twoDigits(value.minute)}';
}

extension<T> on Iterable<T> {
  T? get firstOrNull => isEmpty ? null : first;
}
