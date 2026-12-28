import 'package:dio/dio.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:restopos_mobile/app/network/api_client.dart';
import 'package:restopos_mobile/features/bills/data/bills_repository.dart';

final masterDataRepositoryProvider = Provider<MasterDataRepository>((ref) {
  return MasterDataRepository(ref.watch(authorizedDioProvider));
});

class MasterDataRepository {
  const MasterDataRepository(this._dio);

  final Dio _dio;

  Future<TaxSettingsData> fetchTaxSettings() async {
    final response = await _dio.get<Map<String, dynamic>>('/settings/tax');
    final data = response.data?['data'] as Map<String, dynamic>? ?? const {};
    return TaxSettingsData.fromJson(data);
  }

  Future<TaxSettingsData> updateTaxSettings({
    required double rate,
    required String receiptTaxNote,
    required bool receiptTaxNoteEnabled,
  }) async {
    final response = await _dio.put<Map<String, dynamic>>(
      '/settings/tax',
      data: {
        'tax_rate_percent': rate,
        'receipt_tax_note': receiptTaxNote,
        'receipt_tax_note_enabled': receiptTaxNoteEnabled,
      },
    );
    final data = response.data?['data'] as Map<String, dynamic>? ?? const {};
    return TaxSettingsData.fromJson(data);
  }

  Future<List<ManageTableItem>> fetchTables() async {
    final response = await _dio.get<Map<String, dynamic>>('/tables');
    final data = response.data?['data'] as List<dynamic>? ?? const [];

    return data
        .map((item) => ManageTableItem.fromJson(item as Map<String, dynamic>))
        .toList();
  }

  Future<void> createTable({
    required String name,
    required int capacity,
    String? area,
    required String status,
    required bool isActive,
  }) async {
    await _dio.post<Map<String, dynamic>>(
      '/tables',
      data: {
        'name': name,
        'capacity': capacity,
        'area': area?.trim().isEmpty ?? true ? null : area?.trim(),
        'status': status,
        'is_active': isActive,
      },
    );
  }

  Future<void> updateTable({
    required int id,
    required String code,
    required String name,
    required int capacity,
    String? area,
    required String status,
    required bool isActive,
  }) async {
    await _dio.patch<Map<String, dynamic>>(
      '/tables/$id',
      data: {
        'code': code,
        'name': name,
        'capacity': capacity,
        'area': area?.trim().isEmpty ?? true ? null : area?.trim(),
        'status': status,
        'is_active': isActive,
      },
    );
  }

  Future<void> deleteTable(int id) async {
    await _dio.delete<Map<String, dynamic>>('/tables/$id');
  }

  Future<List<MenuCategoryItem>> fetchCategories() async {
    final response = await _dio.get<Map<String, dynamic>>('/menu-categories');
    final data = response.data?['data'] as List<dynamic>? ?? const [];

    return data
        .map((item) => MenuCategoryItem.fromJson(item as Map<String, dynamic>))
        .toList();
  }

  Future<void> createCategory({
    required String name,
    required String stationType,
    required int sortOrder,
    required bool isActive,
  }) async {
    await _dio.post<Map<String, dynamic>>(
      '/menu-categories',
      data: {
        'name': name,
        'station_type': stationType,
        'sort_order': sortOrder,
        'is_active': isActive,
      },
    );
  }

  Future<void> updateCategory({
    required int id,
    required String name,
    required String stationType,
    required int sortOrder,
    required bool isActive,
  }) async {
    await _dio.patch<Map<String, dynamic>>(
      '/menu-categories/$id',
      data: {
        'name': name,
        'station_type': stationType,
        'sort_order': sortOrder,
        'is_active': isActive,
      },
    );
  }

  Future<void> reorderCategories(List<MenuCategoryItem> categories) async {
    for (var index = 0; index < categories.length; index++) {
      final category = categories[index];
      await updateCategory(
        id: category.id,
        name: category.name,
        stationType: category.stationType,
        sortOrder: index + 1,
        isActive: category.isActive,
      );
    }
  }

  Future<void> deleteCategory(int id) async {
    await _dio.delete<Map<String, dynamic>>('/menu-categories/$id');
  }

  Future<List<ManageMenuItem>> fetchMenus() async {
    final response = await _dio.get<Map<String, dynamic>>('/menus');
    final data = response.data?['data'] as List<dynamic>? ?? const [];

    return data
        .map((item) => ManageMenuItem.fromJson(item as Map<String, dynamic>))
        .toList();
  }

  Future<List<ManageIngredientItem>> fetchIngredients({String? search}) async {
    final response = await _dio.get<Map<String, dynamic>>(
      '/ingredients',
      queryParameters: {
        if (search != null && search.trim().isNotEmpty) 'search': search.trim(),
      },
    );
    final data = response.data?['data'] as List<dynamic>? ?? const [];

    return data
        .map(
          (item) => ManageIngredientItem.fromJson(item as Map<String, dynamic>),
        )
        .toList();
  }

  Future<void> createIngredient({
    required String name,
    required String unit,
    required double currentStock,
    required double minimumStock,
    required double purchasePrice,
    String? notes,
    required bool isActive,
  }) async {
    await _dio.post<Map<String, dynamic>>(
      '/ingredients',
      data: {
        'name': name,
        'unit': unit,
        'current_stock': currentStock,
        'minimum_stock': minimumStock,
        'purchase_price': purchasePrice,
        'notes': notes?.trim().isEmpty ?? true ? null : notes?.trim(),
        'is_active': isActive,
      },
    );
  }

  Future<void> updateIngredient({
    required int id,
    required String name,
    required String unit,
    required double minimumStock,
    required double purchasePrice,
    String? notes,
    required bool isActive,
  }) async {
    await _dio.patch<Map<String, dynamic>>(
      '/ingredients/$id',
      data: {
        'name': name,
        'unit': unit,
        'minimum_stock': minimumStock,
        'purchase_price': purchasePrice,
        'notes': notes?.trim().isEmpty ?? true ? null : notes?.trim(),
        'is_active': isActive,
      },
    );
  }

