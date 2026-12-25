import 'dart:convert';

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
import 'package:restopos_mobile/features/bills/data/bills_repository.dart';
import 'package:restopos_mobile/features/orders/data/order_entry_repository.dart';
import 'package:restopos_mobile/features/payments/data/payments_repository.dart';

class AddOrderScreen extends ConsumerStatefulWidget {
  const AddOrderScreen({super.key, required this.billId});

  final int billId;

  @override
  ConsumerState<AddOrderScreen> createState() => _AddOrderScreenState();
}

class _AddOrderScreenState extends ConsumerState<AddOrderScreen> {
  static const _brandGreen = Color(0xFF0D6B3A);
  static const _brandDeepGreen = Color(0xFF004B36);
  static const _outline = Color(0xFFFFE8A3);

  final _searchController = TextEditingController();
  final Map<int, int> _quantities = {};
  final Map<int, String> _notes = {};
  final Map<int, Map<int, int>> _optionQuantities = {};
  final Map<int, Map<int, String>> _optionNotes = {};
  bool _submitting = false;
  String _selectedCategory = 'Semua';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final menusState = ref.watch(availableMenusProvider);
    final horizontalPadding = ResponsiveContent.horizontalPagePadding(context);
    final isWideLayout = MediaQuery.sizeOf(context).width >= 760;

