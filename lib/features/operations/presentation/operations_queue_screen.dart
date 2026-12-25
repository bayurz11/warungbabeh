import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:heroicons_flutter/heroicons_flutter.dart';
import 'package:restopos_mobile/app/session/access_profile.dart';
import 'package:restopos_mobile/app/session/session_controller.dart';
import 'package:restopos_mobile/app/utils/app_label.dart';
import 'package:restopos_mobile/app/utils/table_display.dart';
import 'package:restopos_mobile/app/widgets/app_back_button.dart';
import 'package:restopos_mobile/app/widgets/responsive_content.dart';
import 'package:restopos_mobile/app/widgets/app_toast.dart';
import 'package:restopos_mobile/app/widgets/swipe_back_wrapper.dart';
import 'package:restopos_mobile/features/operations/data/operations_repository.dart';

class OperationsQueueScreen extends ConsumerStatefulWidget {
  const OperationsQueueScreen({super.key, this.completedOnly = false});

  final bool completedOnly;

  static const _brandGreen = Color(0xFF0D6B3A);
  static const _brandDeepGreen = Color(0xFF004B36);
  static const _brandCream = Color(0xFFFFF6D8);
  static const _outline = Color(0xFFFFE8A3);
  static const _textMuted = Color(0xFF6E776C);

  @override
  ConsumerState<OperationsQueueScreen> createState() =>
      _OperationsQueueScreenState();
}

