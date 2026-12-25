import 'dart:io';

import 'package:dio/dio.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:heroicons_flutter/heroicons_flutter.dart';
import 'package:restopos_mobile/app/widgets/app_back_button.dart';
import 'package:restopos_mobile/app/widgets/app_toast.dart';
import 'package:restopos_mobile/app/widgets/responsive_content.dart';
import 'package:restopos_mobile/app/widgets/swipe_back_wrapper.dart';
import 'package:restopos_mobile/features/settings/data/master_data_repository.dart';

class RestaurantProfileScreen extends ConsumerStatefulWidget {
  const RestaurantProfileScreen({super.key});

  @override
  ConsumerState<RestaurantProfileScreen> createState() =>
      _RestaurantProfileScreenState();
}

class _RestaurantProfileScreenState
    extends ConsumerState<RestaurantProfileScreen> {
  static const _brandGreen = Color(0xFF0D6B3A);
  static const _brandDeepGreen = Color(0xFF004B36);
  static const _brandCream = Color(0xFFFFF6D8);
  static const _outline = Color(0xFFFFE8A3);
  static const _textMuted = Color(0xFF6E776C);

  final _nameController = TextEditingController();
  final _addressController = TextEditingController();
  final _formKey = GlobalKey<FormState>();

  bool _isLoading = true;
  bool _isSaving = false;
  String? _remoteLogoUrl;
  PlatformFile? _pickedLogo;

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _addressController.dispose();
    super.dispose();
  }

  Future<void> _loadProfile() async {
    setState(() {
      _isLoading = true;
    });

    try {
      final profile = await ref
          .read(masterDataRepositoryProvider)
          .fetchRestaurantProfile();

      if (!mounted) {
        return;
      }

      _nameController.text = profile.restaurantName;
      _addressController.text = profile.restaurantAddress ?? '';

      setState(() {
        _remoteLogoUrl = profile.restaurantLogoUrl;
        _isLoading = false;
      });
    } on DioException catch (error) {
      if (!mounted) {
        return;
      }

      setState(() {
        _isLoading = false;
      });
      AppToast.error(context, _extractError(error));
    } catch (_) {
      if (!mounted) {
        return;
      }

      setState(() {
        _isLoading = false;
      });
      AppToast.error(context, 'Profil restoran belum dapat dimuat.');
    }
  }

  Future<void> _pickLogo() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.image,
      withData: true,
    );

    if (result == null || result.files.isEmpty || !mounted) {
      return;
    }

    final file = result.files.first;
    final extension = file.extension?.toLowerCase();
    if (!{'jpg', 'jpeg', 'png', 'webp'}.contains(extension)) {
      AppToast.error(context, 'Logo harus menggunakan format JPG, PNG, atau WEBP.');
      return;
    }

    if (file.size > 2 * 1024 * 1024) {
      AppToast.error(context, 'Ukuran logo maksimal 2 MB.');
      return;
    }

    setState(() {
      _pickedLogo = file;
    });
  }

  Future<void> _saveProfile() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    setState(() {
      _isSaving = true;
    });

    try {
      final profile = await ref
          .read(masterDataRepositoryProvider)
          .updateRestaurantProfile(
            restaurantName: _nameController.text,
            restaurantAddress: _addressController.text,
            restaurantLogo: _pickedLogo,
          );

      if (!mounted) {
        return;
      }

      setState(() {
        _remoteLogoUrl = profile.restaurantLogoUrl;
        _pickedLogo = null;
        _nameController.text = profile.restaurantName;
        _addressController.text = profile.restaurantAddress ?? '';
      });
      AppToast.success(context, 'Profil restoran berhasil disimpan.');
    } on DioException catch (error) {
      if (!mounted) {
        return;
      }

      AppToast.error(context, _extractError(error));
    } catch (_) {
      if (!mounted) {
        return;
      }

      AppToast.error(context, 'Profil restoran belum dapat disimpan.');
    } finally {
      if (mounted) {
        setState(() {
          _isSaving = false;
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
          leading: const AppTopBackButton(fallbackRoute: '/settings'),
          title: const Text('Profil Restoran'),
        ),
        body: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : ListView(
                padding: const EdgeInsets.fromLTRB(0, 8, 0, 24),
                children: [
                  ResponsiveContent(
                    horizontalPadding: horizontalPadding,
                    child: Container(
                      padding: EdgeInsets.all(
                        ResponsiveContent.isDesktop(context) ? 24 : 20,
                      ),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [_brandGreen, _brandDeepGreen],
                        ),
                        borderRadius: BorderRadius.circular(28),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Identitas Restoran',
                            style: Theme.of(context).textTheme.titleLarge
                                ?.copyWith(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w800,
                                ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Data ini akan dipakai pada struk final dan PDF agar identitas restoran tampil rapi saat dicetak.',
                            style: Theme.of(context).textTheme.bodyMedium
                                ?.copyWith(
                                  color: _brandCream.withValues(alpha: 0.95),
                                  height: 1.45,
                                ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  ResponsiveContent(
                    horizontalPadding: horizontalPadding,
                    child: Container(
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
                              'Data Restoran',
                              style: Theme.of(context).textTheme.titleMedium
                                  ?.copyWith(
                                    fontWeight: FontWeight.w800,
                                    color: _brandDeepGreen,
                                  ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Atur nama, alamat, dan logo untuk kebutuhan struk kasir.',
                              style: Theme.of(context).textTheme.bodySmall
                                  ?.copyWith(
                                    color: _textMuted,
                                    height: 1.4,
                                  ),
                            ),
                            const SizedBox(height: 18),
                            _LogoCard(
                              pickedLogo: _pickedLogo,
                              remoteLogoUrl: _remoteLogoUrl,
                              onPick: _pickLogo,
                            ),
                            const SizedBox(height: 18),
                            TextFormField(
                              controller: _nameController,
                              decoration: const InputDecoration(
                                labelText: 'Nama Restoran',
                                hintText: 'Masukkan nama restoran',
                              ),
                              validator: (value) {
                                if (value == null || value.trim().isEmpty) {
                                  return 'Nama restoran wajib diisi.';
                                }

                                return null;
                              },
                            ),
                            const SizedBox(height: 14),
                            TextFormField(
                              controller: _addressController,
                              maxLines: 3,
                              decoration: const InputDecoration(
                                labelText: 'Alamat',
                                hintText: 'Masukkan alamat restoran',
                              ),
                            ),
                            const SizedBox(height: 18),
                            SizedBox(
                              width: double.infinity,
                              child: FilledButton.icon(
                                onPressed: _isSaving ? null : _saveProfile,
                                icon: _isSaving
                                    ? const SizedBox(
                                        width: 18,
                                        height: 18,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: Colors.white,
                                        ),
                                      )
                                    : const Icon(HeroiconsOutline.check),
                                label: Text(
                                  _isSaving ? 'Menyimpan...' : 'Simpan Profil',
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
      ),
    );
  }

  String _extractError(DioException error) {
    final data = error.response?.data;

    if (data is Map<String, dynamic>) {
      final errors = data['errors'];
      if (errors is Map<String, dynamic>) {
        for (final value in errors.values) {
          if (value is List && value.isNotEmpty) {
            final first = value.first;
            if (first is String && first.trim().isNotEmpty) {
              return first;
            }
          }

          if (value is String && value.trim().isNotEmpty) {
            return value;
          }
        }
      }

      final message = data['message'];
      if (message is String && message.trim().isNotEmpty) {
        return message;
      }
    }

    if (error.type == DioExceptionType.connectionError ||
        error.type == DioExceptionType.connectionTimeout ||
        error.type == DioExceptionType.receiveTimeout) {
      return 'Koneksi ke server bermasalah. Coba lagi beberapa saat.';
    }

    return 'Profil restoran belum dapat disimpan.';
  }
}

class _LogoCard extends StatelessWidget {
  const _LogoCard({
    required this.pickedLogo,
    required this.remoteLogoUrl,
    required this.onPick,
  });

  final PlatformFile? pickedLogo;
  final String? remoteLogoUrl;
  final VoidCallback onPick;

  static const _brandGreen = Color(0xFF0D6B3A);
  static const _brandDeepGreen = Color(0xFF004B36);
  static const _outline = Color(0xFFFFE8A3);
  static const _textMuted = Color(0xFF6E776C);

  @override
  Widget build(BuildContext context) {
    ImageProvider? provider;

    if (pickedLogo?.bytes != null) {
      provider = MemoryImage(pickedLogo!.bytes!);
    } else if (pickedLogo?.path != null && pickedLogo!.path!.isNotEmpty) {
      provider = FileImage(File(pickedLogo!.path!));
    } else if (remoteLogoUrl != null && remoteLogoUrl!.trim().isNotEmpty) {
      provider = NetworkImage(remoteLogoUrl!);
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFFFFCF1),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: _outline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Logo Restoran',
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                  color: _brandDeepGreen,
                ),
          ),
          const SizedBox(height: 6),
          Text(
            'Gunakan logo utama agar struk final dan PDF lebih mudah dikenali pelanggan.',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: _textMuted,
                  height: 1.4,
                ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Container(
                width: 84,
                height: 84,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: _outline),
                  image: provider == null
                      ? null
                      : DecorationImage(image: provider, fit: BoxFit.contain),
                ),
                child: provider == null
                    ? const Icon(
                        HeroiconsOutline.photo,
                        color: _brandGreen,
                        size: 30,
                      )
                    : null,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      pickedLogo?.name ?? 'Belum ada logo dipilih',
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            color: _brandDeepGreen,
                            fontWeight: FontWeight.w700,
                          ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Format gambar PNG atau JPG. Ukuran maksimal 2 MB.',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: _textMuted,
                            height: 1.4,
                          ),
                    ),
                    const SizedBox(height: 10),
                    OutlinedButton.icon(
                      onPressed: onPick,
                      icon: const Icon(HeroiconsOutline.arrowUpTray),
                      label: const Text('Pilih Logo'),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