  Future<void> adjustIngredientStock({
    required int id,
    required double qtyDelta,
    required String adjustmentType,
    required String reason,
    double? unitCost,
  }) async {
    await _dio.post<Map<String, dynamic>>(
      '/ingredients/$id/adjust-stock',
      data: {
        'qty_delta': qtyDelta,
        'adjustment_type': adjustmentType,
        if (reason.trim().isNotEmpty) 'reason': reason.trim(),
        if (unitCost != null && unitCost > 0) 'unit_cost': unitCost,
      },
    );
  }

  Future<List<IngredientStockMovementItem>> fetchIngredientMovements(
    int id,
  ) async {
    final response = await _dio.get<Map<String, dynamic>>(
      '/ingredients/$id/movements',
    );
    final data = response.data?['data'] as List<dynamic>? ?? const [];

    return data
        .map(
          (item) => IngredientStockMovementItem.fromJson(
            item as Map<String, dynamic>,
          ),
        )
        .toList();
  }

  Future<void> deleteIngredient(int id) async {
    await _dio.delete<Map<String, dynamic>>('/ingredients/$id');
  }

  Future<List<ShoppingNoteItem>> fetchShoppingNotes({String? status}) async {
    final response = await _dio.get<Map<String, dynamic>>(
      '/shopping-notes',
      queryParameters: {
        if (status != null && status.trim().isNotEmpty) 'status': status.trim(),
      },
    );
    final data = response.data?['data'] as List<dynamic>? ?? const [];

    return data
        .map((item) => ShoppingNoteItem.fromJson(item as Map<String, dynamic>))
        .toList();
  }

  Future<void> syncShoppingNotesFromLowStock() async {
    await _dio.post<Map<String, dynamic>>('/shopping-notes/sync-low-stock');
  }

  Future<void> createShoppingNote({
    int? ingredientId,
    required String itemName,
    String? itemUnit,
    double? requestedQty,
    double? estimatedUnitPrice,
    String? notes,
    String source = 'MANUAL',
  }) async {
    final data = <String, dynamic>{'item_name': itemName, 'source': source};

    if (ingredientId != null) {
      data['ingredient_id'] = ingredientId;
    }
    if (itemUnit != null) {
      data['item_unit'] = itemUnit.trim().isEmpty ? null : itemUnit.trim();
    }
    if (requestedQty != null) {
      data['requested_qty'] = requestedQty;
    }
    if (estimatedUnitPrice != null) {
      data['estimated_unit_price'] = estimatedUnitPrice;
    }
    if (notes != null) {
      data['notes'] = notes.trim().isEmpty ? null : notes.trim();
    }

    await _dio.post<Map<String, dynamic>>('/shopping-notes', data: data);
  }

  Future<void> updateShoppingNote({
    required int id,
    String? itemName,
    String? itemUnit,
    double? requestedQty,
    double? estimatedUnitPrice,
    String? notes,
    String? status,
  }) async {
    final data = <String, dynamic>{};

    if (itemName != null) {
      data['item_name'] = itemName;
    }
    if (itemUnit != null) {
      data['item_unit'] = itemUnit;
    }
    if (requestedQty != null) {
      data['requested_qty'] = requestedQty;
    }
    if (estimatedUnitPrice != null) {
      data['estimated_unit_price'] = estimatedUnitPrice;
    }
    if (notes != null) {
      data['notes'] = notes.trim().isEmpty ? null : notes.trim();
    }
    if (status != null) {
      data['status'] = status;
    }

    await _dio.patch<Map<String, dynamic>>('/shopping-notes/$id', data: data);
  }

  Future<void> deleteShoppingNote(int id) async {
    await _dio.delete<Map<String, dynamic>>('/shopping-notes/$id');
  }

  Future<void> createMenu({
    required int categoryId,
    required String name,
    String? description,
    String? imageUrl,
    required double price,
    required String stationType,
    int? stockItemId,
    double? stockDeductionQty,
    required bool isAvailable,
    required bool isActive,
    List<ManageMenuOptionItemPayload>? options,
    List<ManageMenuRecipeItemPayload>? recipeIngredients,
  }) async {
    await _dio.post<Map<String, dynamic>>(
      '/menus',
      data: {
        'category_id': categoryId,
        'name': name,
        'description': description?.trim().isEmpty ?? true
            ? null
            : description?.trim(),
        'image_url': imageUrl?.trim().isEmpty ?? true ? null : imageUrl?.trim(),
        'price': price,
        'station_type': stationType,
        'stock_item_id': stockItemId,
        'stock_deduction_qty': stockDeductionQty,
        'is_available': isAvailable,
        'is_active': isActive,
        if (options != null)
          'options': options
              .map(
                (item) => {
                  'name': item.name,
                  'stock_item_id': item.stockItemId,
                  'stock_deduction_qty': item.stockDeductionQty,
                  'price_delta': item.priceDelta,
                  'is_available': item.isAvailable,
                  'is_active': item.isActive,
                  'sort_order': item.sortOrder,
                },
              )
              .toList(),
        if (recipeIngredients != null)
          'recipe_ingredients': recipeIngredients
              .map(
                (item) => {
                  'ingredient_id': item.ingredientId,
                  'qty_per_portion': item.qtyPerPortion,
                },
              )
              .toList(),
      },
    );
  }

