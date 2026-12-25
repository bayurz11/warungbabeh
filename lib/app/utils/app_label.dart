String formatBillType(String billType) {
  return switch (billType) {
    'WALK_IN' => 'Take Away',
    'TAKE_AWAY' => 'Take Away',
    'CATERING' => 'Katering/Event',
    'DINE_IN' => 'Makan di Tempat',
    'RESERVATION' => 'Reservasi',
    'DELIVERY' => 'Delivery',
    _ => billType.replaceAll('_', ' '),
  };
}

String formatBillStatus(String status) {
  return switch (status) {
    'OPEN' => 'Buka',
    'ORDERING' => 'Ordering',
    'READY_TO_PAY' => 'Siap Bayar',
    'PARTIALLY_PAID' => 'Bayar Sebagian',
    'PAID' => 'Lunas',
    'SERVED' => 'Sudah Diantar',
    'VOID' => 'Void',
    'REFUND' => 'Refund',
    _ => status.replaceAll('_', ' '),
  };
}

String formatOrderStatus(String status) {
  return switch (status) {
    'WAITING' => 'Menunggu',
    'ACCEPTED' => 'Diterima',
    'COOKING' => 'Cooking',
    'PREPARING' => 'Preparing',
    'READY' => 'Siap',
    'SERVED' => 'Sudah Diantar',
    'CANCELLED' => 'Dibatalkan',
    _ => status.replaceAll('_', ' '),
  };
}

String formatPaymentStatus(String status) {
  return switch (status) {
    'PAID' => 'Lunas',
    'UNPAID' => 'Belum Lunas',
    'PARTIAL' => 'Bayar Sebagian',
    'PARTIALLY_PAID' => 'Bayar Sebagian',
    'VOID' => 'Void',
    'REFUND' => 'Refund',
    _ => status.replaceAll('_', ' '),
  };
}

String formatStationType(String stationType) {
  return switch (stationType) {
    'KITCHEN' => 'Dapur',
    'BAR' => 'Bar',
    _ => stationType.replaceAll('_', ' '),
  };
}

String formatRoleName(String role) {
  return switch (role.toLowerCase()) {
    'owner' => 'Pemilik',
    'admin' => 'Admin',
    'kasir' => 'Kasir',
    'waiter' => 'Pramusaji',
    'kitchen' => 'Dapur',
    'bar' => 'Bar',
    _ => role.replaceAll('_', ' '),
  };
}

String formatPaymentMethod(String method) {
  return switch (method) {
    'CASH' => 'Tunai',
    'QRIS_MANUAL' => 'QRIS Manual',
    'TRANSFER' => 'Transfer Bank',
    'DEBIT' => 'Kartu Debit',
    'KREDIT' => 'Kartu Kredit',
    'VOUCHER' => 'Voucher',
    _ => method.replaceAll('_', ' '),
  };
}