class _OperationsQueueScreenState extends ConsumerState<OperationsQueueScreen> {
  Timer? _pollingTimer;
  bool _pollingRefreshInProgress = false;
  Set<int> _knownIncomingIds = <int>{};
  bool _seededIncomingIds = false;
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  String _statusFilter = 'ALL';
  String _slaFilter = 'ALL';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _setupRealtimePolling();
    });
  }

  @override
  void dispose() {
    _pollingTimer?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(sessionControllerProvider).session;
    final accessProfile = AppAccessProfile.fromSession(session);
    final role = accessProfile.primaryRole.isEmpty
        ? 'operasional'
        : accessProfile.primaryRole;
    final isWaiterRole = role == 'waiter';
    final queueState = ref.watch(roleQueueProvider);
    final persona = _RoleQueuePersona.fromRole(role);
    final horizontalPadding = ResponsiveContent.horizontalPagePadding(context);

    ref.listen<AsyncValue<List<RoleQueueItem>>>(roleQueueProvider, (
      previous,
      next,
    ) {
      next.whenData((items) {
        _handleIncomingAlerts(items, role);
      });
    });

    return SwipeBackWrapper(
      child: Scaffold(
        appBar: AppBar(
          automaticallyImplyLeading: false,
          leading: const AppTopBackButton(),
          title: Text(
            widget.completedOnly
                ? persona.historyScreenTitle
                : persona.screenTitle,
          ),
        ),
        body: RefreshIndicator(
          onRefresh: () async => ref.invalidate(roleQueueProvider),
          child: queueState.when(
            data: (items) {
              final activeItems = items
                  .where((item) => !persona.isCompleted(item.status))
                  .toList();
              final completedItems = items
                  .where((item) => persona.isCompleted(item.status))
                  .toList()
                  .reversed
                  .toList();
              final filteredActiveItems = _applyQueueFilters(
                items: activeItems,
                completed: false,
                role: role,
              );
              final filteredCompletedItems = _applyQueueFilters(
                items: completedItems,
                completed: true,
                role: role,
              );
              final slaSummary = _SlaSummary.fromItems(activeItems, role);

              return ListView(
                padding: const EdgeInsets.fromLTRB(0, 8, 0, 24),
                children: [
                  ResponsiveContent(
                    horizontalPadding: horizontalPadding,
                    child: _QueueHeader(
                      persona: persona,
                      activeCount: activeItems.length,
                      completedCount: completedItems.length,
                      completedOnly: widget.completedOnly,
                      slaSummary: slaSummary,
                    ),
                  ),
                  const SizedBox(height: 18),
                  ResponsiveContent(
                    horizontalPadding: horizontalPadding,
                    child: _QueueFilterCard(
                      completedOnly: widget.completedOnly,
                      searchController: _searchController,
                      searchQuery: _searchQuery,
                      statusFilter: _statusFilter,
                      slaFilter: _slaFilter,
                      statusOptions: _statusOptions(
                        persona: persona,
                        completedOnly: widget.completedOnly,
                      ),
                      onSearchChanged: (value) {
                        setState(() {
                          _searchQuery = value.trim();
                        });
                      },
                      onStatusChanged: (value) {
                        setState(() {
                          _statusFilter = value;
                        });
                      },
                      onSlaChanged: widget.completedOnly
                          ? null
                          : (value) {
                              setState(() {
                                _slaFilter = value;
                              });
                            },
                      onReset: () {
                        setState(() {
                          _searchController.clear();
                          _searchQuery = '';
                          _statusFilter = 'ALL';
                          _slaFilter = 'ALL';
                        });
                      },
                    ),
                  ),
                  const SizedBox(height: 18),
                  if (!widget.completedOnly)
                    ResponsiveContent(
                      horizontalPadding: horizontalPadding,
                      child: _SectionCard(
                        title: persona.activeTitle,
                        subtitle: _filteredSubtitle(
                          base: persona.activeSubtitle(activeItems.length),
                          filteredCount: filteredActiveItems.length,
                          totalCount: activeItems.length,
                        ),
                        icon: persona.icon,
                        child: filteredActiveItems.isEmpty
                            ? _EmptyQueueState(message: persona.emptyLabel)
                            : _QueueItemsLayout(
                                items: filteredActiveItems,
                                persona: persona,
                                completed: false,
                                role: role,
                              ),
                      ),
                    ),
                  if (!widget.completedOnly && isWaiterRole) ...[
                    const SizedBox(height: 18),
                    ResponsiveContent(
                      horizontalPadding: horizontalPadding,
                      child: _SectionCard(
                        title: 'Riwayat Pengantaran',
                        subtitle:
                            'Pilih meja untuk melihat item yang sudah dan belum diantar.',
                        icon: HeroiconsOutline.clipboardDocumentCheck,
                        child:
                            filteredActiveItems.isEmpty &&
                                filteredCompletedItems.isEmpty
                            ? const _EmptyQueueState(
                                message:
                                    'Belum ada riwayat pengantaran yang bisa ditampilkan.',
                              )
                            : _WaiterDeliveryHistoryLayout(
                                items: [
                                  ...filteredActiveItems,
                                  ...filteredCompletedItems,
                                ],
                              ),
                      ),
                    ),
                  ],
                  if (widget.completedOnly || persona.showCompletedSection) ...[
                    if (!widget.completedOnly) const SizedBox(height: 18),
                    ResponsiveContent(
                      horizontalPadding: horizontalPadding,
                      child: _SectionCard(
                        title: persona.completedTitle,
                        subtitle: _filteredSubtitle(
                          base: persona.completedSubtitle(
                            completedItems.length,
                          ),
                          filteredCount: filteredCompletedItems.length,
                          totalCount: completedItems.length,
                        ),
                        icon: HeroiconsOutline.clock,
                        child: filteredCompletedItems.isEmpty
                            ? const _EmptyQueueState(
                                message:
                                    'Belum ada item selesai pada shift ini.',
                              )
                            : _QueueItemsLayout(
                                items: filteredCompletedItems.take(20).toList(),
                                persona: persona,
                                completed: true,
                                role: role,
                              ),
                      ),
                    ),
                  ],
                ],
              );
            },
            error: (error, _) => ListView(
              padding: const EdgeInsets.fromLTRB(0, 40, 0, 24),
              children: [
                ResponsiveContent(
                  horizontalPadding: horizontalPadding,
                  child: Column(
                    children: [
                      Text(
                        'Gagal memuat antrean kerja.',
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 8),
                      Text(error.toString(), textAlign: TextAlign.center),
                      const SizedBox(height: 16),
                      FilledButton(
                        onPressed: () => ref.invalidate(roleQueueProvider),
                        child: const Text('Coba lagi'),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            loading: () => const Center(child: CircularProgressIndicator()),
          ),
        ),
      ),
    );
  }

  void _setupRealtimePolling() {
    final session = ref.read(sessionControllerProvider).session;
    final role = AppAccessProfile.fromSession(session).primaryRole;
    final shouldPoll = role == 'kitchen' || role == 'bar';

    if (!shouldPoll) {
      return;
    }

    _pollingTimer?.cancel();
    _pollingTimer = Timer.periodic(const Duration(seconds: 20), (_) async {
      if (!mounted) {
        return;
      }

      if (_pollingRefreshInProgress) {
        return;
      }

      _pollingRefreshInProgress = true;
      try {
        final _ = await ref.refresh(roleQueueProvider.future);
      } catch (_) {
        // Pertahankan data terakhir; refresh berikutnya akan mencoba kembali.
      } finally {
        _pollingRefreshInProgress = false;
      }
    });
  }

  void _handleIncomingAlerts(List<RoleQueueItem> items, String role) {
    if (role != 'kitchen' && role != 'bar') {
      return;
    }

    final incomingItems = items.where((item) {
      if (role == 'kitchen') {
        return item.stationType == 'KITCHEN' &&
            {'WAITING', 'ACCEPTED', 'COOKING'}.contains(item.status);
      }

      return item.stationType == 'BAR' &&
          {'WAITING', 'ACCEPTED', 'PREPARING'}.contains(item.status);
    }).toList();

    final incomingIds = incomingItems.map((item) => item.id).toSet();

    if (!_seededIncomingIds) {
      _knownIncomingIds = incomingIds;
      _seededIncomingIds = true;
      return;
    }

    final newItems = incomingItems
        .where((item) => !_knownIncomingIds.contains(item.id))
        .toList();

    _knownIncomingIds = incomingIds;

    if (newItems.isEmpty || !mounted) {
      return;
    }

    final stationLabel = role == 'kitchen' ? 'kitchen' : 'bar';
    final firstItem = newItems.first;
    final tableLabel =
        firstItem.tableCode == null || firstItem.tableCode!.isEmpty
        ? firstItem.billNo
        : tableDisplayName(
            name: firstItem.tableName,
            code: firstItem.tableCode,
          );
    final message = newItems.length == 1
        ? 'Pesanan baru untuk $stationLabel: ${firstItem.menuName} | $tableLabel'
        : '${newItems.length} pesanan baru masuk ke antrean $stationLabel.';

    AppToast.info(context, message);
  }

  List<RoleQueueItem> _applyQueueFilters({
    required List<RoleQueueItem> items,
    required bool completed,
    required String role,
  }) {
    return items.where((item) {
      final matchesSearch =
          _searchQuery.isEmpty ||
          item.menuName.toLowerCase().contains(_searchQuery.toLowerCase()) ||
          item.orderNo.toLowerCase().contains(_searchQuery.toLowerCase()) ||
          item.billNo.toLowerCase().contains(_searchQuery.toLowerCase()) ||
          (item.tableCode?.toLowerCase().contains(_searchQuery.toLowerCase()) ??
              false) ||
          (item.tableName?.toLowerCase().contains(_searchQuery.toLowerCase()) ??
              false);

      if (!matchesSearch) {
        return false;
      }

      final matchesStatus =
          _statusFilter == 'ALL' || item.status == _statusFilter;
      if (!matchesStatus) {
        return false;
      }

      if (completed || _slaFilter == 'ALL') {
        return true;
      }

      return _queueSlaState(item, role).name == _slaFilter;
    }).toList();
  }
}

class _QueueItemsLayout extends StatelessWidget {
  const _QueueItemsLayout({
    required this.items,
    required this.persona,
    required this.completed,
    required this.role,
  });

  final List<RoleQueueItem> items;
  final _RoleQueuePersona persona;
  final bool completed;
  final String role;

  @override
  Widget build(BuildContext context) {
    if (completed && persona.screenTitle == 'Antrean Pramusaji') {
      return _WaiterHistoryLayout(items: items);
    }

    if (completed &&
        (persona.screenTitle == 'Antrean Dapur' ||
            persona.screenTitle == 'Antrean Bar')) {
      return _StationHistoryByDateLayout(items: items, persona: persona);
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;

        if (width < 820) {
          return Column(
            children: items
                .map(
                  (item) => Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: _QueueCard(
                      item: item,
                      persona: persona,
                      completed: completed,
                      role: role,
                    ),
                  ),
                )
                .toList(),
          );
        }

        final crossAxisCount = width >= 1180 ? 3 : 2;
        final aspectRatio = completed
            ? (width >= 1180 ? 1.34 : 1.18)
            : (width >= 1180 ? 1.22 : 1.08);

        return GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: items.length,
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: crossAxisCount,
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
            childAspectRatio: aspectRatio,
          ),
          itemBuilder: (context, index) {
            final item = items[index];

            return _QueueCard(
              item: item,
              persona: persona,
              completed: completed,
              role: role,
            );
          },
        );
      },
    );
  }
}

class _StationHistoryByDateLayout extends StatelessWidget {
  const _StationHistoryByDateLayout({
    required this.items,
    required this.persona,
  });

  final List<RoleQueueItem> items;
  final _RoleQueuePersona persona;

  @override
  Widget build(BuildContext context) {
    final groups = _StationHistoryDateGroup.fromItems(items);

    return Column(
      children: groups
          .map(
            (group) => Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: _StationHistoryDateCard(group: group, persona: persona),
            ),
          )
          .toList(),
    );
  }
}

