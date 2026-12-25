import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:restopos_mobile/app/network/api_client.dart';

final orderEntryRepositoryProvider = Provider<OrderEntryRepository>((ref) {
  return OrderEntryRepository(ref.watch(authorizedDioProvider));
});

final availableMenusProvider = FutureProvider<List<AvailableMenu>>((ref) async {
  return ref.watch(orderEntryRepositoryProvider).fetchOrderableMenus();
});

class OrderEntryRepository {
  const OrderEntryRepository(this._dio);

  final Dio _dio;

  Future<List<AvailableMenu>> fetchOrderableMenus() async {
    final responses = await Future.wait([
      _dio.get<Map<String, dynamic>>('/menus'),
      _dio.get<Map<String, dynamic>>('/menu-categories'),
    ]);

    final menuData = responses[0].data?['data'] as List<dynamic>? ?? const [];
    final categoryData =
        responses[1].data?['data'] as List<dynamic>? ?? const [];
    final categoryOrderById = <int, int>{
      for (final item in categoryData)
        _toInt((item as Map<String, dynamic>)['id']): _toInt(
          item['sort_order'],
        ),
    };

    final menus = menuData
        .map(
          (item) => AvailableMenu.fromJson(
            item as Map<String, dynamic>,
            categoryOrderById: categoryOrderById,
          ),
        )
        .where((item) => item.isActive)
        .toList();
    menus.sort((left, right) {
      final categoryOrder = left.categorySortOrder.compareTo(
        right.categorySortOrder,
      );
      return categoryOrder != 0
          ? categoryOrder
          : left.name.compareTo(right.name);
    });
    return menus;
  }

  Future<void> submitOrder({
    required int billId,
    required List<OrderEntryItem> items,
  }) async {
    await _dio.post<Map<String, dynamic>>(
      '/bills/$billId/orders',
      data: {
        'items': items
            .map(
              (item) => {
                'menu_id': item.menuId,
                if (item.menuOptionId != null)
                  'menu_option_id': item.menuOptionId,
                'qty': item.qty,
                if (item.notes != null && item.notes!.isNotEmpty)
                  'notes': item.notes,
              },
            )
            .toList(),
      },
    );
  }
}

class AvailableMenu {
  const AvailableMenu({
    required this.id,
    required this.sku,
    required this.name,
    required this.description,
    required this.price,
    required this.stationType,
    required this.categoryName,
    required this.categorySortOrder,
    required this.imageUrl,
    required this.isAvailable,
    required this.isStockAvailable,
    required this.isActive,
    required this.options,
  });

  final int id;
  final String sku;
  final String name;
  final String? description;
  final double price;
  final String stationType;
  final String? categoryName;
  final int categorySortOrder;
  final String? imageUrl;
  final bool isAvailable;
  final bool isStockAvailable;
  final bool isActive;
  final List<AvailableMenuOption> options;

  bool get hasOptions => options.isNotEmpty;
  List<AvailableMenuOption> get selectableOptions =>
      options.where((item) => item.canOrder).toList();
  bool get canOrder =>
      isActive &&
      isAvailable &&
      isStockAvailable &&
      (!hasOptions || selectableOptions.isNotEmpty);

  factory AvailableMenu.fromJson(
    Map<String, dynamic> json, {
    required Map<int, int> categoryOrderById,
  }) {
    final category = json['category'] as Map<String, dynamic>?;
    final categoryId = _toInt(category?['id']);
    final options = (json['options'] as List<dynamic>? ?? const [])
        .map(
          (item) => AvailableMenuOption.fromJson(item as Map<String, dynamic>),
        )
        .where((item) => item.isActive)
        .toList();

    return AvailableMenu(
      id: _toInt(json['id']),
      sku: json['sku'] as String? ?? '-',
      name: json['name'] as String? ?? '-',
      description: json['description'] as String?,
      price: _toDouble(json['price']),
      stationType: json['station_type'] as String? ?? '-',
      categoryName: category?['name'] as String?,
      categorySortOrder: categoryOrderById[categoryId] ?? 0x7fffffff,
      imageUrl: json['image_url'] as String?,
      isAvailable: _toBool(json['is_available'], fallback: true),
      isStockAvailable: _toBool(json['is_stock_available'], fallback: true),
      isActive: _toBool(json['is_active'], fallback: true),
      options: options,
    );
  }
}

class OrderEntryItem {
  const OrderEntryItem({
    required this.menuId,
    this.menuOptionId,
    required this.qty,
    this.notes,
  });

  final int menuId;
  final int? menuOptionId;
  final int qty;
  final String? notes;
}

class AvailableMenuOption {
  const AvailableMenuOption({
    required this.id,
    required this.name,
    required this.priceDelta,
    required this.isAvailable,
    required this.isStockAvailable,
    required this.isActive,
    required this.sortOrder,
  });

  final int id;
  final String name;
  final double priceDelta;
  final bool isAvailable;
  final bool isStockAvailable;
  final bool isActive;
  final int sortOrder;

  bool get canOrder => isActive && isAvailable && isStockAvailable;

  factory AvailableMenuOption.fromJson(Map<String, dynamic> json) {
    return AvailableMenuOption(
      id: _toInt(json['id']),
      name: json['name'] as String? ?? '-',
      priceDelta: _toDouble(json['price_delta']),
      isAvailable: _toBool(json['is_available'], fallback: true),
      isStockAvailable: _toBool(json['is_stock_available'], fallback: true),
      isActive: _toBool(json['is_active'], fallback: true),
      sortOrder: _toInt(json['sort_order']),
    );
  }
}

int _toInt(Object? value) {
  if (value is num) {
    return value.toInt();
  }

  if (value is String) {
    return int.tryParse(value) ?? 0;
  }

  return 0;
}

double _toDouble(Object? value) {
  if (value is num) {
    return value.toDouble();
  }

  if (value is String) {
    return double.tryParse(value) ?? 0;
  }

  return 0;
}

bool _toBool(Object? value, {required bool fallback}) {
  if (value is bool) {
    return value;
  }

  if (value is num) {
    return value != 0;
  }

  if (value is String) {
    final normalized = value.trim().toLowerCase();
    if (normalized == 'true' || normalized == '1') {
      return true;
    }
    if (normalized == 'false' || normalized == '0') {
      return false;
    }
  }

  return fallback;
}