  Future<void> updateMenu({
    required int id,
    required int categoryId,
    required String name,
    String? description,
    String? imageUrl,
    required double price,
    required String stationType,
    int? stockItemId,
    double? stockDeductionQty,
    required bool isAvailable,
    required bool isActive,
    List<ManageMenuOptionItemPayload>? options,
    List<ManageMenuRecipeItemPayload>? recipeIngredients,
  }) async {
    await _dio.patch<Map<String, dynamic>>(
      '/menus/$id',
      data: {
        'category_id': categoryId,
        'name': name,
        'description': description?.trim().isEmpty ?? true
            ? null
            : description?.trim(),
        'image_url': imageUrl?.trim().isEmpty ?? true ? null : imageUrl?.trim(),
        'price': price,
        'station_type': stationType,
        'stock_item_id': stockItemId,
        'stock_deduction_qty': stockDeductionQty,
        'is_available': isAvailable,
        'is_active': isActive,
        if (options != null)
          'options': options
              .map(
                (item) => {
                  if (item.id != null) 'id': item.id,
                  'name': item.name,
                  'stock_item_id': item.stockItemId,
                  'stock_deduction_qty': item.stockDeductionQty,
                  'price_delta': item.priceDelta,
                  'is_available': item.isAvailable,
                  'is_active': item.isActive,
                  'sort_order': item.sortOrder,
                },
              )
              .toList(),
        if (recipeIngredients != null)
          'recipe_ingredients': recipeIngredients
              .map(
                (item) => {
                  'ingredient_id': item.ingredientId,
                  'qty_per_portion': item.qtyPerPortion,
                },
              )
              .toList(),
      },
    );
  }

  Future<void> deleteMenu(int id) async {
    await _dio.delete<Map<String, dynamic>>('/menus/$id');
  }

  Future<List<ManageCustomerItem>> fetchCustomers({String? search}) async {
    final response = await _dio.get<Map<String, dynamic>>(
      '/customers',
      queryParameters: {
        'per_page': 100,
        if (search != null && search.trim().isNotEmpty) 'search': search.trim(),
      },
    );
    final data = response.data?['data'] as List<dynamic>? ?? const [];

    return data
        .map(
          (item) => ManageCustomerItem.fromJson(item as Map<String, dynamic>),
        )
        .toList();
  }

  Future<void> createCustomer({
    required String name,
    String? phone,
    String? email,
    String? notes,
  }) async {
    await _dio.post<Map<String, dynamic>>(
      '/customers',
      data: {
        'name': name,
        'phone': phone?.trim().isEmpty ?? true ? null : phone?.trim(),
        'email': email?.trim().isEmpty ?? true ? null : email?.trim(),
        'notes': notes?.trim().isEmpty ?? true ? null : notes?.trim(),
      },
    );
  }

  Future<void> updateCustomer({
    required int id,
    required String name,
    String? phone,
    String? email,
    String? notes,
    int? rewardPoints,
  }) async {
    await _dio.patch<Map<String, dynamic>>(
      '/customers/$id',
      data: {
        'name': name,
        'phone': phone?.trim().isEmpty ?? true ? null : phone?.trim(),
        'email': email?.trim().isEmpty ?? true ? null : email?.trim(),
        'notes': notes?.trim().isEmpty ?? true ? null : notes?.trim(),
        'reward_points': rewardPoints,
      },
    );
  }

  Future<void> deleteCustomer(int id) async {
    await _dio.delete<Map<String, dynamic>>('/customers/$id');
  }

  Future<CustomerPurchaseHistory> fetchCustomerPurchaseHistory(int id) async {
    final response = await _dio.get<Map<String, dynamic>>(
      '/customers/$id/purchase-history',
      queryParameters: const {'per_page': 50},
    );
    final data = response.data?['data'] as Map<String, dynamic>? ?? const {};

    return CustomerPurchaseHistory.fromJson(data);
  }

  Future<List<ManageReservationItem>> fetchReservations({
    String? status,
  }) async {
    final response = await _dio.get<Map<String, dynamic>>(
      '/reservations',
      queryParameters: {
        'per_page': 100,
        if (status != null && status.trim().isNotEmpty) 'status': status.trim(),
      },
    );
    final data = response.data?['data'] as List<dynamic>? ?? const [];

    return data
        .map(
          (item) =>
              ManageReservationItem.fromJson(item as Map<String, dynamic>),
        )
        .toList();
  }

  Future<void> createReservation({
    int? customerId,
    required String guestName,
    required String guestPhone,
    required int tableId,
    List<int> extraTableIds = const [],
    required DateTime reservedAt,
    required int guestCount,
    int durationMinutes = 120,
    int arrivalGraceMinutes = 15,
    double depositRequiredAmount = 0,
    String source = 'PHONE',
    String? notes,
  }) async {
    await _dio.post<Map<String, dynamic>>(
      '/reservations',
      data: {
        'customer_id': customerId,
        'guest_name': guestName.trim(),
        'guest_phone': guestPhone.trim(),
        'table_id': tableId,
        'extra_table_ids': extraTableIds,
        'reserved_at': reservedAt.toIso8601String(),
        'guest_count': guestCount,
        'duration_minutes': durationMinutes,
        'arrival_grace_minutes': arrivalGraceMinutes,
        'deposit_required_amount': depositRequiredAmount,
        'source': source,
        'notes': notes?.trim().isEmpty ?? true ? null : notes?.trim(),
      },
    );
  }

  Future<void> confirmReservation(int reservationId) async {
    await _dio.post<Map<String, dynamic>>(
      '/reservations/$reservationId/confirm',
    );
  }

  Future<void> checkInReservation(int reservationId) async {
    await _dio.post<Map<String, dynamic>>(
      '/reservations/$reservationId/check-in',
    );
  }

  Future<void> markReservationNoShow(int reservationId) async {
    await _dio.post<Map<String, dynamic>>(
      '/reservations/$reservationId/no-show',
    );
  }

  Future<void> cancelReservation({
    required int reservationId,
    required String reason,
    String? depositAction,
  }) async {
    await _dio.post<Map<String, dynamic>>(
      '/reservations/$reservationId/cancel',
      data: {'reason': reason.trim(), 'deposit_action': ?depositAction},
    );
  }

