import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

class SwipeBackWrapper extends StatefulWidget {
  const SwipeBackWrapper({
    required this.child,
    super.key,
    this.fallbackRoute,
    this.minimumVelocity = 300,
    this.minimumDistance = 72,
    this.edgeWidth = 28,
  });

  final Widget child;
  final String? fallbackRoute;
  final double minimumVelocity;
  final double minimumDistance;
  final double edgeWidth;

  @override
  State<SwipeBackWrapper> createState() => _SwipeBackWrapperState();
}

class _SwipeBackWrapperState extends State<SwipeBackWrapper> {
  double _dragOffset = 0;
  bool _trackingBackGesture = false;
  bool _startedFromLeftEdge = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onHorizontalDragStart: (details) {
        _dragOffset = 0;
        _trackingBackGesture = false;
        _startedFromLeftEdge = false;

        final width = MediaQuery.sizeOf(context).width;
        final dx = details.localPosition.dx;
        final fromLeftEdge = dx <= widget.edgeWidth;
        final fromRightEdge = dx >= (width - widget.edgeWidth);

        _trackingBackGesture = fromLeftEdge || fromRightEdge;
        _startedFromLeftEdge = fromLeftEdge;
      },
      onHorizontalDragUpdate: (details) {
        if (!_trackingBackGesture) {
          return;
        }

        _dragOffset += details.primaryDelta ?? 0;
      },
      onHorizontalDragEnd: (details) {
        if (!_trackingBackGesture) {
          _resetGesture();
          return;
        }

        final velocity = details.primaryVelocity ?? 0;
        final movedTowardCenter = _startedFromLeftEdge ? _dragOffset > 0 : _dragOffset < 0;
        final fastTowardCenter =
            _startedFromLeftEdge ? velocity >= widget.minimumVelocity : velocity <= -widget.minimumVelocity;
        final farEnough = _dragOffset.abs() >= widget.minimumDistance;

        if (!(movedTowardCenter && (fastTowardCenter || farEnough))) {
          _resetGesture();
          return;
        }

        if (context.canPop()) {
          context.pop();
        } else if (widget.fallbackRoute != null &&
            widget.fallbackRoute!.trim().isNotEmpty) {
          context.go(widget.fallbackRoute!);
        }

        _resetGesture();
      },
      child: widget.child,
    );
  }

  void _resetGesture() {
    _dragOffset = 0;
    _trackingBackGesture = false;
    _startedFromLeftEdge = false;
  }
}
