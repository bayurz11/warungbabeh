import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:heroicons_flutter/heroicons_flutter.dart';
import 'package:restopos_mobile/app/widgets/app_back_button.dart';
import 'package:restopos_mobile/app/widgets/app_toast.dart';
import 'package:restopos_mobile/app/widgets/responsive_content.dart';
import 'package:restopos_mobile/app/widgets/swipe_back_wrapper.dart';
import 'package:restopos_mobile/features/settings/data/master_data_repository.dart';

class ReminderSettingsScreen extends ConsumerStatefulWidget {
  const ReminderSettingsScreen({super.key});

  static const _brandGreen = Color(0xFF0D6B3A);
  static const _brandDeepGreen = Color(0xFF004B36);
  static const _brandCream = Color(0xFFFFF6D8);
  static const _outline = Color(0xFFFFE8A3);
  static const _muted = Color(0xFF6E776C);

  @override
  ConsumerState<ReminderSettingsScreen> createState() =>
      _ReminderSettingsScreenState();
}

class _ReminderSettingsScreenState
    extends ConsumerState<ReminderSettingsScreen> {
  bool _isLoading = true;
  bool _isSaving = false;
  bool _reservationEnabled = true;
  bool _eventEnabled = true;
  int _reservationLeadMinutes = 120;
  int _eventLeadMinutes = 1440;
  int _dashboardLimit = 4;

  static const _leadOptions = <int>[30, 60, 120, 180, 360];
  static const _eventLeadOptions = <int>[60, 180, 360, 720, 1440, 2880];
  static const _limitOptions = <int>[2, 3, 4, 5, 6];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _isLoading = true);
    try {
      final data = await ref
          .read(masterDataRepositoryProvider)
          .fetchReminderSettings();
      if (!mounted) {
        return;
      }
      setState(() {
        _reservationEnabled = data.reservationRemindersEnabled;
        _eventEnabled = data.eventRemindersEnabled;
        _reservationLeadMinutes = data.reservationReminderMinutesBefore;
        _eventLeadMinutes = data.eventReminderMinutesBefore;
        _dashboardLimit = data.dashboardReminderLimit;
      });
    } catch (error) {
      if (mounted) {
        AppToast.error(context, 'Pengaturan reminder belum dapat dimuat.');
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _save() async {
    setState(() => _isSaving = true);
    try {
      final data = await ref
          .read(masterDataRepositoryProvider)
          .updateReminderSettings(
            reservationRemindersEnabled: _reservationEnabled,
            reservationReminderMinutesBefore: _reservationLeadMinutes,
            eventRemindersEnabled: _eventEnabled,
            eventReminderMinutesBefore: _eventLeadMinutes,
            dashboardReminderLimit: _dashboardLimit,
          );
      if (!mounted) {
        return;
      }
      setState(() {
        _reservationEnabled = data.reservationRemindersEnabled;
        _eventEnabled = data.eventRemindersEnabled;
        _reservationLeadMinutes = data.reservationReminderMinutesBefore;
        _eventLeadMinutes = data.eventReminderMinutesBefore;
        _dashboardLimit = data.dashboardReminderLimit;
      });
      AppToast.success(context, 'Pengaturan reminder berhasil disimpan.');
    } catch (error) {
      if (mounted) {
        AppToast.error(context, 'Pengaturan reminder gagal disimpan.');
      }
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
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
          title: const Text('Reminder Operasional'),
        ),
        body: RefreshIndicator(
          onRefresh: _load,
          child: ListView(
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
                      colors: [
                        ReminderSettingsScreen._brandGreen,
                        ReminderSettingsScreen._brandDeepGreen,
                      ],
                    ),
                    borderRadius: BorderRadius.circular(28),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Pengingat reservasi dan event',
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Atur kapan pengingat tampil di dashboard agar reservasi mendekat dan transaksi event aktif tidak terlewat.',
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: ReminderSettingsScreen._brandCream.withValues(
                            alpha: 0.95,
                          ),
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
                child: _isLoading
                    ? const Padding(
                        padding: EdgeInsets.only(top: 40),
                        child: Center(child: CircularProgressIndicator()),
                      )
                    : Column(
                        children: [
                          _SettingsCard(
                            title: 'Ringkasan Pengaturan',
                            subtitle:
                                'Gunakan ringkasan ini untuk memastikan ritme pengingat sudah sesuai operasional restoran.',
                            child: Wrap(
                              spacing: 10,
                              runSpacing: 10,
                              children: [
                                _SummaryBadge(
                                  label: 'Reservasi',
                                  value: _reservationEnabled
                                      ? 'Aktif • ${_leadLabel(_reservationLeadMinutes)}'
                                      : 'Nonaktif',
                                ),
                                _SummaryBadge(
                                  label: 'Event',
                                  value: _eventEnabled
                                      ? 'Aktif • ${_leadLabel(_eventLeadMinutes)}'
                                      : 'Nonaktif',
                                ),
                                _SummaryBadge(
                                  label: 'Dashboard',
                                  value: 'Maksimal $_dashboardLimit item',
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 18),
                          _SettingsCard(
                            title: 'Reminder Reservasi',
                            subtitle:
                                'Munculkan pengingat sebelum waktu reservasi tiba pada dashboard owner dan kasir.',
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                SwitchListTile.adaptive(
                                  value: _reservationEnabled,
                                  activeThumbColor:
                                      ReminderSettingsScreen._brandGreen,
                                  activeTrackColor: ReminderSettingsScreen
                                      ._brandGreen
                                      .withValues(alpha: 0.35),
                                  contentPadding: EdgeInsets.zero,
                                  title: const Text(
                                    'Aktifkan reminder reservasi',
                                  ),
                                  subtitle: const Text(
                                    'Reservasi mendekat akan muncul di dashboard.',
                                  ),
                                  onChanged: (value) {
                                    setState(() => _reservationEnabled = value);
                                  },
                                ),
                                const SizedBox(height: 8),
                                _OptionWrap(
                                  title: 'Waktu pengingat',
                                  options: _leadOptions
                                      .map(
                                        (minutes) => _ChoiceItem(
                                          value: minutes,
                                          label: _leadLabel(minutes),
                                        ),
                                      )
                                      .toList(),
                                  selectedValue: _reservationLeadMinutes,
                                  onSelected: _reservationEnabled
                                      ? (value) {
                                          setState(
                                            () =>
                                                _reservationLeadMinutes = value,
                                          );
                                        }
                                      : null,
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 18),
                          _SettingsCard(
                            title: 'Reminder Event',
                            subtitle:
                                'Gunakan untuk menyorot transaksi Katering/Event yang masih aktif agar tetap terpantau.',
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                SwitchListTile.adaptive(
                                  value: _eventEnabled,
                                  activeThumbColor:
                                      ReminderSettingsScreen._brandGreen,
                                  activeTrackColor: ReminderSettingsScreen
                                      ._brandGreen
                                      .withValues(alpha: 0.35),
                                  contentPadding: EdgeInsets.zero,
                                  title: const Text('Aktifkan reminder event'),
                                  subtitle: const Text(
                                    'Dashboard akan menampilkan transaksi event aktif.',
                                  ),
                                  onChanged: (value) {
                                    setState(() => _eventEnabled = value);
                                  },
                                ),
                                const SizedBox(height: 8),
                                Container(
                                  width: double.infinity,
                                  padding: const EdgeInsets.all(14),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFFFFCF1),
                                    borderRadius: BorderRadius.circular(18),
                                    border: Border.all(
                                      color: ReminderSettingsScreen._outline,
                                    ),
                                  ),
                                  child: Text(
                                    'Reminder event akan memakai tanggal dan jam acara yang diisi saat membuka pesanan katering/event.',
                                    style: Theme.of(context).textTheme.bodySmall
                                        ?.copyWith(
                                          color: ReminderSettingsScreen._muted,
                                          height: 1.45,
                                        ),
                                  ),
                                ),
                                const SizedBox(height: 14),
                                _OptionWrap(
                                  title: 'Waktu pengingat event',
                                  options: _eventLeadOptions
                                      .map(
                                        (minutes) => _ChoiceItem(
                                          value: minutes,
                                          label: _leadLabel(minutes),
                                        ),
                                      )
                                      .toList(),
                                  selectedValue: _eventLeadMinutes,
                                  onSelected: _eventEnabled
                                      ? (value) {
                                          setState(
                                            () => _eventLeadMinutes = value,
                                          );
                                        }
                                      : null,
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 18),
                          _SettingsCard(
                            title: 'Tampilan Dashboard',
                            subtitle:
                                'Batasi jumlah pengingat yang tampil agar dashboard tetap ringkas.',
                            child: _OptionWrap(
                              title: 'Jumlah item reminder',
                              options: _limitOptions
                                  .map(
                                    (limit) => _ChoiceItem(
                                      value: limit,
                                      label: '$limit item',
                                    ),
                                  )
                                  .toList(),
                              selectedValue: _dashboardLimit,
                              onSelected: (value) {
                                setState(() => _dashboardLimit = value);
                              },
                            ),
                          ),
                          const SizedBox(height: 18),
                          SizedBox(
                            width: double.infinity,
                            child: FilledButton.icon(
                              onPressed: _isSaving ? null : _save,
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
                                _isSaving
                                    ? 'Menyimpan pengaturan...'
                                    : 'Simpan Pengaturan Reminder',
                              ),
                            ),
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

  static String _leadLabel(int minutes) {
    if (minutes % 1440 == 0) {
      final days = minutes ~/ 1440;
      return '$days hari sebelum';
    }

    if (minutes >= 60) {
      final hours = minutes ~/ 60;
      return '$hours jam sebelum';
    }

    return '$minutes menit sebelum';
  }
}

class _SettingsCard extends StatelessWidget {
  const _SettingsCard({
    required this.title,
    required this.subtitle,
    required this.child,
  });

  final String title;
  final String subtitle;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(ResponsiveContent.isDesktop(context) ? 24 : 20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: ReminderSettingsScreen._outline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              color: ReminderSettingsScreen._brandDeepGreen,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            subtitle,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: ReminderSettingsScreen._muted,
              height: 1.45,
            ),
          ),
          const SizedBox(height: 18),
          child,
        ],
      ),
    );
  }
}

class _SummaryBadge extends StatelessWidget {
  const _SummaryBadge({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: const Color(0xFFFFFCF1),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: ReminderSettingsScreen._outline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
              color: ReminderSettingsScreen._muted,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: Theme.of(context).textTheme.labelLarge?.copyWith(
              color: ReminderSettingsScreen._brandDeepGreen,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}

class _OptionWrap extends StatelessWidget {
  const _OptionWrap({
    required this.title,
    required this.options,
    required this.selectedValue,
    required this.onSelected,
  });

  final String title;
  final List<_ChoiceItem> options;
  final int selectedValue;
  final ValueChanged<int>? onSelected;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: Theme.of(context).textTheme.labelLarge?.copyWith(
            color: ReminderSettingsScreen._brandDeepGreen,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: options
              .map(
                (item) => ChoiceChip(
                  label: Text(item.label),
                  selected: item.value == selectedValue,
                  onSelected: onSelected == null
                      ? null
                      : (_) => onSelected!(item.value),
                ),
              )
              .toList(),
        ),
      ],
    );
  }
}

class _ChoiceItem {
  const _ChoiceItem({required this.value, required this.label});

  final int value;
  final String label;
}