  Future<void> addReservationDeposit({
    required int reservationId,
    required double amount,
    required String paymentMethod,
    String? referenceNo,
    String? notes,
  }) async {
    await _dio.post<Map<String, dynamic>>(
      '/reservations/$reservationId/deposit',
      data: {
        'amount': amount,
        'payment_method': paymentMethod,
        if (referenceNo?.trim().isNotEmpty ?? false)
          'reference_no': referenceNo!.trim(),
        if (notes?.trim().isNotEmpty ?? false) 'notes': notes!.trim(),
      },
    );
  }

  Future<CreatedBill> convertReservationToBill(int reservationId) async {
    final response = await _dio.post<Map<String, dynamic>>(
      '/reservations/$reservationId/convert-to-bill',
    );
    final data = response.data?['data'] as Map<String, dynamic>;

    return CreatedBill.fromJson(data);
  }

  Future<RestaurantProfileData> fetchRestaurantProfile() async {
    final response = await _dio.get<Map<String, dynamic>>(
      '/settings/restaurant-profile',
    );
    final data = response.data?['data'] as Map<String, dynamic>? ?? const {};

    return RestaurantProfileData.fromJson(data);
  }

  Future<RestaurantProfileData> updateRestaurantProfile({
    required String restaurantName,
    String? restaurantAddress,
    PlatformFile? restaurantLogo,
  }) async {
    final trimmedAddress = restaurantAddress?.trim();
    final payload = {
      'restaurant_name': restaurantName.trim(),
      'restaurant_address': trimmedAddress == null || trimmedAddress.isEmpty
          ? null
          : trimmedAddress,
    };

    late final Response<Map<String, dynamic>> response;

    if (restaurantLogo == null) {
      response = await _dio.post<Map<String, dynamic>>(
        '/settings/restaurant-profile',
        data: payload,
      );
    } else {
      final formData = FormData.fromMap({
        ...payload,
        'restaurant_logo': restaurantLogo.bytes != null
            ? MultipartFile.fromBytes(
                restaurantLogo.bytes!,
                filename: restaurantLogo.name,
              )
            : await MultipartFile.fromFile(
                restaurantLogo.path!,
                filename: restaurantLogo.name,
              ),
      });

      response = await _dio.post<Map<String, dynamic>>(
        '/settings/restaurant-profile',
        data: formData,
      );
    }

    final data = response.data?['data'] as Map<String, dynamic>? ?? const {};

    return RestaurantProfileData.fromJson(data);
  }

  Future<ReminderSettingsData> fetchReminderSettings() async {
    final response = await _dio.get<Map<String, dynamic>>(
      '/settings/reminders',
    );
    final data = response.data?['data'] as Map<String, dynamic>? ?? const {};

    return ReminderSettingsData.fromJson(data);
  }

  Future<ReminderSettingsData> updateReminderSettings({
    required bool reservationRemindersEnabled,
    required int reservationReminderMinutesBefore,
    required bool eventRemindersEnabled,
    required int eventReminderMinutesBefore,
    required int dashboardReminderLimit,
  }) async {
    final response = await _dio.post<Map<String, dynamic>>(
      '/settings/reminders',
      data: {
        'reservation_reminders_enabled': reservationRemindersEnabled,
        'reservation_reminder_minutes_before': reservationReminderMinutesBefore,
        'event_reminders_enabled': eventRemindersEnabled,
        'event_reminder_minutes_before': eventReminderMinutesBefore,
        'dashboard_reminder_limit': dashboardReminderLimit,
      },
    );
    final data = response.data?['data'] as Map<String, dynamic>? ?? const {};

    return ReminderSettingsData.fromJson(data);
  }

  Future<PushNotificationSettingsData> fetchPushNotificationSettings() async {
    final response = await _dio.get<Map<String, dynamic>>(
      '/settings/push-notifications',
    );
    final data = response.data?['data'] as Map<String, dynamic>? ?? const {};
    return PushNotificationSettingsData.fromJson(data);
  }

  Future<PushNotificationSettingsData> updatePushNotificationSettings(
    PushNotificationSettingsData settings,
  ) async {
    final response = await _dio.put<Map<String, dynamic>>(
      '/settings/push-notifications',
      data: settings.toJson(),
    );
    final data = response.data?['data'] as Map<String, dynamic>? ?? const {};
    return PushNotificationSettingsData.fromJson(data);
  }
}

class TaxSettingsData {
  const TaxSettingsData({
    required this.rate,
    required this.receiptTaxNote,
    required this.receiptTaxNoteEnabled,
  });

  final double rate;
  final String receiptTaxNote;
  final bool receiptTaxNoteEnabled;

  factory TaxSettingsData.fromJson(
    Map<String, dynamic> json,
  ) => TaxSettingsData(
    rate: (json['tax_rate_percent'] as num?)?.toDouble() ?? 0,
    receiptTaxNote:
        json['receipt_tax_note'] as String? ??
        'Pajak atas transaksi ini ditanggung dan disetorkan oleh restoran sesuai ketentuan yang berlaku.',
    receiptTaxNoteEnabled: json['receipt_tax_note_enabled'] as bool? ?? true,
  );
}

class RestaurantProfileData {
  const RestaurantProfileData({
    required this.restaurantName,
    required this.restaurantAddress,
    required this.restaurantLogoUrl,
  });

  final String restaurantName;
  final String? restaurantAddress;
  final String? restaurantLogoUrl;

  factory RestaurantProfileData.fromJson(Map<String, dynamic> json) {
    return RestaurantProfileData(
      restaurantName: _asString(
        json['restaurant_name'],
        fallback: 'Warung Babeh',
      ),
      restaurantAddress: json['restaurant_address']?.toString(),
      restaurantLogoUrl: json['restaurant_logo_url']?.toString(),
    );
  }
}

class ReminderSettingsData {
  const ReminderSettingsData({
    required this.reservationRemindersEnabled,
    required this.reservationReminderMinutesBefore,
    required this.eventRemindersEnabled,
    required this.eventReminderMinutesBefore,
    required this.dashboardReminderLimit,
  });

