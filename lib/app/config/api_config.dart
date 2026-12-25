class ApiConfig {
  static const _overrideBaseUrl = String.fromEnvironment('API_BASE_URL');

  static String get baseUrl {
    if (_overrideBaseUrl.isNotEmpty) {
      return _overrideBaseUrl;
    }

    return 'https://warungbabeh.rezkidigiteksolution.com/api/v1';
  }

  static String get publicBaseUrl {
    final url = baseUrl;

    if (url.endsWith('/api/v1')) {
      return url.substring(0, url.length - '/api/v1'.length);
    }

    if (url.endsWith('/api')) {
      return url.substring(0, url.length - '/api'.length);
    }

    return url;
  }

  static String publicMenuUrl(String tableCode, {String? branchCode}) {
    final encodedTableCode = Uri.encodeComponent(
      tableCode.trim().toUpperCase(),
    );
    final normalizedBranchCode = branchCode?.trim().toUpperCase();

    if (normalizedBranchCode != null && normalizedBranchCode.isNotEmpty) {
      return '$publicBaseUrl/menu/'
          '${Uri.encodeComponent(normalizedBranchCode)}/$encodedTableCode';
    }

    return '$publicBaseUrl/menu/$encodedTableCode';
  }
}
