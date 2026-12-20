import 'package:flutter/widgets.dart';

/// Where the widget at [context] is on screen. iPad needs it to anchor the
/// share sheet to the button that opened it.
Rect shareOriginOf(BuildContext context) {
  final box = context.findRenderObject()! as RenderBox;
  return box.localToGlobal(Offset.zero) & box.size;
}