  final bool reservationRemindersEnabled;
  final int reservationReminderMinutesBefore;
  final bool eventRemindersEnabled;
  final int eventReminderMinutesBefore;
  final int dashboardReminderLimit;

  factory ReminderSettingsData.fromJson(Map<String, dynamic> json) {
    return ReminderSettingsData(
      reservationRemindersEnabled: _asBool(
        json['reservation_reminders_enabled'],
        fallback: true,
      ),
      reservationReminderMinutesBefore: _asInt(
        json['reservation_reminder_minutes_before'],
        fallback: 120,
      ),
      eventRemindersEnabled: _asBool(
        json['event_reminders_enabled'],
        fallback: true,
      ),
      eventReminderMinutesBefore: _asInt(
        json['event_reminder_minutes_before'],
        fallback: 1440,
      ),
      dashboardReminderLimit: _asInt(
        json['dashboard_reminder_limit'],
        fallback: 4,
      ),
    );
  }
}

class PushNotificationSettingsData {
  const PushNotificationSettingsData({
    required this.enabled,
    required this.kitchenNew,
    required this.barNew,
    required this.waiterReady,
    required this.qrPending,
    required this.cashierBill,
    required this.operationalReminders,
  });

  final bool enabled;
  final bool kitchenNew;
  final bool barNew;
  final bool waiterReady;
  final bool qrPending;
  final bool cashierBill;
  final bool operationalReminders;

  factory PushNotificationSettingsData.fromJson(Map<String, dynamic> json) =>
      PushNotificationSettingsData(
        enabled: _asBool(json['enabled'], fallback: true),
        kitchenNew: _asBool(json['kitchen_new'], fallback: true),
        barNew: _asBool(json['bar_new'], fallback: true),
        waiterReady: _asBool(json['waiter_ready'], fallback: true),
        qrPending: _asBool(json['qr_pending'], fallback: true),
        cashierBill: _asBool(json['cashier_bill'], fallback: true),
        operationalReminders: _asBool(
          json['operational_reminders'],
          fallback: true,
        ),
      );

  Map<String, dynamic> toJson() => {
    'enabled': enabled,
    'kitchen_new': kitchenNew,
    'bar_new': barNew,
    'waiter_ready': waiterReady,
    'qr_pending': qrPending,
    'cashier_bill': cashierBill,
    'operational_reminders': operationalReminders,
  };

  PushNotificationSettingsData copyWith({
    bool? enabled,
    bool? kitchenNew,
    bool? barNew,
    bool? waiterReady,
    bool? qrPending,
    bool? cashierBill,
    bool? operationalReminders,
  }) => PushNotificationSettingsData(
    enabled: enabled ?? this.enabled,
    kitchenNew: kitchenNew ?? this.kitchenNew,
    barNew: barNew ?? this.barNew,
    waiterReady: waiterReady ?? this.waiterReady,
    qrPending: qrPending ?? this.qrPending,
    cashierBill: cashierBill ?? this.cashierBill,
    operationalReminders: operationalReminders ?? this.operationalReminders,
  );
}

class ManageTableItem {
  const ManageTableItem({
    required this.id,
    required this.code,
    required this.name,
    required this.capacity,
    required this.area,
    required this.status,
    required this.isActive,
  });

  final int id;
  final String code;
  final String name;
  final int capacity;
  final String? area;
  final String status;
  final bool isActive;

  factory ManageTableItem.fromJson(Map<String, dynamic> json) {
    return ManageTableItem(
      id: _asInt(json['id']),
      code: _asString(json['code']),
      name: _asString(json['name']),
      capacity: _asInt(json['capacity'], fallback: 1),
      area: json['area']?.toString(),
      status: _asString(json['status'], fallback: 'AVAILABLE'),
      isActive: _asBool(json['is_active'], fallback: true),
    );
  }
}

class MenuCategoryItem {
  const MenuCategoryItem({
    required this.id,
    required this.name,
    required this.stationType,
    required this.sortOrder,
    required this.isActive,
    required this.menuCount,
  });

  final int id;
  final String name;
  final String stationType;
  final int sortOrder;
  final bool isActive;
  final int menuCount;

  factory MenuCategoryItem.fromJson(Map<String, dynamic> json) {
    return MenuCategoryItem(
      id: _asInt(json['id']),
      name: _asString(json['name']),
      stationType: _asString(json['station_type']),
      sortOrder: _asInt(json['sort_order']),
      isActive: _asBool(json['is_active'], fallback: true),
      menuCount: _asInt(json['menus_count']),
    );
  }
}

class ManageMenuItem {
  const ManageMenuItem({
    required this.id,
    required this.categoryId,
    required this.categoryName,
    required this.sku,
    required this.name,
    required this.description,
    required this.imageUrl,
    required this.price,
    required this.stationType,
    required this.stockItemId,
    required this.stockItemName,
    required this.stockItemUnit,
    required this.stockDeductionQty,
    required this.isAvailable,
    required this.isStockAvailable,
    required this.isActive,
    required this.options,
    required this.recipeIngredients,
  });

  final int id;
  final int categoryId;
  final String categoryName;
  final String sku;
  final String name;
  final String? description;
  final String? imageUrl;
  final double price;
  final String stationType;
  final int? stockItemId;
  final String? stockItemName;
  final String? stockItemUnit;
  final double stockDeductionQty;
  final bool isAvailable;
  final bool isStockAvailable;
  final bool isActive;
  final List<ManageMenuOptionItem> options;
  final List<ManageMenuRecipeItem> recipeIngredients;

