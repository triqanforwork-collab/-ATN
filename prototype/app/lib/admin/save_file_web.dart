import 'dart:js_interop';
import 'dart:typed_data';

import 'package:web/web.dart';

/// Cho trình duyệt tải [bytes] về máy thành tệp [name].
void saveFile(String name, List<int> bytes) {
  final url = URL.createObjectURL(Blob([Uint8List.fromList(bytes).toJS].toJS));
  HTMLAnchorElement()
    ..href = url
    ..download = name
    ..click();
  // Thu hồi ngay thì có trình duyệt chưa kịp đọc xong tệp.
  Future.delayed(const Duration(minutes: 1), () => URL.revokeObjectURL(url));
}