class _StationHistoryDateGroup {
  const _StationHistoryDateGroup({
    required this.dateKey,
    required this.label,
    required this.items,
  });

  final DateTime dateKey;
  final String label;
  final List<RoleQueueItem> items;

  static List<_StationHistoryDateGroup> fromItems(List<RoleQueueItem> items) {
    final grouped = <DateTime, List<RoleQueueItem>>{};

    for (final item in items) {
      final timestamp = item.servedAt ?? item.readyAt;
      final local = timestamp ?? DateTime.now();
      final key = DateTime(local.year, local.month, local.day);
      grouped.putIfAbsent(key, () => <RoleQueueItem>[]).add(item);
    }

    final groups = grouped.entries.map((entry) {
      final sortedItems = [...entry.value]
        ..sort(
          (a, b) => (b.servedAt ?? b.readyAt ?? DateTime(2000)).compareTo(
            a.servedAt ?? a.readyAt ?? DateTime(2000),
          ),
        );

      return _StationHistoryDateGroup(
        dateKey: entry.key,
        label: _formatDateLabel(entry.key),
        items: sortedItems,
      );
    }).toList()..sort((a, b) => b.dateKey.compareTo(a.dateKey));

    return groups;
  }
}

class _StationHistoryDateCard extends StatelessWidget {
  const _StationHistoryDateCard({required this.group, required this.persona});

  final _StationHistoryDateGroup group;
  final _RoleQueuePersona persona;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: OperationsQueueScreen._outline),
        boxShadow: [
          BoxShadow(
            color: OperationsQueueScreen._brandDeepGreen.withValues(
              alpha: 0.05,
            ),
            blurRadius: 16,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: persona.accentColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  group.label,
                  style: Theme.of(context).textTheme.labelLarge?.copyWith(
                    color: persona.accentColor,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const Spacer(),
              Text(
                '${group.items.length} item',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: OperationsQueueScreen._textMuted,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          LayoutBuilder(
            builder: (context, constraints) {
              final width = constraints.maxWidth;

              if (width < 820) {
                return Column(
                  children: group.items
                      .map(
                        (item) => Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: _QueueCard(
                            item: item,
                            persona: persona,
                            completed: true,
                            role: persona.screenTitle == 'Antrean Dapur'
                                ? 'kitchen'
                                : 'bar',
                          ),
                        ),
                      )
                      .toList(),
                );
              }

              final crossAxisCount = width >= 1180 ? 3 : 2;
              final aspectRatio = width >= 1180 ? 1.34 : 1.18;

              return GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: group.items.length,
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: crossAxisCount,
                  crossAxisSpacing: 12,
                  mainAxisSpacing: 12,
                  childAspectRatio: aspectRatio,
                ),
                itemBuilder: (context, index) {
                  return _QueueCard(
                    item: group.items[index],
                    persona: persona,
                    completed: true,
                    role: persona.screenTitle == 'Antrean Dapur'
                        ? 'kitchen'
                        : 'bar',
                  );
                },
              );
            },
          ),
        ],
      ),
    );
  }
}

class _WaiterHistoryLayout extends StatelessWidget {
  const _WaiterHistoryLayout({required this.items});

  final List<RoleQueueItem> items;

  @override
  Widget build(BuildContext context) {
    final groups = _WaiterHistoryGroup.fromItems(items);

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;

        if (width < 820) {
          return Column(
            children: groups
                .map(
                  (group) => Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: _WaiterHistoryCard(group: group),
                  ),
                )
                .toList(),
          );
        }

        const spacing = 12.0;
        final columns = width >= 1100 ? 2 : 1;
        final cardWidth = (width - (spacing * (columns - 1))) / columns;

        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: groups
              .map(
                (group) => SizedBox(
                  width: cardWidth,
                  child: _WaiterHistoryCard(group: group),
                ),
              )
              .toList(),
        );
      },
    );
  }
}

class _WaiterDeliveryHistoryLayout extends StatelessWidget {
  const _WaiterDeliveryHistoryLayout({required this.items});

  final List<RoleQueueItem> items;

  @override
  Widget build(BuildContext context) {
    final groups = _WaiterDeliveryGroup.fromItems(items);

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;

        if (width < 920) {
          return Column(
            children: groups
                .map(
                  (group) => Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: _WaiterDeliveryCard(group: group),
                  ),
                )
                .toList(),
          );
        }

        const spacing = 12.0;
        final columns = width >= 1100 ? 2 : 1;
        final cardWidth = (width - (spacing * (columns - 1))) / columns;

        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: groups
              .map(
                (group) => SizedBox(
                  width: cardWidth,
                  child: _WaiterDeliveryCard(group: group),
                ),
              )
              .toList(),
        );
      },
    );
  }
}

class _QueueHeader extends StatelessWidget {
  const _QueueHeader({
    required this.persona,
    required this.activeCount,
    required this.completedCount,
    required this.completedOnly,
    required this.slaSummary,
  });