  factory ManageMenuItem.fromJson(Map<String, dynamic> json) {
    final category = json['category'] as Map<String, dynamic>?;
    final stockItem = json['stock_item'] as Map<String, dynamic>?;
    final options = (json['options'] as List<dynamic>? ?? const [])
        .map(
          (item) => ManageMenuOptionItem.fromJson(item as Map<String, dynamic>),
        )
        .toList();
    final recipeIngredients =
        (json['recipe_ingredients'] as List<dynamic>? ?? const [])
            .map(
              (item) =>
                  ManageMenuRecipeItem.fromJson(item as Map<String, dynamic>),
            )
            .toList();

    return ManageMenuItem(
      id: _asInt(json['id']),
      categoryId: _asInt(json['category_id']),
      categoryName: _asString(category?['name']),
      sku: _asString(json['sku']),
      name: _asString(json['name']),
      description: json['description']?.toString(),
      imageUrl: json['image_url']?.toString(),
      price: _asDouble(json['price']),
      stationType: _asString(json['station_type']),
      stockItemId: stockItem == null
          ? _nullableInt(json['stock_item_id'])
          : _asInt(stockItem['id']),
      stockItemName: stockItem?['name']?.toString(),
      stockItemUnit: stockItem?['unit']?.toString(),
      stockDeductionQty: _asDouble(json['stock_deduction_qty'], fallback: 1),
      isAvailable: _asBool(json['is_available'], fallback: true),
      isStockAvailable: _asBool(json['is_stock_available'], fallback: true),
      isActive: _asBool(json['is_active'], fallback: true),
      options: options,
      recipeIngredients: recipeIngredients,
    );
  }
}

class ManageMenuOptionItem {
  const ManageMenuOptionItem({
    required this.id,
    required this.stockItemId,
    required this.stockItemName,
    required this.stockItemUnit,
    required this.stockDeductionQty,
    required this.name,
    required this.priceDelta,
    required this.isAvailable,
    required this.isStockAvailable,
    required this.isActive,
    required this.sortOrder,
  });

  final int id;
  final int? stockItemId;
  final String? stockItemName;
  final String? stockItemUnit;
  final double stockDeductionQty;
  final String name;
  final double priceDelta;
  final bool isAvailable;
  final bool isStockAvailable;
  final bool isActive;
  final int sortOrder;

  bool get canOrder => isActive && isAvailable && isStockAvailable;

  factory ManageMenuOptionItem.fromJson(Map<String, dynamic> json) {
    final stockItem = json['stock_item'] as Map<String, dynamic>?;

    return ManageMenuOptionItem(
      id: _asInt(json['id']),
      stockItemId: stockItem == null
          ? _nullableInt(json['stock_item_id'])
          : _asInt(stockItem['id']),
      stockItemName: stockItem?['name']?.toString(),
      stockItemUnit: stockItem?['unit']?.toString(),
      stockDeductionQty: _asDouble(json['stock_deduction_qty'], fallback: 1),
      name: _asString(json['name']),
      priceDelta: _asDouble(json['price_delta']),
      isAvailable: _asBool(json['is_available'], fallback: true),
      isStockAvailable: _asBool(json['is_stock_available'], fallback: true),
      isActive: _asBool(json['is_active'], fallback: true),
      sortOrder: _asInt(json['sort_order']),
    );
  }
}

class ManageMenuOptionItemPayload {
  const ManageMenuOptionItemPayload({
    this.id,
    this.stockItemId,
    this.stockDeductionQty,
    required this.name,
    required this.priceDelta,
    required this.isAvailable,
    required this.isActive,
    required this.sortOrder,
  });

  final int? id;
  final int? stockItemId;
  final double? stockDeductionQty;
  final String name;
  final double priceDelta;
  final bool isAvailable;
  final bool isActive;
  final int sortOrder;
}

class ManageMenuRecipeItem {
  const ManageMenuRecipeItem({
    required this.id,
    required this.code,
    required this.name,
    required this.unit,
    required this.currentStock,
    required this.minimumStock,
    required this.qtyPerPortion,
  });

  final int id;
  final String code;
  final String name;
  final String unit;
  final double currentStock;
  final double minimumStock;
  final double qtyPerPortion;

  factory ManageMenuRecipeItem.fromJson(Map<String, dynamic> json) {
    return ManageMenuRecipeItem(
      id: _asInt(json['id']),
      code: _asString(json['code']),
      name: _asString(json['name']),
      unit: _asString(json['unit']),
      currentStock: _asDouble(json['current_stock']),
      minimumStock: _asDouble(json['minimum_stock']),
      qtyPerPortion: _asDouble(json['qty_per_portion'], fallback: 1),
    );
  }
}

class ManageMenuRecipeItemPayload {
  const ManageMenuRecipeItemPayload({
    required this.ingredientId,
    required this.qtyPerPortion,
  });

  final int ingredientId;
  final double qtyPerPortion;
}

class ManageIngredientItem {
  const ManageIngredientItem({
    required this.id,
    required this.code,
    required this.name,
    required this.unit,
    required this.currentStock,
    required this.minimumStock,
    required this.purchasePrice,
    required this.lastPurchasePrice,
    required this.notes,
    required this.isActive,
    required this.menusCount,
    required this.linkedMenusCount,
    required this.linkedMenuOptionsCount,
  });

  final int id;
  final String code;
  final String name;
  final String unit;
  final double currentStock;
  final double minimumStock;
  final double purchasePrice;
  final double lastPurchasePrice;
  final String? notes;
  final bool isActive;
  final int menusCount;
  final int linkedMenusCount;
  final int linkedMenuOptionsCount;

  bool get isLowStock => currentStock <= minimumStock;
  int get totalMenuUsageCount =>
      menusCount + linkedMenusCount + linkedMenuOptionsCount;

