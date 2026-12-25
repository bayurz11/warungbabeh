String tableDisplayName({String? name, String? code}) {
  final normalizedName = name?.trim();
  if (normalizedName != null &&
      normalizedName.isNotEmpty &&
      normalizedName != '-') {
    return normalizedName;
  }

  final normalizedCode = code?.trim();
  if (normalizedCode == null ||
      normalizedCode.isEmpty ||
      normalizedCode == '-') {
    return 'Meja';
  }

  final number = RegExp(r'\d+').firstMatch(normalizedCode)?.group(0);
  return number == null ? 'Meja' : 'Meja $number';
}

String tableDisplayTitle({String? name, String? code, String? area}) {
  final title = tableDisplayName(name: name, code: code);
  final normalizedArea = area?.trim();

  if (normalizedArea == null ||
      normalizedArea.isEmpty ||
      normalizedArea == '-') {
    return title;
  }

  return '$title | $normalizedArea';
}

String tableCapacityLabel(int capacity) {
  return capacity > 0 ? '$capacity kursi' : 'Kapasitas belum diatur';
}