    return SwipeBackWrapper(
      child: Scaffold(
        appBar: AppBar(
          automaticallyImplyLeading: false,
          leading: const AppTopBackButton(),
          title: const Text('Tambah Order'),
        ),
        floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
        floatingActionButton: menusState.maybeWhen(
          data: (menus) => _buildSubmitBar(
            menus: menus,
            horizontalPadding: horizontalPadding,
            isWideLayout: isWideLayout,
          ),
          orElse: () => null,
        ),
        body: menusState.when(
          data: (menus) {
            final categories = <String>[
              'Semua',
              ...{
                ...menus
                    .map((menu) => menu.categoryName?.trim())
                    .whereType<String>()
                    .where((value) => value.isNotEmpty),
              },
            ];

            if (!categories.contains(_selectedCategory)) {
              _selectedCategory = 'Semua';
            }

            final filteredMenus = menus.where((menu) {
              final term = _searchController.text.trim().toLowerCase();
              final matchesCategory =
                  _selectedCategory == 'Semua' ||
                  (menu.categoryName ?? '').toLowerCase() ==
                      _selectedCategory.toLowerCase();

              if (!matchesCategory) {
                return false;
              }

              if (term.isEmpty) {
                return true;
              }

              return menu.name.toLowerCase().contains(term) ||
                  menu.sku.toLowerCase().contains(term) ||
                  (menu.categoryName?.toLowerCase().contains(term) ?? false);
            }).toList();
            final unavailableMenusCount = menus
                .where((menu) => !menu.canOrder)
                .length;

            if (isWideLayout) {
              return Column(
                children: [
                  Expanded(
                    child: CustomScrollView(
                      slivers: [
                        SliverToBoxAdapter(
                          child: Column(
                            children: [
                              const SizedBox(height: 8),
                              ResponsiveContent(
                                horizontalPadding: horizontalPadding,
                                child: _OrderHeader(billId: widget.billId),
                              ),
                              const SizedBox(height: 18),
                              ResponsiveContent(
                                horizontalPadding: horizontalPadding,
                                child: _MenuControlPanel(
                                  searchController: _searchController,
                                  categories: categories,
                                  selectedCategory: _selectedCategory,
                                  unavailableMenusCount: unavailableMenusCount,
                                  onChangedSearch: () => setState(() {}),
                                  onSelectCategory: (value) {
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
                              const SizedBox(height: 12),
                            ],
                          ),
                        ),
                        if (filteredMenus.isEmpty)
                          SliverToBoxAdapter(
                            child: ResponsiveContent(
                              horizontalPadding: horizontalPadding,
                              child: Container(
                                padding: const EdgeInsets.all(24),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(24),
                                  border: Border.all(color: _outline),
                                ),
                                child: Column(
                                  children: [
                                    Icon(
                                      HeroiconsOutline.faceFrown,
                                      color: _brandDeepGreen.withValues(
                                        alpha: 0.7,
                                      ),
                                      size: 32,
                                    ),
                                    const SizedBox(height: 12),
                                    Text(
                                      'Tidak ada menu yang cocok dengan filter atau pencarian.',
                                      textAlign: TextAlign.center,
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodyMedium
                                          ?.copyWith(color: _brandDeepGreen),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          )
                        else
                          SliverPadding(
                            padding: EdgeInsets.only(
                              left: horizontalPadding,
                              right: horizontalPadding,
                              bottom: 108,
                            ),
                            sliver: SliverToBoxAdapter(
                              child: LayoutBuilder(
                                builder: (context, constraints) {
                                  final width = constraints.maxWidth;
                                  final crossAxisCount = width >= 1180 ? 3 : 2;

                                  return Wrap(
                                    spacing: 14,
                                    runSpacing: 14,
                                    children: filteredMenus.map((menu) {
                                      final itemWidth =
                                          (width -
                                              ((crossAxisCount - 1) * 14)) /
                                          crossAxisCount;

                                      return SizedBox(
                                        width: itemWidth,
                                        child: _MenuCard(
                                          key: ValueKey(menu.id),
                                          menu: menu,
                                          quantity: _menuTotalQty(menu),
                                          note: _notes[menu.id] ?? '',
                                          optionQuantities:
                                              _optionQuantities[menu.id] ??
                                              const {},
                                          optionNotes:
                                              _optionNotes[menu.id] ?? const {},
                                          onDecrement: () =>
                                              _changeQty(menu.id, -1),
                                          onIncrement: () =>
                                              _changeQty(menu.id, 1),
                                          onManualChanged: (value) =>
                                              _setQty(menu.id, value),
                                          onNotesChanged: (value) =>
                                              _setNotes(menu.id, value),
                                          onOptionDecrement: (optionId) =>
                                              _changeOptionQty(
                                                menu.id,
                                                optionId,
                                                -1,
                                              ),
                                          onOptionIncrement: (optionId) =>
                                              _changeOptionQty(
                                                menu.id,
                                                optionId,
                                                1,
                                              ),
                                          onOptionManualChanged:
                                              (optionId, value) =>
                                                  _setOptionQty(
                                                    menu.id,
                                                    optionId,
                                                    value,
                                                  ),
                                          onOptionNotesChanged:
                                              (optionId, value) =>
                                                  _setOptionNotes(
                                                    menu.id,
                                                    optionId,
                                                    value,
                                                  ),
                                        ),
                                      );
                                    }).toList(),
                                  );
                                },
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              );
            }

            return ListView(
              padding: const EdgeInsets.fromLTRB(0, 8, 0, 108),
              children: [
                ResponsiveContent(
                  horizontalPadding: horizontalPadding,
                  child: _OrderHeader(billId: widget.billId),
                ),
                const SizedBox(height: 18),
                ResponsiveContent(
                  horizontalPadding: horizontalPadding,
                  child: _MenuControlPanel(
                    searchController: _searchController,
                    categories: categories,
                    selectedCategory: _selectedCategory,
                    unavailableMenusCount: unavailableMenusCount,
                    onChangedSearch: () => setState(() {}),
                    onSelectCategory: (value) {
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
                const SizedBox(height: 8),
                if (filteredMenus.isEmpty)
                  ResponsiveContent(
                    horizontalPadding: horizontalPadding,
                    child: Container(
                      padding: const EdgeInsets.all(24),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(color: _outline),
                      ),
                      child: Column(
                        children: [
                          Icon(
                            HeroiconsOutline.faceFrown,
                            color: _brandDeepGreen.withValues(alpha: 0.7),
                            size: 32,
                          ),
                          const SizedBox(height: 12),
                          Text(
                            'Tidak ada menu yang cocok dengan filter atau pencarian.',
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.bodyMedium
                                ?.copyWith(color: _brandDeepGreen),
                          ),
                        ],
                      ),
                    ),
                  )
                else
                  ResponsiveContent(
                    horizontalPadding: horizontalPadding,
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        final width = constraints.maxWidth;
                        final crossAxisCount = width >= 1480
                            ? 4
                            : width >= 1080
                            ? 3
                            : width >= 760
                            ? 2
                            : 1;
                        final aspectRatio = width >= 1480
                            ? 0.84
                            : width >= 1080
                            ? 0.82
                            : width >= 760
                            ? 0.88
                            : 0.86;

                        if (crossAxisCount == 1) {
                          return Column(
                            children: filteredMenus.map((menu) {
                              return Padding(
                                padding: const EdgeInsets.only(bottom: 14),
                                child: _MenuCard(
                                  key: ValueKey(menu.id),
                                  menu: menu,
                                  quantity: _menuTotalQty(menu),
                                  note: _notes[menu.id] ?? '',
                                  optionQuantities:
                                      _optionQuantities[menu.id] ?? const {},
                                  optionNotes:
                                      _optionNotes[menu.id] ?? const {},
                                  onDecrement: () => _changeQty(menu.id, -1),
                                  onIncrement: () => _changeQty(menu.id, 1),
                                  onManualChanged: (value) =>
                                      _setQty(menu.id, value),
                                  onNotesChanged: (value) =>
                                      _setNotes(menu.id, value),
                                  onOptionDecrement: (optionId) =>
                                      _changeOptionQty(menu.id, optionId, -1),
                                  onOptionIncrement: (optionId) =>
                                      _changeOptionQty(menu.id, optionId, 1),
                                  onOptionManualChanged: (optionId, value) =>
                                      _setOptionQty(menu.id, optionId, value),
                                  onOptionNotesChanged: (optionId, value) =>
                                      _setOptionNotes(menu.id, optionId, value),
                                ),
                              );
                            }).toList(),
                          );
                        }

                        return GridView.builder(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          itemCount: filteredMenus.length,
                          gridDelegate:
                              SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: crossAxisCount,
                                crossAxisSpacing: 14,
                                mainAxisSpacing: 14,
                                childAspectRatio: aspectRatio,
                              ),
                          itemBuilder: (context, index) {
                            final menu = filteredMenus[index];

                            return _MenuCard(
                              key: ValueKey(menu.id),
                              menu: menu,
                              quantity: _menuTotalQty(menu),
                              note: _notes[menu.id] ?? '',
                              optionQuantities:
                                  _optionQuantities[menu.id] ?? const {},
                              optionNotes: _optionNotes[menu.id] ?? const {},
                              onDecrement: () => _changeQty(menu.id, -1),
                              onIncrement: () => _changeQty(menu.id, 1),
                              onManualChanged: (value) =>
                                  _setQty(menu.id, value),
                              onNotesChanged: (value) =>
                                  _setNotes(menu.id, value),
                              onOptionDecrement: (optionId) =>
                                  _changeOptionQty(menu.id, optionId, -1),
                              onOptionIncrement: (optionId) =>
                                  _changeOptionQty(menu.id, optionId, 1),
                              onOptionManualChanged: (optionId, value) =>
                                  _setOptionQty(menu.id, optionId, value),
                              onOptionNotesChanged: (optionId, value) =>
                                  _setOptionNotes(menu.id, optionId, value),
                            );
                          },
                        );
                      },
                    ),
                  ),
              ],
            );
          },
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (error, _) => ListView(
            padding: const EdgeInsets.fromLTRB(0, 40, 0, 24),
            children: [
              ResponsiveContent(
                horizontalPadding: horizontalPadding,
                child: Column(
                  children: [
                    Text(
                      'Gagal memuat daftar menu.',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(error.toString(), textAlign: TextAlign.center),
                    const SizedBox(height: 16),
                    FilledButton(
                      onPressed: () => ref.invalidate(availableMenusProvider),
                      child: const Text('Coba lagi'),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _changeQty(int menuId, int delta) {
    final menu = ref
        .read(availableMenusProvider)
        .maybeWhen(
          data: (menus) => menus.where((item) => item.id == menuId).firstOrNull,
          orElse: () => null,
        );
    if (menu != null && !menu.canOrder) {
      AppToast.info(context, _menuUnavailableMessage(menu));
      return;
    }
    if (menu != null && menu.hasOptions && delta > 0) {
      AppToast.info(
        context,
        'Atur jumlah pada tiap pilihan menu, misalnya 1 dada dan 1 paha.',
      );
      return;
    }

    setState(() {
      final next = (_quantities[menuId] ?? 0) + delta;

      if (next <= 0) {
        _quantities.remove(menuId);
        _notes.remove(menuId);
      } else {
        _quantities[menuId] = next;
      }
    });
  }

  void _setQty(int menuId, String rawValue) {
    final menu = ref
        .read(availableMenusProvider)
        .maybeWhen(
          data: (menus) => menus.where((item) => item.id == menuId).firstOrNull,
          orElse: () => null,
        );
    final digitsOnly = rawValue.replaceAll(RegExp(r'[^0-9]'), '');
    final next = int.tryParse(digitsOnly) ?? 0;

    if (menu != null && !menu.canOrder && next > 0) {
      AppToast.info(context, _menuUnavailableMessage(menu));
      return;
    }
    if (menu != null && menu.hasOptions && next > 0) {
      AppToast.info(
        context,
        'Atur jumlah pada tiap pilihan menu, misalnya 1 dada dan 1 paha.',
      );
      return;
    }

    setState(() {
      if (next <= 0) {
        _quantities.remove(menuId);
        _notes.remove(menuId);
      } else {
        _quantities[menuId] = next;
      }
    });
  }

  void _setNotes(int menuId, String rawValue) {
    setState(() {
      final trimmed = rawValue.trim();
      if (trimmed.isEmpty) {
        _notes.remove(menuId);
      } else {
        _notes[menuId] = rawValue;
      }
    });
  }

  void _changeOptionQty(int menuId, int optionId, int delta) {
    final menu = ref
        .read(availableMenusProvider)
        .maybeWhen(
          data: (menus) => menus.where((item) => item.id == menuId).firstOrNull,
          orElse: () => null,
        );
    final option = menu?.options
        .where((item) => item.id == optionId)
        .firstOrNull;

    if (menu == null || option == null) {
      return;
    }
    if (!menu.canOrder || !option.canOrder) {
      AppToast.info(context, _menuUnavailableMessage(menu));
      return;
    }

    setState(() {
      final current = _optionQuantities[menuId]?[optionId] ?? 0;
      final next = current + delta;

      if (next <= 0) {
        _optionQuantities[menuId]?.remove(optionId);
        _optionNotes[menuId]?.remove(optionId);
        if (_optionQuantities[menuId]?.isEmpty ?? false) {
          _optionQuantities.remove(menuId);
        }
        if (_optionNotes[menuId]?.isEmpty ?? false) {
          _optionNotes.remove(menuId);
        }
      } else {
        final menuEntries = _optionQuantities.putIfAbsent(menuId, () => {});
        menuEntries[optionId] = next;
      }
    });
  }

  void _setOptionQty(int menuId, int optionId, String rawValue) {
    final digitsOnly = rawValue.replaceAll(RegExp(r'[^0-9]'), '');
    final next = int.tryParse(digitsOnly) ?? 0;

    setState(() {
      if (next <= 0) {
        _optionQuantities[menuId]?.remove(optionId);
        _optionNotes[menuId]?.remove(optionId);
        if (_optionQuantities[menuId]?.isEmpty ?? false) {
          _optionQuantities.remove(menuId);
        }
        if (_optionNotes[menuId]?.isEmpty ?? false) {
          _optionNotes.remove(menuId);
        }
      } else {
        final menuEntries = _optionQuantities.putIfAbsent(menuId, () => {});
        menuEntries[optionId] = next;
      }
    });
  }

  void _setOptionNotes(int menuId, int optionId, String rawValue) {
    setState(() {
      final trimmed = rawValue.trim();
      if (trimmed.isEmpty) {
        _optionNotes[menuId]?.remove(optionId);
        if (_optionNotes[menuId]?.isEmpty ?? false) {
          _optionNotes.remove(menuId);
        }
      } else {
        final menuEntries = _optionNotes.putIfAbsent(menuId, () => {});
        menuEntries[optionId] = rawValue;
      }
    });
  }

  Future<void> _submitOrder(List<AvailableMenu> menus) async {
    setState(() {
      _submitting = true;
    });

    try {
      final items = _buildSelectedItems(menus)
          .map(
            (item) => OrderEntryItem(
              menuId: item.menuId,
              menuOptionId: item.optionId,
              qty: item.qty,
              notes: item.notes,
            ),
          )
          .toList();

      await ref
          .read(orderEntryRepositoryProvider)
          .submitOrder(billId: widget.billId, items: items);

      ref.invalidate(billDetailProvider(widget.billId));
      ref.invalidate(billChecklistProvider(widget.billId));
      ref.invalidate(billOrdersProvider(widget.billId));
      ref.invalidate(billPaymentsProvider(widget.billId));
      ref.invalidate(activeBillsProvider);

      if (!mounted) {
        return;
      }

      AppToast.success(context, 'Pesanan berhasil ditambahkan ke tagihan.');
      context.pop(true);
    } on DioException catch (error) {
      if (!mounted) {
        return;
      }

      final data = error.response?.data;
      final message = data is Map<String, dynamic> && data['message'] is String
          ? data['message'] as String
          : 'Gagal mengirim order tambahan.';

      AppToast.error(context, message);
    } catch (error) {
      if (!mounted) {
        return;
      }

      final message = error is Exception
          ? error.toString()
          : 'Gagal mengirim order.';
      AppToast.error(context, message);
    } finally {
      if (mounted) {
        setState(() {
          _submitting = false;
        });
      }
    }
  }

  String _currency(double value) {
    final whole = value.round().toString();
    final buffer = StringBuffer();

    for (var i = 0; i < whole.length; i++) {
      final reverseIndex = whole.length - i;
      buffer.write(whole[i]);
      if (reverseIndex > 1 && reverseIndex % 3 == 1) {
        buffer.write('.');
      }
    }

    return 'Rp $buffer';
  }

  String _menuUnavailableMessage(AvailableMenu menu) {
    if (!menu.isAvailable) {
      return '${menu.name} sedang tidak tersedia saat ini.';
    }

    if (!menu.isStockAvailable) {
      return '${menu.name} sedang habis stok.';
    }

    if (menu.hasOptions && menu.selectableOptions.isEmpty) {
      return 'Semua pilihan untuk ${menu.name} sedang habis atau ditutup.';
    }

    return '${menu.name} belum bisa dipesan saat ini.';
  }

  int _menuTotalQty(AvailableMenu menu) {
    if (!menu.hasOptions) {
      return _quantities[menu.id] ?? 0;
    }

    return (_optionQuantities[menu.id] ?? const {}).values.fold<int>(
      0,
      (sum, qty) => sum + qty,
    );
  }

  List<_PreparedOrderItem> _buildSelectedItems(List<AvailableMenu> menus) {
    final items = <_PreparedOrderItem>[];

    for (final menu in menus) {
      if (!menu.canOrder) {
        continue;
      }

      if (menu.hasOptions) {
        final optionQtyMap = _optionQuantities[menu.id] ?? const {};
        for (final option in menu.options) {
          final qty = optionQtyMap[option.id] ?? 0;
          if (!option.canOrder || qty <= 0) {
            continue;
          }

          final notes = _optionNotes[menu.id]?[option.id]?.trim();
          items.add(
            _PreparedOrderItem(
              menuId: menu.id,
              optionId: option.id,
              qty: qty,
              unitPrice: menu.price + option.priceDelta,
              notes: notes == null || notes.isEmpty ? null : notes,
            ),
          );
        }
        continue;
      }

      final qty = _quantities[menu.id] ?? 0;
      if (qty <= 0) {
        continue;
      }

      final notes = _notes[menu.id]?.trim();
      items.add(
        _PreparedOrderItem(
          menuId: menu.id,
          optionId: null,
          qty: qty,
          unitPrice: menu.price,
          notes: notes == null || notes.isEmpty ? null : notes,
        ),
      );
    }

    return items;
  }

  Widget? _buildSubmitBar({
    required List<AvailableMenu> menus,
    required double horizontalPadding,
    required bool isWideLayout,
  }) {
    final selectedItems = _buildSelectedItems(menus);

    if (selectedItems.isEmpty) {
      return null;
    }

    final totalQty = selectedItems.fold<int>(0, (sum, item) => sum + item.qty);
    final estimatedTotal = selectedItems.fold<double>(
      0,
      (sum, item) => sum + (item.unitPrice * item.qty),
    );

    return SafeArea(
      top: false,
      child: ResponsiveContent(
        horizontalPadding: horizontalPadding,
        child: Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Align(
            alignment: Alignment.bottomCenter,
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: isWideLayout ? 380 : double.infinity,
              ),
              child: Material(
                color: Colors.transparent,
                elevation: 0,
                child: SizedBox(
                  height: 60,
                  width: double.infinity,
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      elevation: 10,
                      shadowColor: _brandDeepGreen.withValues(alpha: 0.24),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(20),
                      ),
                    ),
                    onPressed: _submitting ? null : () => _submitOrder(menus),
                    icon: _submitting
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(HeroiconsOutline.paperAirplane),
                    label: Text(
                      'Kirim $totalQty item | ${_currency(estimatedTotal)}',
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PreparedOrderItem {
  const _PreparedOrderItem({
    required this.menuId,
    required this.optionId,
    required this.qty,
    required this.unitPrice,
    required this.notes,
  });

  final int menuId;
  final int? optionId;
  final int qty;
  final double unitPrice;
  final String? notes;
}

class _OrderHeader extends StatelessWidget {
  const _OrderHeader({required this.billId});

  final int billId;

  static const _brandGreen = Color(0xFF0D6B3A);
  static const _brandDeepGreen = Color(0xFF004B36);
  static const _brandCream = Color(0xFFFFF6D8);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.all(ResponsiveContent.isDesktop(context) ? 24 : 20),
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
            'Tambah Pesanan',
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
              color: Colors.white,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Pilih menu yang ingin ditambahkan ke tagihan #$billId.',
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: _brandCream.withValues(alpha: 0.95),
              height: 1.45,
            ),
          ),
        ],
      ),
    );
  }
}

class _CategoryChip extends StatelessWidget {
  const _CategoryChip({
    required this.category,
    required this.selected,
    required this.onTap,
  });

  final String category;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(999),
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 16),
        decoration: BoxDecoration(
          color: selected ? _AddOrderScreenState._brandGreen : Colors.white,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: selected
                ? _AddOrderScreenState._brandGreen
                : _AddOrderScreenState._outline,
          ),
          boxShadow: selected
              ? [
                  BoxShadow(
                    color: _AddOrderScreenState._brandGreen.withValues(
                      alpha: 0.16,
                    ),
                    blurRadius: 16,
                    offset: const Offset(0, 8),
                  ),
                ]
              : null,
        ),
        alignment: Alignment.center,
        child: Text(
          category,
          style: Theme.of(context).textTheme.labelLarge?.copyWith(
            color: selected
                ? Colors.white
                : _AddOrderScreenState._brandDeepGreen,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}

class _MenuCard extends StatelessWidget {
  const _MenuCard({
    super.key,
    required this.menu,
    required this.quantity,
    required this.note,
    required this.optionQuantities,
    required this.optionNotes,
    required this.onDecrement,
    required this.onIncrement,
    required this.onManualChanged,
    required this.onNotesChanged,
    required this.onOptionDecrement,
    required this.onOptionIncrement,
    required this.onOptionManualChanged,
    required this.onOptionNotesChanged,
  });

  final AvailableMenu menu;
  final int quantity;
  final String note;
  final Map<int, int> optionQuantities;
  final Map<int, String> optionNotes;
  final VoidCallback onDecrement;
  final VoidCallback onIncrement;
  final ValueChanged<String> onManualChanged;
  final ValueChanged<String> onNotesChanged;
  final ValueChanged<int> onOptionDecrement;
  final ValueChanged<int> onOptionIncrement;
  final void Function(int optionId, String value) onOptionManualChanged;
  final void Function(int optionId, String value) onOptionNotesChanged;

  static const _brandDeepGreen = Color(0xFF004B36);
  static const _brandGold = Color(0xFFE3B51C);
  static const _outline = Color(0xFFFFE8A3);
  static const _danger = Color(0xFFA94438);

  @override
  Widget build(BuildContext context) {
    final imageHeight = ResponsiveContent.isDesktop(context)
        ? 122.0
        : ResponsiveContent.isTablet(context)
        ? 138.0
        : 164.0;
    final isDisabled = !menu.canOrder;
    final hasSelection =
        quantity > 0 || optionQuantities.values.any((qty) => qty > 0);
    final selectedTotal = menu.hasOptions
        ? optionQuantities.values.fold<int>(0, (sum, qty) => sum + qty)
        : quantity;
    return Container(
      decoration: BoxDecoration(
        color: isDisabled ? const Color(0xFFFFFCF7) : Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: isDisabled ? const Color(0xFFFFD0C8) : _outline,
        ),
        boxShadow: [
          BoxShadow(
            color: _brandDeepGreen.withValues(alpha: 0.06),
            blurRadius: 18,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _MenuImage(menu: menu, height: imageHeight),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (isDisabled) ...[
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 9,
                    ),
                    decoration: BoxDecoration(
                      color: _danger.withValues(alpha: 0.10),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          HeroiconsOutline.exclamationTriangle,
                          size: 15,
                          color: _danger,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          menu.isAvailable ? 'Stok habis' : 'Menu ditutup',
                          style: Theme.of(context).textTheme.labelMedium
                              ?.copyWith(
                                color: _danger,
                                fontWeight: FontWeight.w800,
                              ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                ],
                Text(
                  menu.name,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    color: _brandDeepGreen,
                    fontWeight: FontWeight.w800,
                    height: 1.25,
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFF7DA),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        _currency(menu.price),
                        style: Theme.of(context).textTheme.labelLarge?.copyWith(
                          color: _brandGold,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    if (hasSelection) ...[
                      const Spacer(),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFEAF7EF),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          '$selectedTotal dipilih',
                          style: Theme.of(context).textTheme.labelMedium
                              ?.copyWith(
                                color: _brandDeepGreen,
                                fontWeight: FontWeight.w700,
                              ),
                        ),
                      ),
                    ],
                  ],
                ),
                if (menu.description != null &&
                    menu.description!.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Text(
                    menu.description!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: const Color(0xFF6E776C),
                      height: 1.45,
                    ),
                  ),
                ],
                if (menu.hasOptions) ...[
                  const SizedBox(height: 12),
                  _MenuOptionComposer(
                    menuId: menu.id,
                    options: menu.options,
                    optionQuantities: optionQuantities,
                    optionNotes: optionNotes,
                    onOptionDecrement: onOptionDecrement,
                    onOptionIncrement: onOptionIncrement,
                    onOptionManualChanged: onOptionManualChanged,
                    onOptionNotesChanged: onOptionNotesChanged,
                  ),
                ],
                if (!menu.hasOptions) ...[
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      _QtyButton(
                        icon: HeroiconsOutline.minus,
                        onTap: !isDisabled && quantity > 0 ? onDecrement : null,
                      ),
                      const SizedBox(width: 12),
                      SizedBox(
                        width: 84,
                        child: TextFormField(
                          key: ValueKey('qty_${menu.id}_$quantity'),
                          initialValue: quantity == 0
                              ? ''
                              : quantity.toString(),
                          onChanged: onManualChanged,
                          keyboardType: TextInputType.number,
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                          ],
                          enabled: !isDisabled,
                          textAlign: TextAlign.center,
                          decoration: InputDecoration(
                            hintText: '0',
                            contentPadding: const EdgeInsets.symmetric(
                              vertical: 11,
                            ),
                            filled: true,
                            fillColor: const Color(0xFFFFFCF1),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide: BorderSide.none,
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide: BorderSide.none,
                            ),
                          ),
                          style: Theme.of(context).textTheme.titleMedium
                              ?.copyWith(
                                color: _brandDeepGreen,
                                fontWeight: FontWeight.w800,
                              ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      _QtyButton(
                        icon: HeroiconsOutline.plus,
                        onTap: isDisabled ? null : onIncrement,
                      ),
                    ],
                  ),
                  if (quantity > 0 && !isDisabled) ...[
                    const SizedBox(height: 14),
                    TextFormField(
                      key: ValueKey('note_${menu.id}_$quantity'),
                      initialValue: note,
                      onChanged: onNotesChanged,
                      minLines: 2,
                      maxLines: 3,
                      textInputAction: TextInputAction.done,
                      decoration: InputDecoration(
                        labelText: 'Catatan',
                        hintText: 'Contoh: kering garing',
                        prefixIcon: const Icon(HeroiconsOutline.pencilSquare),
                        alignLabelWithHint: true,
                        contentPadding: const EdgeInsets.fromLTRB(
                          14,
                          16,
                          14,
                          16,
                        ),
                        filled: true,
                        fillColor: const Color(0xFFFFFCF1),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide.none,
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide.none,
                        ),
                      ),
                      style: Theme.of(
                        context,
                      ).textTheme.bodyMedium?.copyWith(color: _brandDeepGreen),
                    ),
                  ],
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  static String _currency(double value) {
    final whole = value.round().toString();
    final buffer = StringBuffer();

    for (var i = 0; i < whole.length; i++) {
      final reverseIndex = whole.length - i;
      buffer.write(whole[i]);
      if (reverseIndex > 1 && reverseIndex % 3 == 1) {
        buffer.write('.');
      }
    }

    return 'Rp $buffer';
  }
}

class _MenuControlPanel extends StatelessWidget {
  const _MenuControlPanel({
    required this.searchController,
    required this.categories,
    required this.selectedCategory,
    required this.unavailableMenusCount,
    required this.onChangedSearch,
    required this.onSelectCategory,
    required this.onReset,
  });

  final TextEditingController searchController;
  final List<String> categories;
  final String selectedCategory;
  final int unavailableMenusCount;
  final VoidCallback onChangedSearch;
  final ValueChanged<String> onSelectCategory;
  final VoidCallback onReset;

  static const _brandDeepGreen = Color(0xFF004B36);
  static const _outline = Color(0xFFFFE8A3);

  @override
  Widget build(BuildContext context) {
    final hasFilter =
        selectedCategory != 'Semua' || searchController.text.isNotEmpty;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: _outline),
        boxShadow: [
          BoxShadow(
            color: _brandDeepGreen.withValues(alpha: 0.05),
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
              color: _brandDeepGreen,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: searchController,
            onChanged: (_) => onChangedSearch(),
            textInputAction: TextInputAction.search,
            decoration: const InputDecoration(
              hintText: 'Cari menu, SKU, atau kategori',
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
              itemBuilder: (context, index) => _CategoryChip(
                category: categories[index],
                selected: categories[index] == selectedCategory,
                onTap: () => onSelectCategory(categories[index]),
              ),
            ),
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if (unavailableMenusCount > 0)
                _MiniStatPill(
                  label: 'Ditutup / habis',
                  value: '$unavailableMenusCount menu',
                  accentColor: const Color(0xFFA94438),
                  backgroundColor: const Color(0xFFFFF4F1),
                ),
              if (hasFilter)
                TextButton.icon(
                  onPressed: onReset,
                  icon: const Icon(HeroiconsOutline.arrowPath, size: 16),
                  label: const Text('Reset'),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MiniStatPill extends StatelessWidget {
  const _MiniStatPill({
    required this.label,
    required this.value,
    required this.accentColor,
    this.backgroundColor = const Color(0xFFEAF7EF),
  });

  final String label;
  final String value;
  final Color accentColor;
  final Color backgroundColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: accentColor.withValues(alpha: 0.82),
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: Theme.of(context).textTheme.labelLarge?.copyWith(
              color: accentColor,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}

class _MenuOptionComposer extends StatefulWidget {
  const _MenuOptionComposer({
    required this.menuId,
    required this.options,
    required this.optionQuantities,
    required this.optionNotes,
    required this.onOptionDecrement,
    required this.onOptionIncrement,
    required this.onOptionManualChanged,
    required this.onOptionNotesChanged,
  });

  final int menuId;
  final List<AvailableMenuOption> options;
  final Map<int, int> optionQuantities;
  final Map<int, String> optionNotes;
  final ValueChanged<int> onOptionDecrement;
  final ValueChanged<int> onOptionIncrement;
  final void Function(int optionId, String value) onOptionManualChanged;
  final void Function(int optionId, String value) onOptionNotesChanged;

  @override
  State<_MenuOptionComposer> createState() => _MenuOptionComposerState();
}

class _MenuOptionComposerState extends State<_MenuOptionComposer> {
  static const _brandGreen = Color(0xFF0D6B3A);
  static const _brandDeepGreen = Color(0xFF004B36);
  static const _danger = Color(0xFFA94438);
  static const _muted = Color(0xFF6E776C);

  int? _activeOptionId;

  @override
  void initState() {
    super.initState();
    _activeOptionId = _resolveActiveOptionId();
  }

  @override
  void didUpdateWidget(covariant _MenuOptionComposer oldWidget) {
    super.didUpdateWidget(oldWidget);
    final nextActive = _resolveActiveOptionId(preferred: _activeOptionId);
    if (nextActive != _activeOptionId) {
      setState(() {
        _activeOptionId = nextActive;
      });
    }
  }

  int? _resolveActiveOptionId({int? preferred}) {
    final selectedIds = widget.optionQuantities.entries
        .where((entry) => entry.value > 0)
        .map((entry) => entry.key)
        .toList();

    if (preferred != null &&
        widget.options.any((item) => item.id == preferred && item.canOrder)) {
      return preferred;
    }
    if (selectedIds.isNotEmpty) {
      return selectedIds.first;
    }

    return widget.options.where((item) => item.canOrder).firstOrNull?.id;
  }

  @override
  Widget build(BuildContext context) {
    final activeOption = widget.options
        .where((item) => item.id == _activeOptionId)
        .firstOrNull;
    final selectedOptions = widget.options
        .where((item) => (widget.optionQuantities[item.id] ?? 0) > 0)
        .toList();
    final selectedTotal = selectedOptions.fold<int>(
      0,
      (sum, item) => sum + (widget.optionQuantities[item.id] ?? 0),
    );

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFF3F8F4),
        borderRadius: BorderRadius.circular(18),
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
                      'Pilih varian',
                      style: Theme.of(context).textTheme.labelLarge?.copyWith(
                        color: _brandDeepGreen,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
              if (selectedOptions.isNotEmpty)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFEAF7EF),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    '$selectedTotal item',
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: _brandGreen,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: widget.options.map((option) {
              final qty = widget.optionQuantities[option.id] ?? 0;
              final isSelected = option.id == _activeOptionId;
              final isDisabled = !option.canOrder;
              final hasQty = qty > 0;
              final extraPrice = option.priceDelta > 0
                  ? ' (+${_MenuCard._currency(option.priceDelta)})'
                  : '';

              return InkWell(
                borderRadius: BorderRadius.circular(999),
                onTap: isDisabled
                    ? null
                    : () => setState(() {
                        _activeOptionId = option.id;
                      }),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 9,
                  ),
                  decoration: BoxDecoration(
                    color: isDisabled
                        ? const Color(0xFFFFF4F1)
                        : isSelected
                        ? _brandDeepGreen
                        : hasQty
                        ? const Color(0xFFEAF7EF)
                        : Colors.white,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (!isDisabled && hasQty) ...[
                        Container(
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(
                            color: isSelected ? Colors.white : _brandGreen,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 8),
                      ],
                      Text(
                        '${option.name}$extraPrice',
                        style: Theme.of(context).textTheme.labelMedium
                            ?.copyWith(
                              color: isDisabled
                                  ? _danger
                                  : isSelected
                                  ? Colors.white
                                  : _brandDeepGreen,
                              fontWeight: FontWeight.w700,
                            ),
                      ),
                      if (isDisabled) ...[
                        const SizedBox(width: 8),
                        Text(
                          'Habis',
                          style: Theme.of(context).textTheme.labelSmall
                              ?.copyWith(
                                color: _danger,
                                fontWeight: FontWeight.w800,
                              ),
                        ),
                      ] else if (hasQty) ...[
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: isSelected
                                ? Colors.white.withValues(alpha: 0.18)
                                : _brandGreen,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            '$qty',
                            style: Theme.of(context).textTheme.labelSmall
                                ?.copyWith(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w800,
                                ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              );
            }).toList(),
          ),
          if (activeOption != null) ...[
            const SizedBox(height: 14),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          activeOption.name,
                          style: Theme.of(context).textTheme.titleSmall
                              ?.copyWith(
                                color: _brandDeepGreen,
                                fontWeight: FontWeight.w800,
                              ),
                        ),
                      ),
                      if (activeOption.priceDelta > 0)
                        Text(
                          '+${_MenuCard._currency(activeOption.priceDelta)}',
                          style: Theme.of(context).textTheme.labelMedium
                              ?.copyWith(
                                color: _brandGreen,
                                fontWeight: FontWeight.w700,
                              ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFFCF1),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        final compact = constraints.maxWidth < 300;
                        final label = Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Jumlah',
                              style: Theme.of(context).textTheme.labelLarge
                                  ?.copyWith(
                                    color: _brandDeepGreen,
                                    fontWeight: FontWeight.w700,
                                  ),
                            ),
                            if (activeOption.priceDelta > 0)
                              Text(
                                'Tambahan ${_MenuCard._currency(activeOption.priceDelta)}',
                                style: Theme.of(
                                  context,
                                ).textTheme.bodySmall?.copyWith(color: _muted),
                              ),
                          ],
                        );
                        final quantityField = TextFormField(
                          key: ValueKey(
                            'option_qty_compact_${widget.menuId}_${activeOption.id}_${widget.optionQuantities[activeOption.id] ?? 0}',
                          ),
                          initialValue:
                              (widget.optionQuantities[activeOption.id] ?? 0) ==
                                  0
                              ? ''
                              : (widget.optionQuantities[activeOption.id] ?? 0)
                                    .toString(),
                          onChanged: (value) => widget.onOptionManualChanged(
                            activeOption.id,
                            value,
                          ),
                          keyboardType: TextInputType.number,
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                          ],
                          textAlign: TextAlign.center,
                          decoration: InputDecoration(
                            hintText: '0',
                            contentPadding: const EdgeInsets.symmetric(
                              vertical: 11,
                            ),
                            filled: true,
                            fillColor: Colors.white,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide: BorderSide.none,
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide: BorderSide.none,
                            ),
                          ),
                          style: Theme.of(context).textTheme.titleMedium
                              ?.copyWith(
                                color: _brandDeepGreen,
                                fontWeight: FontWeight.w800,
                              ),
                        );
                        final controls = Row(
                          children: [
                            _QtyButton(
                              icon: HeroiconsOutline.minus,
                              onTap:
                                  (widget.optionQuantities[activeOption.id] ??
                                          0) >
                                      0
                                  ? () => widget.onOptionDecrement(
                                      activeOption.id,
                                    )
                                  : null,
                            ),
                            const SizedBox(width: 8),
                            if (compact)
                              Expanded(child: quantityField)
                            else
                              SizedBox(width: 76, child: quantityField),
                            const SizedBox(width: 8),
                            _QtyButton(
                              icon: HeroiconsOutline.plus,
                              onTap: () =>
                                  widget.onOptionIncrement(activeOption.id),
                            ),
                          ],
                        );

                        if (compact) {
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              label,
                              const SizedBox(height: 10),
                              controls,
                            ],
                          );
                        }

                        return Row(
                          children: [
                            label,
                            const Spacer(),
                            SizedBox(width: 192, child: controls),
                          ],
                        );
                      },
                    ),
                  ),
                  if ((widget.optionQuantities[activeOption.id] ?? 0) > 0) ...[
                    const SizedBox(height: 12),
                    TextFormField(
                      key: ValueKey(
                        'option_note_compact_${widget.menuId}_${activeOption.id}_${widget.optionQuantities[activeOption.id] ?? 0}',
                      ),
                      initialValue: widget.optionNotes[activeOption.id] ?? '',
                      onChanged: (value) =>
                          widget.onOptionNotesChanged(activeOption.id, value),
                      minLines: 2,
                      maxLines: 3,
                      textInputAction: TextInputAction.done,
                      decoration: InputDecoration(
                        labelText: 'Catatan varian',
                        hintText:
                            'Contoh: ${activeOption.name.toLowerCase()} jangan pedas',
                        prefixIcon: const Icon(HeroiconsOutline.pencilSquare),
                        alignLabelWithHint: true,
                        contentPadding: const EdgeInsets.fromLTRB(
                          14,
                          16,
                          14,
                          16,
                        ),
                        filled: true,
                        fillColor: const Color(0xFFFFFCF1),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide.none,
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide.none,
                        ),
                      ),
                      style: Theme.of(
                        context,
                      ).textTheme.bodyMedium?.copyWith(color: _brandDeepGreen),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _MenuImage extends StatelessWidget {
  const _MenuImage({required this.menu, required this.height});

  final AvailableMenu menu;
  final double height;

  static const _brandGreen = Color(0xFF0D6B3A);
  static const _brandGold = Color(0xFFE3B51C);

  @override
  Widget build(BuildContext context) {
    final hasImage = menu.imageUrl != null && menu.imageUrl!.trim().isNotEmpty;
    final source = menu.imageUrl?.trim();

    return Container(
      height: height,
      width: double.infinity,
      clipBehavior: Clip.antiAlias,
      decoration: const BoxDecoration(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          hasImage && source != null ? _buildImage(source) : _placeholder(),
          Positioned(
            top: 12,
            left: 12,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.94),
                borderRadius: BorderRadius.circular(999),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF004B36).withValues(alpha: 0.10),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Text(
                menu.categoryName ?? 'Tanpa kategori',
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  color: _brandGreen,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
        ],
      ),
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
      errorBuilder: (_, _, _) => _placeholder(),
    );
  }

  Widget _placeholder() {
    final icon = switch (menu.stationType) {
      'BAR' => HeroiconsOutline.beaker,
      _ => HeroiconsOutline.cake,
    };

    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0x140D6B3A), Color(0x26E3B51C)],
        ),
      ),
      child: Stack(
        children: [
          Positioned(
            right: -8,
            bottom: -12,
            child: Icon(
              icon,
              size: 72,
              color: _brandGold.withValues(alpha: 0.2),
            ),
          ),
          Align(
            alignment: Alignment.center,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: 34, color: _brandGreen),
                const SizedBox(height: 10),
                Text(
                  menu.sku,
                  style: const TextStyle(
                    color: _brandGreen,
                    fontWeight: FontWeight.w700,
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

class _QtyButton extends StatelessWidget {
  const _QtyButton({required this.icon, required this.onTap});

  final IconData icon;
  final VoidCallback? onTap;

  static const _brandGreen = Color(0xFF0D6B3A);

  @override
  Widget build(BuildContext context) {
    return Material(
      color: _brandGreen.withValues(alpha: onTap == null ? 0.08 : 0.14),
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: SizedBox(
          width: 46,
          height: 46,
          child: Icon(
            icon,
            size: 18,
            color: onTap == null
                ? _brandGreen.withValues(alpha: 0.4)
                : _brandGreen,
          ),
        ),
      ),
    );
  }
}