  factory ManageIngredientItem.fromJson(Map<String, dynamic> json) {
    return ManageIngredientItem(
      id: _asInt(json['id']),
      code: _asString(json['code']),
      name: _asString(json['name']),
      unit: _asString(json['unit']),
      currentStock: _asDouble(json['current_stock']),
      minimumStock: _asDouble(json['minimum_stock']),
      purchasePrice: _asDouble(json['purchase_price']),
      lastPurchasePrice: _asDouble(json['last_purchase_price']),
      notes: json['notes']?.toString(),
      isActive: _asBool(json['is_active'], fallback: true),
      menusCount: _asInt(json['menus_count']),
      linkedMenusCount: _asInt(json['linked_menus_count']),
      linkedMenuOptionsCount: _asInt(json['linked_menu_options_count']),
    );
  }
}

class IngredientStockMovementItem {
  const IngredientStockMovementItem({
    required this.id,
    required this.movementType,
    required this.qtyDelta,
    required this.stockBefore,
    required this.stockAfter,
    required this.unitCost,
    required this.totalCost,
    required this.reason,
    required this.createdAt,
    required this.userName,
    required this.userUsername,
  });

  final int id;
  final String movementType;
  final double qtyDelta;
  final double stockBefore;
  final double stockAfter;
  final double? unitCost;
  final double? totalCost;
  final String? reason;
  final DateTime? createdAt;
  final String? userName;
  final String? userUsername;

  factory IngredientStockMovementItem.fromJson(Map<String, dynamic> json) {
    final user = json['user'] as Map<String, dynamic>?;

    return IngredientStockMovementItem(
      id: _asInt(json['id']),
      movementType: _asString(json['movement_type']),
      qtyDelta: _asDouble(json['qty_delta']),
      stockBefore: _asDouble(json['stock_before']),
      stockAfter: _asDouble(json['stock_after']),
      unitCost: _nullableDouble(json['unit_cost']),
      totalCost: _nullableDouble(json['total_cost']),
      reason: json['reason']?.toString(),
      createdAt: DateTime.tryParse(json['created_at']?.toString() ?? ''),
      userName: user?['name']?.toString(),
      userUsername: user?['username']?.toString(),
    );
  }
}

class ShoppingNoteItem {
  const ShoppingNoteItem({
    required this.id,
    required this.ingredientId,
    required this.ingredientCode,
    required this.itemName,
    required this.itemUnit,
    required this.requestedQty,
    required this.currentStock,
    required this.minimumStock,
    required this.estimatedUnitPrice,
    required this.status,
    required this.source,
    required this.notes,
    required this.completedAt,
  });

  final int id;
  final int? ingredientId;
  final String? ingredientCode;
  final String itemName;
  final String? itemUnit;
  final double? requestedQty;
  final double? currentStock;
  final double? minimumStock;
  final double? estimatedUnitPrice;
  final String status;
  final String source;
  final String? notes;
  final DateTime? completedAt;

  bool get isOpen => status == 'OPEN';
  bool get isBought => status == 'BOUGHT';

  factory ShoppingNoteItem.fromJson(Map<String, dynamic> json) {
    final ingredient = json['ingredient'] as Map<String, dynamic>?;

    return ShoppingNoteItem(
      id: _asInt(json['id']),
      ingredientId: ingredient == null
          ? _nullableInt(json['ingredient_id'])
          : _asInt(ingredient['id']),
      ingredientCode: ingredient?['code']?.toString(),
      itemName: _asString(json['item_name']),
      itemUnit: json['item_unit']?.toString(),
      requestedQty: _nullableDouble(json['requested_qty']),
      currentStock: _nullableDouble(json['current_stock']),
      minimumStock: _nullableDouble(json['minimum_stock']),
      estimatedUnitPrice: _nullableDouble(json['estimated_unit_price']),
      status: _asString(json['status'], fallback: 'OPEN'),
      source: _asString(json['source'], fallback: 'MANUAL'),
      notes: json['notes']?.toString(),
      completedAt: DateTime.tryParse(json['completed_at']?.toString() ?? ''),
    );
  }
}

class ManageCustomerItem {
  const ManageCustomerItem({
    required this.id,
    required this.name,
    required this.phone,
    required this.email,
    required this.memberCode,
    required this.rewardPoints,
    required this.notes,
  });

  final int id;
  final String name;
  final String? phone;
  final String? email;
  final String? memberCode;
  final int rewardPoints;
  final String? notes;

  factory ManageCustomerItem.fromJson(Map<String, dynamic> json) {
    return ManageCustomerItem(
      id: _asInt(json['id']),
      name: _asString(json['name']),
      phone: json['phone']?.toString(),
      email: json['email']?.toString(),
      memberCode: json['member_code']?.toString(),
      rewardPoints: _asInt(json['reward_points']),
      notes: json['notes']?.toString(),
    );
  }
}

class CustomerPurchaseHistory {
  const CustomerPurchaseHistory({
    required this.customer,
    required this.transactionCount,
    required this.totalSpent,
    required this.averageTransaction,
    required this.lastPurchaseAt,
    required this.purchases,
  });

  final ManageCustomerItem customer;
  final int transactionCount;
  final double totalSpent;
  final double averageTransaction;
  final DateTime? lastPurchaseAt;
  final List<CustomerPurchaseItem> purchases;

  factory CustomerPurchaseHistory.fromJson(Map<String, dynamic> json) {
    final summary = json['summary'] as Map<String, dynamic>? ?? const {};
    final customerJson =
        json['customer'] as Map<String, dynamic>? ?? const <String, dynamic>{};

    return CustomerPurchaseHistory(
      customer: ManageCustomerItem.fromJson(customerJson),
      transactionCount: _asInt(summary['transaction_count']),
      totalSpent: _asDouble(summary['total_spent']),
      averageTransaction: _asDouble(summary['average_transaction']),
      lastPurchaseAt: DateTime.tryParse(
        summary['last_purchase_at']?.toString() ?? '',
      ),
      purchases: (json['purchases'] as List<dynamic>? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(CustomerPurchaseItem.fromJson)
          .toList(growable: false),
    );
  }
}

class CustomerPurchaseItem {
  const CustomerPurchaseItem({
    required this.id,
    required this.billNo,
    required this.billType,
    required this.status,
    required this.grandTotal,
    required this.paidTotal,
    required this.itemsCount,
    required this.purchasedAt,
    required this.tableName,
    required this.items,
  });

