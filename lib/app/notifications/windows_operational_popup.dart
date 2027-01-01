import 'dart:async';
import 'dart:collection';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:restopos_mobile/app/notifications/operational_notification_route.dart';
import 'package:restopos_mobile/app/session/access_profile.dart';
import 'package:restopos_mobile/app/session/session_controller.dart';
import 'package:restopos_mobile/features/notifications/data/notifications_repository.dart';

class WindowsOperationalPopup extends ConsumerStatefulWidget {
  const WindowsOperationalPopup({
    super.key,
    required this.child,
    required this.onNavigate,
  });

  final Widget child;
  final ValueChanged<String> onNavigate;

  @override
  ConsumerState<WindowsOperationalPopup> createState() =>
      _WindowsOperationalPopupState();
}

class _WindowsOperationalPopupState
    extends ConsumerState<WindowsOperationalPopup> {
  Timer? _pollTimer;
  Timer? _dismissTimer;
  final _queue = Queue<Map<String, dynamic>>();
  Map<String, dynamic>? _current;
  int? _cursor;
  int? _branch;
  int _generation = 0;
  bool _busy = false;
  ProviderSubscription<SessionState>? _subscription;

  @override
  void initState() {
    super.initState();
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.windows) return;
    _subscription = ref.listenManual(sessionControllerProvider, (
      previous,
      next,
    ) {
      final oldSession = previous?.session;
      final newSession = next.session;
      if (oldSession?.token != newSession?.token ||
          oldSession?.user.activeBranch?.id !=
              newSession?.user.activeBranch?.id) {
        _restart(newSession != null);
      }
    }, fireImmediately: true);
  }

  void _restart(bool authenticated) {
    _generation++;
    _pollTimer?.cancel();
    _dismissTimer?.cancel();
    _cursor = null;
    _branch = null;
    _queue.clear();
    if (_current != null && mounted) setState(() => _current = null);
    if (!authenticated) return;
    unawaited(_poll());
    _pollTimer = Timer.periodic(const Duration(seconds: 15), (_) => _poll());
  }

  Future<void> _poll() async {
    if (_busy ||
        !mounted ||
        !ref.read(sessionControllerProvider).isAuthenticated)
      return;
    final generation = _generation;
    _busy = true;
    try {
      final page = await ref
          .read(notificationsRepositoryProvider)
          .fetchOperationalEvents(afterId: _cursor);
      if (!mounted || generation != _generation) return;
      if (_branch != null && _branch != page.branchId) {
        _cursor = null;
      } else {
        _cursor = page.cursor;
        _queue.addAll(page.events);
      }
      _branch = page.branchId;
      _showNext();
    } catch (_) {
      // Retry at the next interval when the connection is available.
    } finally {
      _busy = false;
      if (mounted && generation != _generation) unawaited(_poll());
    }
  }

  void _showNext() {
    if (!mounted || _current != null || _queue.isEmpty) return;
    setState(() => _current = _queue.removeFirst());
    _dismissTimer?.cancel();
    _dismissTimer = Timer(const Duration(seconds: 10), _dismiss);
  }

  void _dismiss() {
    if (!mounted) return;
    _dismissTimer?.cancel();
    setState(() => _current = null);
    _showNext();
  }

  void _open() {
    final event = _current;
    if (event == null) return;
    final data = <String, dynamic>{
      ...?event['data'] as Map<String, dynamic>?,
      'channel': event['channel'],
    };
    final access = AppAccessProfile.fromSession(
      ref.read(sessionControllerProvider).session,
    );
    final route = operationalNotificationRoute(data, access);
    _dismiss();
    if (route != null) widget.onNavigate(route);
  }

  @override
  void dispose() {
    _subscription?.close();
    _pollTimer?.cancel();
    _dismissTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final event = _current;
    return Stack(
      children: [
        widget.child,
        if (event != null)
          Positioned(
            top: 16,
            right: 16,
            child: SafeArea(
              child: Material(
                elevation: 8,
                borderRadius: BorderRadius.circular(16),
                clipBehavior: Clip.antiAlias,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 380),
                  child: InkWell(
                    onTap: _open,
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.notifications_active_outlined),
                          const SizedBox(width: 12),
                          Flexible(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  event['title']?.toString() ?? 'Warung Babeh',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                Text(event['body']?.toString() ?? ''),
                              ],
                            ),
                          ),
                          IconButton(
                            onPressed: _dismiss,
                            icon: const Icon(Icons.close),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