  final _RoleQueuePersona persona;
  final int activeCount;
  final int completedCount;
  final bool completedOnly;
  final _SlaSummary slaSummary;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            OperationsQueueScreen._brandGreen,
            OperationsQueueScreen._brandDeepGreen,
          ],
        ),
        borderRadius: BorderRadius.circular(28),
        boxShadow: [
          BoxShadow(
            color: OperationsQueueScreen._brandDeepGreen.withValues(
              alpha: 0.14,
            ),
            blurRadius: 24,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            completedOnly ? persona.historyHeaderTitle : persona.headerTitle,
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
              color: Colors.white,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            completedOnly
                ? persona.historyHeaderSubtitle
                : persona.headerSubtitle,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: OperationsQueueScreen._brandCream.withValues(alpha: 0.95),
              height: 1.45,
            ),
          ),
          const SizedBox(height: 18),
          if (completedOnly)
            _HeaderStat(
              label: 'Selesai',
              value: '$completedCount',
              icon: HeroiconsOutline.checkBadge,
              color: const Color(0xFFFFE7A8),
            )
          else
            Row(
              children: [
                Expanded(
                  child: _HeaderStat(
                    label: 'Aktif',
                    value: '$activeCount',
                    icon: persona.icon,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _HeaderStat(
                    label: 'Selesai',
                    value: '$completedCount',
                    icon: HeroiconsOutline.checkBadge,
                    color: const Color(0xFFFFE7A8),
                  ),
                ),
              ],
            ),
          if (!completedOnly) ...[
            const SizedBox(height: 12),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                _MiniHeaderPill(
                  label: '${slaSummary.normalCount} aman',
                  color: const Color(0xFFB9E4C9),
                ),
                _MiniHeaderPill(
                  label: '${slaSummary.warningCount} dipantau',
                  color: const Color(0xFFFFE7A8),
                ),
                _MiniHeaderPill(
                  label: '${slaSummary.criticalCount} lewat target',
                  color: const Color(0xFFF2C5A8),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _QueueFilterCard extends StatelessWidget {
  const _QueueFilterCard({
    required this.completedOnly,
    required this.searchController,
    required this.searchQuery,
    required this.statusFilter,
    required this.slaFilter,
    required this.statusOptions,
    required this.onSearchChanged,
    required this.onStatusChanged,
    required this.onSlaChanged,
    required this.onReset,
  });

  final bool completedOnly;
  final TextEditingController searchController;
  final String searchQuery;
  final String statusFilter;
  final String slaFilter;
  final List<String> statusOptions;
  final ValueChanged<String> onSearchChanged;
  final ValueChanged<String> onStatusChanged;
  final ValueChanged<String>? onSlaChanged;
  final VoidCallback onReset;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: OperationsQueueScreen._outline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Filter Antrean',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: OperationsQueueScreen._brandDeepGreen,
                  ),
                ),
              ),
              TextButton(onPressed: onReset, child: const Text('Reset')),
            ],
          ),
          const SizedBox(height: 12),
          TextField(
            controller: searchController,
            onChanged: onSearchChanged,
            textInputAction: TextInputAction.search,
            decoration: const InputDecoration(
              hintText: 'Cari menu, order, bill, atau meja',
              prefixIcon: Icon(HeroiconsOutline.magnifyingGlass),
            ),
          ),
          const SizedBox(height: 14),
          Text(
            'Status',
            style: Theme.of(context).textTheme.labelLarge?.copyWith(
              color: OperationsQueueScreen._brandDeepGreen,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: statusOptions
                .map(
                  (option) => ChoiceChip(
                    label: Text(
                      option == 'ALL' ? 'Semua' : formatOrderStatus(option),
                    ),
                    selected: statusFilter == option,
                    onSelected: (_) => onStatusChanged(option),
                  ),
                )
                .toList(),
          ),
          if (!completedOnly && onSlaChanged != null) ...[
            const SizedBox(height: 14),
            Text(
              'SLA',
              style: Theme.of(context).textTheme.labelLarge?.copyWith(
                color: OperationsQueueScreen._brandDeepGreen,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _buildSlaChip('ALL', 'Semua'),
                _buildSlaChip('normal', 'Aman'),
                _buildSlaChip('warning', 'Dipantau'),
                _buildSlaChip('critical', 'Lewat target'),
              ],
            ),
          ],
          if (searchQuery.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(
                'Pencarian aktif: "$searchQuery"',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: OperationsQueueScreen._textMuted,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildSlaChip(String value, String label) {
    return Builder(
      builder: (context) => ChoiceChip(
        label: Text(label),
        selected: slaFilter == value,
        onSelected: (_) => onSlaChanged?.call(value),
      ),
    );
  }
}

class _QueueCard extends ConsumerStatefulWidget {
  const _QueueCard({
    required this.item,
    required this.persona,
    required this.completed,
    required this.role,
  });

  final RoleQueueItem item;
  final _RoleQueuePersona persona;
  final bool completed;
  final String role;

  @override
  ConsumerState<_QueueCard> createState() => _QueueCardState();
}

class _QueueCardState extends ConsumerState<_QueueCard> {
  bool _submitting = false;

  @override
  Widget build(BuildContext context) {
    final actions = widget.persona.actionsFor(widget.item.status);
    final baseColor = widget.completed
        ? const Color(0xFF8A958B)
        : widget.persona.accentColor;
    final slaState = _queueSlaState(widget.item, widget.role);
    final waitLabel = _queueWaitingLabel(widget.item, widget.role);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: widget.completed
              ? const Color(0xFFE8E3CF)
              : OperationsQueueScreen._outline,
        ),
        boxShadow: [
          BoxShadow(
            color: OperationsQueueScreen._brandDeepGreen.withValues(
              alpha: 0.05,
            ),
            blurRadius: 16,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  color: baseColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Icon(
                  widget.completed
                      ? HeroiconsOutline.checkBadge
                      : widget.persona.icon,
                  color: baseColor,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.item.menuName,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: OperationsQueueScreen._brandDeepGreen,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '${widget.item.qty} item - ${widget.item.orderNo}',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: OperationsQueueScreen._textMuted,
                        height: 1.4,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      widget.item.billNo,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: OperationsQueueScreen._textMuted,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _Badge(
                label: widget.persona.statusLabel(widget.item.status),
                color: baseColor,
              ),
              _Badge(
                label: formatStationType(widget.item.stationType),
                color: const Color(0xFF004B36),
              ),
              if (!widget.completed)
                _Badge(label: _slaLabel(slaState), color: _slaColor(slaState)),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              if (widget.item.tableName != null &&
                  widget.item.tableName!.isNotEmpty)
                _InfoPanel(
                  icon: HeroiconsOutline.mapPin,
                  label: 'Meja',
                  value: tableDisplayName(
                    name: widget.item.tableName,
                    code: widget.item.tableCode,
                  ),
                ),
              if (widget.item.customerName != null &&
                  widget.item.customerName!.isNotEmpty)
                _InfoPanel(
                  icon: HeroiconsOutline.user,
                  label: 'Pelanggan',
                  value: widget.item.customerName!,
                ),
              if (widget.item.notes != null && widget.item.notes!.isNotEmpty)
                _InfoPanel(
                  icon: HeroiconsOutline.chatBubbleLeftRight,
                  label: 'Catatan',
                  value: widget.item.notes!,
                  emphasize: true,
                  fullWidth: true,
                ),
              if (!widget.completed)
                _InfoPanel(
                  icon: HeroiconsOutline.clock,
                  label: 'Waktu antrean',
                  value: waitLabel,
                  emphasize: slaState != _QueueSlaState.normal,
                ),
              if ((widget.item.tableName == null ||
                      widget.item.tableName!.isEmpty) &&
                  (widget.item.customerName == null ||
                      widget.item.customerName!.isEmpty) &&
                  (widget.item.notes == null || widget.item.notes!.isEmpty))
                const _InfoPanel(
                  icon: HeroiconsOutline.informationCircle,
                  label: 'Informasi tambahan',
                  value: 'Tidak ada catatan tambahan untuk item ini.',
                  fullWidth: true,
                ),
            ],
          ),
          if (actions.isNotEmpty && !widget.completed) ...[
            const SizedBox(height: 14),
            LayoutBuilder(
              builder: (context, constraints) {
                final isCompact = constraints.maxWidth < 360;

                if (isCompact) {
                  return Column(
                    children: actions
                        .asMap()
                        .entries
                        .map(
                          (entry) => Padding(
                            padding: EdgeInsets.only(
                              bottom: entry.key == actions.length - 1 ? 0 : 10,
                            ),
                            child: _QueueActionButton(
                              label: entry.value.label,
                              primary: entry.key == 0,
                              loading: _submitting,
                              onTap: _submitting
                                  ? null
                                  : () => _updateStatus(entry.value.status),
                            ),
                          ),
                        )
                        .toList(),
                  );
                }

                return Row(
                  children: actions
                      .asMap()
                      .entries
                      .map(
                        (entry) => Expanded(
                          child: Padding(
                            padding: EdgeInsets.only(
                              right: entry.key == actions.length - 1 ? 0 : 10,
                            ),
                            child: _QueueActionButton(
                              label: entry.value.label,
                              primary: entry.key == 0,
                              loading: _submitting,
                              onTap: _submitting
                                  ? null
                                  : () => _updateStatus(entry.value.status),
                            ),
                          ),
                        ),
                      )
                      .toList(),
                );
              },
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _updateStatus(String status) async {
    setState(() {
      _submitting = true;
    });

    try {
      await ref
          .read(operationsRepositoryProvider)
          .updateOrderItemStatus(orderItemId: widget.item.id, status: status);

      ref.invalidate(roleQueueProvider);

      if (!mounted) {
        return;
      }

      AppToast.success(
        context,
        'Status item diperbarui ke ${widget.persona.statusLabel(status)}.',
      );
    } on DioException catch (error) {
      if (!mounted) {
        return;
      }

      final data = error.response?.data;
      final message = data is Map<String, dynamic> && data['message'] is String
          ? data['message'] as String
          : 'Gagal memperbarui status item.';

      AppToast.error(context, message);
    } finally {
      if (mounted) {
        setState(() {
          _submitting = false;
        });
      }
    }
  }
}

class _QueueActionButton extends StatelessWidget {
  const _QueueActionButton({
    required this.label,
    required this.primary,
    required this.loading,
    this.onTap,
  });

  final String label;
  final bool primary;
  final bool loading;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final child = loading
        ? SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: primary ? Colors.white : const Color(0xFF0D6B3A),
            ),
          )
        : Text(label, textAlign: TextAlign.center);

    final style = primary
        ? FilledButton.styleFrom(
            minimumSize: const Size.fromHeight(48),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            textStyle: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w800,
            ),
          )
        : OutlinedButton.styleFrom(
            minimumSize: const Size.fromHeight(48),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            side: const BorderSide(color: Color(0xFFB9D9C6)),
            foregroundColor: const Color(0xFF0D6B3A),
            backgroundColor: const Color(0xFFF5FBF7),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            textStyle: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
            ),
          );

    return primary
        ? FilledButton(onPressed: onTap, style: style, child: child)
        : OutlinedButton(onPressed: onTap, style: style, child: child);
  }
}