  final int id;
  final String billNo;
  final String billType;
  final String status;
  final double grandTotal;
  final double paidTotal;
  final int itemsCount;
  final DateTime? purchasedAt;
  final String? tableName;
  final List<CustomerPurchaseLine> items;

  factory CustomerPurchaseItem.fromJson(Map<String, dynamic> json) {
    final table = json['table'] as Map<String, dynamic>?;

    return CustomerPurchaseItem(
      id: _asInt(json['id']),
      billNo: _asString(json['bill_no']),
      billType: _asString(json['bill_type']),
      status: _asString(json['status']),
      grandTotal: _asDouble(json['grand_total']),
      paidTotal: _asDouble(json['paid_total']),
      itemsCount: _asInt(json['items_count']),
      purchasedAt: DateTime.tryParse(
        (json['closed_at'] ?? json['opened_at'] ?? json['created_at'])
                ?.toString() ??
            '',
      ),
      tableName: table == null
          ? null
          : _asString(table['name'], fallback: _asString(table['code'])),
      items: (json['items'] as List<dynamic>? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(CustomerPurchaseLine.fromJson)
          .toList(growable: false),
    );
  }
}

class CustomerPurchaseLine {
  const CustomerPurchaseLine({
    required this.name,
    required this.quantity,
    required this.lineTotal,
  });

  final String name;
  final int quantity;
  final double lineTotal;

  factory CustomerPurchaseLine.fromJson(Map<String, dynamic> json) {
    return CustomerPurchaseLine(
      name: _asString(json['menu_name'], fallback: 'Item menu'),
      quantity: _asInt(json['qty']),
      lineTotal: _asDouble(json['line_total']),
    );
  }
}

class ManageReservationItem {
  const ManageReservationItem({
    required this.id,
    required this.customerId,
    required this.customerName,
    required this.guestName,
    required this.guestPhone,
    required this.tableId,
    required this.tableCode,
    required this.tableName,
    required this.reservationCode,
    required this.reservedAt,
    required this.guestCount,
    required this.status,
    required this.notes,
    required this.tables,
    required this.durationMinutes,
    required this.arrivalGraceMinutes,
    required this.depositRequiredAmount,
    required this.depositTotal,
  });

  final int id;
  final int? customerId;
  final String? customerName;
  final String guestName;
  final String guestPhone;
  final int? tableId;
  final String? tableCode;
  final String? tableName;
  final String reservationCode;
  final DateTime? reservedAt;
  final int guestCount;
  final String status;
  final String? notes;
  final List<ManageTableItem> tables;
  final int durationMinutes;
  final int arrivalGraceMinutes;
  final double depositRequiredAmount;
  final double depositTotal;

  factory ManageReservationItem.fromJson(Map<String, dynamic> json) {
    final customer = json['customer'] as Map<String, dynamic>?;
    final table = json['table'] as Map<String, dynamic>?;
    final tableRows = json['tables'] as List<dynamic>? ?? const [];

    return ManageReservationItem(
      id: _asInt(json['id']),
      customerId: customer == null ? null : _asInt(customer['id']),
      customerName: customer?['name']?.toString(),
      guestName: _asString(
        json['guest_name'] ?? customer?['name'],
        fallback: 'Pelanggan',
      ),
      guestPhone: _asString(
        json['guest_phone'] ?? customer?['phone'],
        fallback: '-',
      ),
      tableId: table == null ? null : _asInt(table['id']),
      tableCode: table?['code']?.toString(),
      tableName: table?['name']?.toString(),
      reservationCode: _asString(json['reservation_code']),
      reservedAt: DateTime.tryParse(json['reserved_at']?.toString() ?? ''),
      guestCount: _asInt(json['guest_count'], fallback: 1),
      status: _asString(json['status'], fallback: 'PENDING'),
      notes: json['notes']?.toString(),
      tables: tableRows
          .map((row) => ManageTableItem.fromJson(row as Map<String, dynamic>))
          .toList(),
      durationMinutes: _asInt(json['duration_minutes'], fallback: 120),
      arrivalGraceMinutes: _asInt(json['arrival_grace_minutes'], fallback: 15),
      depositRequiredAmount: _asDouble(json['deposit_required_amount']),
      depositTotal: _asDouble(json['deposit_total']),
    );
  }
}

int _asInt(dynamic value, {int fallback = 0}) {
  if (value is num) {
    return value.toInt();
  }

  if (value is String) {
    return int.tryParse(value) ?? fallback;
  }

  return fallback;
}

double _asDouble(dynamic value, {double fallback = 0}) {
  if (value is num) {
    return value.toDouble();
  }

  if (value is String) {
    return double.tryParse(value) ?? fallback;
  }

  return fallback;
}

double? _nullableDouble(dynamic value) {
  if (value == null) {
    return null;
  }

  if (value is num) {
    return value.toDouble();
  }

  if (value is String) {
    return double.tryParse(value);
  }

  return null;
}

int? _nullableInt(dynamic value) {
  if (value == null) {
    return null;
  }

  if (value is num) {
    return value.toInt();
  }

  if (value is String) {
    return int.tryParse(value);
  }

  return null;
}

String _asString(dynamic value, {String fallback = '-'}) {
  if (value == null) {
    return fallback;
  }

  final text = value.toString().trim();
  return text.isEmpty ? fallback : text;
}

bool _asBool(dynamic value, {bool fallback = false}) {
  if (value is bool) {
    return value;
  }

  if (value is num) {
    return value != 0;
  }

  if (value is String) {
    final lowered = value.toLowerCase();
    if (lowered == 'true' || lowered == '1') {
      return true;
    }

    if (lowered == 'false' || lowered == '0') {
      return false;
    }
  }

  return fallback;
}
