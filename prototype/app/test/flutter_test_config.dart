import 'dart:async';

import 'package:shared_preferences/shared_preferences.dart';

/// Chạy trước mọi file test: bộ nhớ máy giả, rỗng.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  SharedPreferences.setMockInitialValues({});
  await testMain();
}