class _RoleQueuePersona {
  const _RoleQueuePersona({
    required this.screenTitle,
    required this.historyScreenTitle,
    required this.headerTitle,
    required this.headerSubtitle,
    required this.historyHeaderTitle,
    required this.historyHeaderSubtitle,
    required this.emptyLabel,
    required this.icon,
    required this.accentColor,
    required this.transitions,
    required this.showCompletedSection,
    required this.completedStatuses,
    required this.activeTitle,
    required this.completedTitle,
  });

  final String screenTitle;
  final String historyScreenTitle;
  final String headerTitle;
  final String headerSubtitle;
  final String historyHeaderTitle;
  final String historyHeaderSubtitle;
  final String emptyLabel;
  final IconData icon;
  final Color accentColor;
  final Map<String, List<_StatusAction>> transitions;
  final bool showCompletedSection;
  final Set<String> completedStatuses;
  final String activeTitle;
  final String completedTitle;

  factory _RoleQueuePersona.fromRole(String role) {
    if (role == 'waiter') {
      return const _RoleQueuePersona(
        screenTitle: 'Antrean Pramusaji',
        historyScreenTitle: 'Riwayat Pramusaji',
        headerTitle: 'Siap Antar ke Tamu',
        headerSubtitle:
            'Daftar item yang sudah siap dari dapur dan bar untuk segera diantar ke meja.',
        historyHeaderTitle: 'Riwayat Pramusaji',
        historyHeaderSubtitle:
            'Pantau item yang sudah selesai diantar pada shift berjalan.',
        emptyLabel: 'Belum ada item siap untuk diantar.',
        icon: HeroiconsOutline.truck,
        accentColor: Color(0xFF0D6B3A),
        showCompletedSection: false,
        completedStatuses: {'SERVED', 'CANCELLED'},
        activeTitle: 'Siap Diantar',
        completedTitle: 'Riwayat Selesai',
        transitions: {
          'READY': [
            _StatusAction(status: 'SERVED', label: 'Tandai Sudah Diantar'),
          ],
        },
      );
    }

    if (role == 'bar') {
      return const _RoleQueuePersona(
        screenTitle: 'Antrean Bar',
        historyScreenTitle: 'Riwayat Bar',
        headerTitle: 'Produksi Minuman',
        headerSubtitle:
            'Pantau antrean minuman yang sedang diproses dan lihat riwayat item yang sudah selesai.',
        historyHeaderTitle: 'Riwayat Produksi Bar',
        historyHeaderSubtitle:
            'Daftar item minuman yang sudah selesai diproses pada shift berjalan.',
        emptyLabel: 'Belum ada item bar yang masuk antrean.',
        icon: HeroiconsOutline.beaker,
        accentColor: Color(0xFFE3B51C),
        showCompletedSection: false,
        completedStatuses: {'READY', 'SERVED', 'CANCELLED'},
        activeTitle: 'Antrean Aktif',
        completedTitle: 'Riwayat Selesai',
        transitions: {
          'WAITING': [
            _StatusAction(status: 'ACCEPTED', label: 'Terima'),
            _StatusAction(status: 'PREPARING', label: 'Mulai Racik'),
            _StatusAction(status: 'READY', label: 'Siap'),
          ],
          'ACCEPTED': [
            _StatusAction(status: 'PREPARING', label: 'Mulai Racik'),
            _StatusAction(status: 'READY', label: 'Siap'),
          ],
          'PREPARING': [_StatusAction(status: 'READY', label: 'Siap')],
        },
      );
    }

    if (role == 'kitchen') {
      return const _RoleQueuePersona(
        screenTitle: 'Antrean Dapur',
        historyScreenTitle: 'Riwayat Dapur',
        headerTitle: 'Produksi Dapur',
        headerSubtitle:
            'Pantau antrean dapur yang sedang diproses dan lihat riwayat item yang sudah selesai.',
        historyHeaderTitle: 'Riwayat Produksi Dapur',
        historyHeaderSubtitle:
            'Daftar item makanan yang sudah selesai diproses pada shift berjalan.',
        emptyLabel: 'Belum ada item dapur yang masuk antrean.',
        icon: HeroiconsOutline.fire,
        accentColor: Color(0xFF004B36),
        showCompletedSection: false,
        completedStatuses: {'READY', 'SERVED', 'CANCELLED'},
        activeTitle: 'Antrean Aktif',
        completedTitle: 'Riwayat Selesai',
        transitions: {
          'WAITING': [
            _StatusAction(status: 'ACCEPTED', label: 'Terima'),
            _StatusAction(status: 'COOKING', label: 'Mulai Masak'),
            _StatusAction(status: 'READY', label: 'Siap'),
          ],
          'ACCEPTED': [
            _StatusAction(status: 'COOKING', label: 'Mulai Masak'),
            _StatusAction(status: 'READY', label: 'Siap'),
          ],
          'COOKING': [_StatusAction(status: 'READY', label: 'Siap')],
        },
      );
    }

    return const _RoleQueuePersona(
      screenTitle: 'Antrean Operasional',
      historyScreenTitle: 'Riwayat Operasional',
      headerTitle: 'Antrean Kerja',
      headerSubtitle:
          'Gunakan layar ini untuk memantau pekerjaan aktif sesuai peran Anda.',
      historyHeaderTitle: 'Riwayat Operasional',
      historyHeaderSubtitle:
          'Pantau item yang telah selesai diproses sesuai peran Anda.',
      emptyLabel: 'Belum ada antrean kerja.',
      icon: HeroiconsOutline.queueList,
      accentColor: Color(0xFF0D6B3A),
      showCompletedSection: false,
      completedStatuses: {'READY', 'SERVED', 'CANCELLED'},
      activeTitle: 'Antrean Aktif',
      completedTitle: 'Riwayat Selesai',
      transitions: {},
    );
  }

