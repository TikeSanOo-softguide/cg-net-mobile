import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

/// Keeps the keyboard open while a form scrolls, and closes it when the
/// finger lifts on an empty spot without moving.
class FormKeyboardDismiss extends StatefulWidget {
  const FormKeyboardDismiss({super.key, required this.child});

  final Widget child;

  @override
  State<FormKeyboardDismiss> createState() => _FormKeyboardDismissState();
}

class _FormKeyboardDismissState extends State<FormKeyboardDismiss> {
  PointerDownEvent? _pointerDown;

  void _onPointerDown(EditableTextTapOutsideIntent intent) {
    final event = intent.pointerDownEvent;
    if (!_isMobile) {
      intent.focusNode.unfocus();
      return;
    }

    switch (event.kind) {
      case PointerDeviceKind.touch:
        if (kIsWeb) {
          intent.focusNode.unfocus();
        } else {
          _pointerDown = event;
        }
      case PointerDeviceKind.trackpad:
        _pointerDown = event;
      case PointerDeviceKind.mouse:
      case PointerDeviceKind.stylus:
      case PointerDeviceKind.invertedStylus:
      case PointerDeviceKind.unknown:
        intent.focusNode.unfocus();
    }
  }

  void _onPointerUp(EditableTextTapUpOutsideIntent intent) {
    final down = _pointerDown;
    final up = intent.pointerUpEvent;
    if (down == null || down.pointer != up.pointer) return;

    _pointerDown = null;
    final moved = (down.position - up.position).distance;
    final slop =
        MediaQuery.maybeOf(context)?.gestureSettings.touchSlop ?? kTouchSlop;
    if (moved <= slop) {
      intent.focusNode.unfocus();
    }
  }

  bool get _isMobile {
    return switch (defaultTargetPlatform) {
      TargetPlatform.android ||
      TargetPlatform.iOS ||
      TargetPlatform.fuchsia =>
        true,
      TargetPlatform.linux ||
      TargetPlatform.macOS ||
      TargetPlatform.windows =>
        false,
    };
  }

  @override
  Widget build(BuildContext context) {
    return Actions(
      actions: <Type, Action<Intent>>{
        EditableTextTapOutsideIntent:
            CallbackAction<EditableTextTapOutsideIntent>(
          onInvoke: _onPointerDown,
        ),
        EditableTextTapUpOutsideIntent:
            CallbackAction<EditableTextTapUpOutsideIntent>(
          onInvoke: _onPointerUp,
        ),
      },
      child: widget.child,
    );
  }
}
