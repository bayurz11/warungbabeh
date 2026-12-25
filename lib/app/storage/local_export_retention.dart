import 'dart:io';

Future<void> purgeExpiredExports(
  Directory directory, {
  Duration retention = const Duration(days: 30),
}) async {
  if (!await directory.exists()) {
    return;
  }

  final cutoff = DateTime.now().subtract(retention);
  await for (final entity in directory.list(followLinks: false)) {
    if (entity is! File) {
      continue;
    }

    try {
      final modifiedAt = (await entity.stat()).modified;
      if (modifiedAt.isBefore(cutoff)) {
        await entity.delete();
      }
    } on FileSystemException {
      // A locked export should not block creating a new operational file.
    }
  }
}