  List<_StatusAction> actionsFor(String status) =>
      transitions[status] ?? const [];

  bool isCompleted(String status) {
    return completedStatuses.contains(status);
  }

  String activeSubtitle(int count) {
    if (count == 0) {
      return 'Tidak ada item aktif saat ini.';
    }

    return '$count item perlu dipantau atau diproses.';
  }

  String completedSubtitle(int count) {
    if (count == 0) {
      return 'Belum ada item selesai pada shift ini.';
    }

    return '$count item terakhir yang sudah selesai diproses.';
  }

  String statusLabel(String status) {
    return formatOrderStatus(status);
  }
}

class _HeaderStat extends StatelessWidget {
  const _HeaderStat({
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
        color: Colors.white.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Colors.white.withValues(alpha: 0.86),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  value,
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    color: Colors.white,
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

class _SectionCard extends StatelessWidget {
  const _SectionCard({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.child,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: OperationsQueueScreen._outline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: OperationsQueueScreen._brandGreen.withValues(
                    alpha: 0.08,
                  ),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(icon, color: OperationsQueueScreen._brandDeepGreen),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: OperationsQueueScreen._brandDeepGreen,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: OperationsQueueScreen._textMuted,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          child,
        ],
      ),
    );
  }
}

class _WaiterHistoryGroup {
  const _WaiterHistoryGroup({
    required this.tableCode,
    required this.tableName,
    required this.lastServedAt,
    required this.items,
  });

  final String tableCode;
  final String tableName;
  final DateTime? lastServedAt;
  final List<RoleQueueItem> items;

  static List<_WaiterHistoryGroup> fromItems(List<RoleQueueItem> items) {
    final grouped = <String, List<RoleQueueItem>>{};

    for (final item in items) {
      final key =
          '${item.tableCode ?? 'NON_TABLE'}::${item.tableName ?? 'Transaksi tanpa meja'}';
      grouped.putIfAbsent(key, () => []).add(item);
    }

    final groups =
        grouped.entries.map((entry) {
          final parts = entry.key.split('::');
          final groupedItems = [...entry.value]
            ..sort(
              (a, b) => (b.servedAt ?? b.readyAt ?? DateTime(2000)).compareTo(
                a.servedAt ?? a.readyAt ?? DateTime(2000),
              ),
            );

          return _WaiterHistoryGroup(
            tableCode: parts.first,
            tableName: parts.last,
            lastServedAt:
                groupedItems.first.servedAt ?? groupedItems.first.readyAt,
            items: groupedItems,
          );
        }).toList()..sort(
          (a, b) => (b.lastServedAt ?? DateTime(2000)).compareTo(
            a.lastServedAt ?? DateTime(2000),
          ),
        );

    return groups;
  }
}

class _WaiterDeliveryGroup {
  const _WaiterDeliveryGroup({
    required this.tableCode,
    required this.tableName,
    required this.lastActivityAt,
    required this.pendingItems,
    required this.deliveredItems,
  });

  final String tableCode;
  final String tableName;
  final DateTime? lastActivityAt;
  final List<RoleQueueItem> pendingItems;
  final List<RoleQueueItem> deliveredItems;

  int get totalItems => pendingItems.length + deliveredItems.length;

  static List<_WaiterDeliveryGroup> fromItems(List<RoleQueueItem> items) {
    final grouped = <String, List<RoleQueueItem>>{};

    for (final item in items) {
      final key =
          '${item.tableCode ?? 'NON_TABLE'}::${item.tableName ?? 'Non-table transaction'}';
      grouped.putIfAbsent(key, () => []).add(item);
    }

    final groups =
        grouped.entries.map((entry) {
          final parts = entry.key.split('::');
          final groupedItems = [...entry.value]
            ..sort(
              (a, b) => (b.servedAt ?? b.readyAt ?? DateTime(2000)).compareTo(
                a.servedAt ?? a.readyAt ?? DateTime(2000),
              ),
            );

          final pendingItems = groupedItems
              .where(
                (item) => item.status != 'SERVED' && item.status != 'CANCELLED',
              )
              .toList();
          final deliveredItems = groupedItems
              .where((item) => item.status == 'SERVED')
              .toList();

          return _WaiterDeliveryGroup(
            tableCode: parts.first,
            tableName: parts.last,
            lastActivityAt: groupedItems.isEmpty
                ? null
                : groupedItems.first.servedAt ?? groupedItems.first.readyAt,
            pendingItems: pendingItems,
            deliveredItems: deliveredItems,
          );
        }).toList()..sort(
          (a, b) => (b.lastActivityAt ?? DateTime(2000)).compareTo(
            a.lastActivityAt ?? DateTime(2000),
          ),
        );

    return groups;
  }
}

class _WaiterHistoryCard extends StatelessWidget {
  const _WaiterHistoryCard({required this.group});

