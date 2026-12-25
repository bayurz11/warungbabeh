import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:open_filex/open_filex.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path_provider/path_provider.dart';
import 'package:restopos_mobile/app/widgets/app_back_button.dart';
import 'package:restopos_mobile/app/widgets/app_toast.dart';
import 'package:restopos_mobile/app/widgets/responsive_content.dart';
import 'package:restopos_mobile/app/widgets/swipe_back_wrapper.dart';

const _githubRepository = String.fromEnvironment(
  'GITHUB_REPOSITORY',
  defaultValue: 'bayurz11/warungbabeh',
);

class AppUpdateScreen extends ConsumerStatefulWidget {
  const AppUpdateScreen({super.key});

  @override
  ConsumerState<AppUpdateScreen> createState() => _AppUpdateScreenState();
}

class _AppUpdateScreenState extends ConsumerState<AppUpdateScreen> {
  final _dio = Dio();
  PackageInfo? _packageInfo;
  _GithubRelease? _release;
  String? _error;
  bool _checking = true;
  bool _downloading = false;
  double? _downloadProgress;

  @override
  void initState() {
    super.initState();
    _checkForUpdate();
  }

  Future<void> _checkForUpdate() async {
    setState(() {
      _checking = true;
      _error = null;
      _release = null;
    });
    try {
      final packageInfo = await PackageInfo.fromPlatform();
      if (_githubRepository.trim().isEmpty ||
          !_githubRepository.contains('/')) {
        throw const _UpdateException(
          'Belum ada alamat repositori GitHub. Build aplikasi dengan '
          'GITHUB_REPOSITORY=owner/nama-repo.',
        );
      }
      final response = await _dio.get<Map<String, dynamic>>(
        'https://api.github.com/repos/$_githubRepository/releases/latest',
        options: Options(headers: {'Accept': 'application/vnd.github+json'}),
      );
      final release = _GithubRelease.fromJson(response.data ?? const {});
      final candidates = release.assets.where(_isCompatibleAsset).toList()
        ..sort((a, b) => _assetRank(a).compareTo(_assetRank(b)));
      final asset = candidates.isEmpty ? null : candidates.first;
      if (asset == null) {
        throw const _UpdateException(
          'Rilis GitHub terbaru belum memiliki installer yang sesuai untuk perangkat ini.',
        );
      }
      if (!mounted) return;
      setState(() {
        _packageInfo = packageInfo;
        _release = release.copyWith(asset: asset);
      });
    } on _UpdateException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } on DioException catch (error) {
      final statusCode = error.response?.statusCode;
      if (mounted) {
        setState(() {
          _error = statusCode == 404
              ? 'Rilis GitHub belum ditemukan. Pastikan repositori publik dan sudah memiliki rilis.'
              : 'Tidak dapat memeriksa GitHub. Periksa koneksi internet lalu coba lagi.';
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Pemeriksaan pembaruan gagal. Coba lagi nanti.');
      }
    } finally {
      if (mounted) setState(() => _checking = false);
    }
  }

  bool _isCompatibleAsset(_GithubAsset asset) {
    final name = asset.name.toLowerCase();
    if (Platform.isAndroid) return name.endsWith('.apk');
    if (Platform.isWindows) return name.endsWith('.exe');
    return false;
  }

  int _assetRank(_GithubAsset asset) {
    final name = asset.name.toLowerCase();
    if (Platform.isWindows) return name.contains('setup') ? 0 : 1;
    return name.contains('universal') || name == 'app-release.apk' ? 0 : 1;
  }

  bool get _hasUpdate {
    final installed = _packageInfo?.version;
    final latest = _release?.version;
    if (installed == null || latest == null) return false;
    return _compareVersions(latest, installed) > 0;
  }

  int _compareVersions(String left, String right) {
    List<int> parts(String value) => value
        .replaceFirst(RegExp(r'^[vV]'), '')
        .split('+')
        .first
        .split('-')
        .first
        .split('.')
        .map((part) => int.tryParse(part) ?? 0)
        .toList();
    final a = parts(left);
    final b = parts(right);
    for (var i = 0; i < (a.length > b.length ? a.length : b.length); i++) {
      final av = i < a.length ? a[i] : 0;
      final bv = i < b.length ? b[i] : 0;
      if (av != bv) return av.compareTo(bv);
    }
    return 0;
  }

  Future<void> _downloadAndOpen() async {
    final asset = _release?.asset;
    if (asset == null) return;
    setState(() {
      _downloading = true;
      _downloadProgress = 0;
    });
    try {
      final directory = await getTemporaryDirectory();
      final filePath = '${directory.path}${Platform.pathSeparator}${asset.name}';
      await _dio.download(
        asset.downloadUrl,
        filePath,
        deleteOnError: true,
        onReceiveProgress: (received, total) {
          if (mounted && total > 0) {
            setState(() => _downloadProgress = received / total);
          }
        },
      );
      if (!mounted) return;
      final result = await OpenFilex.open(filePath);
      if (result.type != ResultType.done) {
        AppToast.error(
          context,
          Platform.isAndroid
              ? 'APK sudah diunduh. Izinkan pemasangan aplikasi dari sumber ini, lalu buka file APK.'
              : 'Installer sudah diunduh tetapi tidak dapat dibuka. Jalankan installer dari folder unduhan sementara.',
        );
      }
    } catch (_) {
      if (mounted) AppToast.error(context, 'Unduhan pembaruan gagal.');
    } finally {
      if (mounted) {
        setState(() {
          _downloading = false;
          _downloadProgress = null;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final horizontalPadding = ResponsiveContent.horizontalPagePadding(context);
    return SwipeBackWrapper(
      fallbackRoute: '/settings',
      child: Scaffold(
        appBar: AppBar(
          automaticallyImplyLeading: false,
          leading: AppTopBackButton(fallbackRoute: '/settings'),
          title: const Text('Pembaruan Aplikasi'),
        ),
        body: RefreshIndicator(
          onRefresh: _checkForUpdate,
          child: ListView(
            padding: EdgeInsets.symmetric(
              horizontal: horizontalPadding,
              vertical: 20,
            ),
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Warung Babeh',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      const SizedBox(height: 8),
                      Text('Versi terpasang: ${_packageInfo?.version ?? '...'}'),
                      if (_checking) ...[
                        const SizedBox(height: 20),
                        const LinearProgressIndicator(),
                        const SizedBox(height: 10),
                        const Text('Memeriksa rilis GitHub...'),
                      ] else if (_error != null) ...[
                        const SizedBox(height: 16),
                        Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
                        const SizedBox(height: 12),
                        OutlinedButton.icon(
                          onPressed: _checkForUpdate,
                          icon: const Icon(Icons.refresh),
                          label: const Text('Coba Lagi'),
                        ),
                      ] else ...[
                        const SizedBox(height: 12),
                        Text(
                          _hasUpdate
                              ? 'Versi baru ${_release!.version} tersedia.'
                              : 'Aplikasi sudah menggunakan versi terbaru (${_release!.version}).',
                        ),
                        if ((_release!.notes ?? '').trim().isNotEmpty) ...[
                          const SizedBox(height: 14),
                          Text(
                            'Catatan rilis',
                            style: Theme.of(context).textTheme.titleSmall,
                          ),
                          const SizedBox(height: 4),
                          Text(_release!.notes!.trim()),
                        ],
                        if (_hasUpdate) ...[
                          const SizedBox(height: 18),
                          if (_downloading) ...[
                            LinearProgressIndicator(value: _downloadProgress),
                            const SizedBox(height: 8),
                            Text(
                              _downloadProgress == null
                                  ? 'Menyiapkan unduhan...'
                                  : 'Mengunduh ${(_downloadProgress! * 100).round()}%',
                            ),
                          ] else
                            FilledButton.icon(
                              onPressed: _downloadAndOpen,
                              icon: const Icon(Icons.download),
                              label: const Text('Unduh dan Pasang'),
                            ),
                        ],
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              const Text(
                'Rilis aplikasi diambil dari GitHub. Android akan meminta persetujuan pemasangan APK; Windows akan membuka installer yang diunduh.',
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _GithubRelease {
  const _GithubRelease({
    required this.version,
    required this.notes,
    required this.assets,
    this.asset,
  });

  final String version;
  final String? notes;
  final List<_GithubAsset> assets;
  final _GithubAsset? asset;

  _GithubRelease copyWith({_GithubAsset? asset}) =>
      _GithubRelease(version: version, notes: notes, assets: assets, asset: asset);

  factory _GithubRelease.fromJson(Map<String, dynamic> json) {
    return _GithubRelease(
      version: json['tag_name'] as String? ?? '',
      notes: json['body'] as String?,
      assets: (json['assets'] as List<dynamic>? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(_GithubAsset.fromJson)
          .toList(),
    );
  }
}

class _GithubAsset {
  const _GithubAsset({required this.name, required this.downloadUrl});

  final String name;
  final String downloadUrl;

  factory _GithubAsset.fromJson(Map<String, dynamic> json) => _GithubAsset(
    name: json['name'] as String? ?? '',
    downloadUrl: json['browser_download_url'] as String? ?? '',
  );
}

class _UpdateException implements Exception {
  const _UpdateException(this.message);

  final String message;
}
