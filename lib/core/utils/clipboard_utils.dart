import 'package:flutter/services.dart';

class ClipboardUtils {
  const ClipboardUtils._();

  static Future<void> copy(String value) {
    return Clipboard.setData(ClipboardData(text: value));
  }
}