  final _WaiterHistoryGroup group;

  @override
  Widget build(BuildContext context) {
    final title = group.tableCode == 'NON_TABLE'
        ? group.tableName
        : tableDisplayName(name: group.tableName, code: group.tableCode);

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: OperationsQueueScreen._outline),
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
                  color: OperationsQueueScreen._brandGreen.withValues(
                    alpha: 0.10,
                  ),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(
                  HeroiconsOutline.checkBadge,
                  color: OperationsQueueScreen._brandDeepGreen,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: OperationsQueueScreen._brandDeepGreen,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${group.items.length} item sudah diantarkan',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: OperationsQueueScreen._textMuted,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFFFFFCF1),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Text(
              group.lastServedAt == null
                  ? '$title sudah diantarkan.'
                  : '$title sudah diantarkan pada ${_formatDateTime(group.lastServedAt!)}.',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: OperationsQueueScreen._brandDeepGreen,
                fontWeight: FontWeight.w700,
                height: 1.4,
              ),
            ),
          ),
          const SizedBox(height: 12),
          ...group.items.map(
            (item) => Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: const Color(0xFFE8E3CF)),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            item.menuName,
                            style: Theme.of(context).textTheme.bodyMedium
                                ?.copyWith(
                                  color: OperationsQueueScreen._brandDeepGreen,
                                  fontWeight: FontWeight.w700,
                                ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '${item.qty} item • ${item.orderNo}',
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(
                                  color: OperationsQueueScreen._textMuted,
                                ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    Text(
                      _formatTime(item.servedAt ?? item.readyAt),
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: OperationsQueueScreen._textMuted,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _WaiterDeliveryCard extends StatelessWidget {
  const _WaiterDeliveryCard({required this.group});

  final _WaiterDeliveryGroup group;

  @override
  Widget build(BuildContext context) {
    final title = group.tableCode == 'NON_TABLE'
        ? group.tableName
        : tableDisplayName(name: group.tableName, code: group.tableCode);
    final subtitle = group.lastActivityAt == null
        ? '${group.totalItems} item tercatat'
        : 'Aktivitas terakhir ${_formatDateTime(group.lastActivityAt!)}';

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: OperationsQueueScreen._outline),
        boxShadow: [
          BoxShadow(
            color: OperationsQueueScreen._brandDeepGreen.withValues(
              alpha: 0.05,
            ),
            blurRadius: 16,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          tilePadding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
          childrenPadding: const EdgeInsets.fromLTRB(18, 0, 18, 18),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
          ),
          collapsedShape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
          ),
          leading: Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: OperationsQueueScreen._brandGreen.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Icon(
              HeroiconsOutline.truck,
              color: OperationsQueueScreen._brandDeepGreen,
            ),
          ),
          title: Text(
            title,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w800,
              color: OperationsQueueScreen._brandDeepGreen,
            ),
          ),
          subtitle: Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              subtitle,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: OperationsQueueScreen._textMuted,
              ),
            ),
          ),
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _Badge(
                  label: '${group.pendingItems.length} menunggu antar',
                  color: const Color(0xFFE3B51C),
                ),
                _Badge(
                  label: '${group.deliveredItems.length} sudah diantar',
                  color: OperationsQueueScreen._brandGreen,
                ),
              ],
            ),
            const SizedBox(height: 14),
            if (group.pendingItems.isNotEmpty) ...[
              _DeliverySectionTitle(
                title: 'Menunggu Pengantaran',
                count: group.pendingItems.length,
                color: const Color(0xFFE3B51C),
              ),
              const SizedBox(height: 8),
              ...group.pendingItems.map(
                (item) => Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: _DeliveryItemTile(
                    item: item,
                    statusLabel: 'Ready',
                    statusColor: const Color(0xFFE3B51C),
                    timeLabel: 'Siap',
                    timestamp: item.readyAt,
                  ),
                ),
              ),
              const SizedBox(height: 6),
            ],
            if (group.deliveredItems.isNotEmpty) ...[
              _DeliverySectionTitle(
                title: 'Sudah Diantar',
                count: group.deliveredItems.length,
                color: OperationsQueueScreen._brandGreen,
              ),
              const SizedBox(height: 8),
              ...group.deliveredItems.map(
                (item) => Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: _DeliveryItemTile(
                    item: item,
                    statusLabel: 'Diantar',
                    statusColor: OperationsQueueScreen._brandGreen,
                    timeLabel: 'Diantar',
                    timestamp: item.servedAt ?? item.readyAt,
                  ),
                ),
              ),
            ],
            if (group.pendingItems.isEmpty && group.deliveredItems.isEmpty)
              const _EmptyQueueState(
                message: 'Belum ada aktivitas pengantaran untuk meja ini.',
              ),
          ],
        ),
      ),
    );
  }
}

class _DeliverySectionTitle extends StatelessWidget {
  const _DeliverySectionTitle({
    required this.title,
    required this.count,
    required this.color,
  });

  final String title;
  final int count;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
              color: OperationsQueueScreen._brandDeepGreen,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        _Badge(label: '$count item', color: color),
      ],
    );
  }
}

class _DeliveryItemTile extends StatelessWidget {
  const _DeliveryItemTile({
    required this.item,
    required this.statusLabel,
    required this.statusColor,
    required this.timeLabel,
    required this.timestamp,
  });

  final RoleQueueItem item;
  final String statusLabel;
  final Color statusColor;
  final String timeLabel;
  final DateTime? timestamp;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFFFFCF1),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFFFF0BA)),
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
                      item.menuName,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: OperationsQueueScreen._brandDeepGreen,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${item.qty} item • ${item.orderNo}',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: OperationsQueueScreen._textMuted,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              _Badge(label: statusLabel, color: statusColor),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _MiniInfoChip(
                icon: HeroiconsOutline.clock,
                text: '$timeLabel ${_formatTime(timestamp)}',
              ),
              _MiniInfoChip(
                icon: HeroiconsOutline.buildingStorefront,
                text: formatStationType(item.stationType),
              ),
              if (item.notes != null && item.notes!.isNotEmpty)
                _MiniInfoChip(
                  icon: HeroiconsOutline.chatBubbleLeftRight,
                  text: item.notes!,
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MiniInfoChip extends StatelessWidget {
  const _MiniInfoChip({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: const Color(0xFFE8E3CF)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: OperationsQueueScreen._textMuted),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              text,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: OperationsQueueScreen._brandDeepGreen,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

String _formatDateTime(DateTime value) {
  final local = value.isUtc ? value.toLocal() : value;
  final day = local.day.toString().padLeft(2, '0');
  final month = local.month.toString().padLeft(2, '0');
  final hour = local.hour.toString().padLeft(2, '0');
  final minute = local.minute.toString().padLeft(2, '0');

  return '$day/$month/${local.year} $hour:$minute';
}

String _formatDateLabel(DateTime value) {
  const monthNames = <String>[
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'Mei',
    'Jun',
    'Jul',
    'Agu',
    'Sep',
    'Okt',
    'Nov',
    'Des',
  ];

  final local = value.isUtc ? value.toLocal() : value;
  final day = local.day.toString().padLeft(2, '0');
  final month = monthNames[local.month - 1];

  return '$day $month ${local.year}';
}

String _formatTime(DateTime? value) {
  if (value == null) {
    return '-';
  }

  final local = value.isUtc ? value.toLocal() : value;
  final hour = local.hour.toString().padLeft(2, '0');
  final minute = local.minute.toString().padLeft(2, '0');

  return '$hour:$minute';
}

enum _QueueSlaState { normal, warning, critical }

class _SlaSummary {
  const _SlaSummary({
    required this.normalCount,
    required this.warningCount,
    required this.criticalCount,
  });

  final int normalCount;
  final int warningCount;
  final int criticalCount;

  factory _SlaSummary.fromItems(List<RoleQueueItem> items, String role) {
    var normal = 0;
    var warning = 0;
    var critical = 0;

    for (final item in items) {
      switch (_queueSlaState(item, role)) {
        case _QueueSlaState.normal:
          normal++;
          break;
        case _QueueSlaState.warning:
          warning++;
          break;
        case _QueueSlaState.critical:
          critical++;
          break;
      }
    }

    return _SlaSummary(
      normalCount: normal,
      warningCount: warning,
      criticalCount: critical,
    );
  }
}

class _MiniHeaderPill extends StatelessWidget {
  const _MiniHeaderPill({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelLarge?.copyWith(
          color: Colors.white,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

List<String> _statusOptions({
  required _RoleQueuePersona persona,
  required bool completedOnly,
}) {
  final statusSet = <String>{'ALL'};

  if (completedOnly) {
    statusSet.addAll(persona.completedStatuses);
  } else {
    statusSet.addAll(persona.transitions.keys);
    statusSet.addAll(
      persona.transitions.values.expand(
        (entries) => entries.map((entry) => entry.status),
      ),
    );
  }

  return statusSet.toList();
}

String _filteredSubtitle({
  required String base,
  required int filteredCount,
  required int totalCount,
}) {
  if (filteredCount == totalCount) {
    return base;
  }

  return '$filteredCount dari $totalCount item sesuai filter.';
}

DateTime? _queueReferenceTime(RoleQueueItem item) {
  return item.orderSentAt ??
      item.createdAt ??
      item.updatedAt ??
      item.readyAt ??
      item.servedAt;
}

_QueueSlaState _queueSlaState(RoleQueueItem item, String role) {
  final reference = _queueReferenceTime(item);
  if (reference == null) {
    return _QueueSlaState.normal;
  }

  final minutes = DateTime.now().difference(reference).inMinutes;
  final thresholds = switch (role) {
    'waiter' => (5, 10),
    'bar' => (7, 12),
    'kitchen' => (10, 20),
    _ => (10, 20),
  };

  if (minutes >= thresholds.$2) {
    return _QueueSlaState.critical;
  }

  if (minutes >= thresholds.$1) {
    return _QueueSlaState.warning;
  }

  return _QueueSlaState.normal;
}

String _queueWaitingLabel(RoleQueueItem item, String role) {
  final reference = _queueReferenceTime(item);
  if (reference == null) {
    return 'Waktu masuk belum tersedia';
  }

  final minutes = DateTime.now().difference(reference).inMinutes;
  final rounded = minutes < 1 ? 1 : minutes;
  final roleLabel = switch (role) {
    'waiter' => 'siap diantar',
    'bar' => 'masuk bar',
    'kitchen' => 'masuk dapur',
    _ => 'masuk antrean',
  };

  return '$rounded menit sejak $roleLabel';
}

String _slaLabel(_QueueSlaState state) {
  return switch (state) {
    _QueueSlaState.normal => 'Aman',
    _QueueSlaState.warning => 'Dipantau',
    _QueueSlaState.critical => 'Lewat target',
  };
}

Color _slaColor(_QueueSlaState state) {
  return switch (state) {
    _QueueSlaState.normal => const Color(0xFF0D6B3A),
    _QueueSlaState.warning => const Color(0xFFE3B51C),
    _QueueSlaState.critical => const Color(0xFFB45309),
  };
}

class _InfoLine extends StatelessWidget {
  const _InfoLine({
    required this.label,
    required this.value,
    this.emphasize = false,
  });

  final String label;
  final String value;
  final bool emphasize;

  @override
  Widget build(BuildContext context) {
    return RichText(
      text: TextSpan(
        style: Theme.of(context).textTheme.bodySmall?.copyWith(
          color: OperationsQueueScreen._textMuted,
          height: 1.4,
        ),
        children: [
          TextSpan(
            text: '$label: ',
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          TextSpan(
            text: value,
            style: TextStyle(
              color: emphasize
                  ? OperationsQueueScreen._brandDeepGreen
                  : OperationsQueueScreen._textMuted,
              fontWeight: emphasize ? FontWeight.w600 : FontWeight.w400,
            ),
          ),
        ],
      ),
    );
  }
}

class _InfoPanel extends StatelessWidget {
  const _InfoPanel({
    required this.icon,
    required this.label,
    required this.value,
    this.emphasize = false,
    this.fullWidth = false,
  });

  final IconData icon;
  final String label;
  final String value;
  final bool emphasize;
  final bool fullWidth;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: fullWidth ? double.infinity : null,
      constraints: fullWidth ? null : const BoxConstraints(minWidth: 132),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFFFFCF1),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFFFF0BA)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: OperationsQueueScreen._brandGreen.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              icon,
              size: 18,
              color: OperationsQueueScreen._brandDeepGreen,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: _InfoLine(label: label, value: value, emphasize: emphasize),
          ),
        ],
      ),
    );
  }
}

class _EmptyQueueState extends StatelessWidget {
  const _EmptyQueueState({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: const Color(0xFFFFFCF1),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        children: [
          Icon(
            HeroiconsOutline.inbox,
            color: OperationsQueueScreen._brandGreen.withValues(alpha: 0.7),
            size: 28,
          ),
          const SizedBox(height: 10),
          Text(
            message,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: OperationsQueueScreen._textMuted,
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusAction {
  const _StatusAction({required this.status, required this.label});

  final String status;
  final String label;
}

class _Badge extends StatelessWidget {
  const _Badge({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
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
    );
  }
}
