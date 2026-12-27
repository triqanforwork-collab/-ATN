import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:speaking_practice_prototype/admin/admin_people_pages.dart';
import 'package:speaking_practice_prototype/admin/admin_shell.dart';
import 'package:speaking_practice_prototype/admin/admin_widgets.dart';
import 'package:speaking_practice_prototype/admin/save_file.dart';

import 'fake_admin_server.dart';

// PB-42: đăng nhập quản trị và quản lý tình huống.
void main() {
  late FakeAdminServer server;

  setUpAll(loadAppFont);

  setUp(() {
    FlutterSecureStorage.setMockInitialValues({});
    server = FakeAdminServer();
  });

  Future<void> open(
    WidgetTester tester, {
    Size size = const Size(1440, 900),
  }) async {
    await openAdmin(tester, server, size: size);
    await signIn(tester);
    await openPage(tester, Icons.forum_outlined);
  }

  /// Bấm vào dòng của một tình huống để mở biểu mẫu sửa.
  Future<void> openEditor(WidgetTester tester, String title) =>
      tapText(tester, title);

  Future<void> menu(WidgetTester tester, String action) async {
    await tester.tap(find.byTooltip('Thao tác').first);
    await settle(tester);
    await tapText(tester, action);
  }

  testWidgets('Sai mật khẩu thì hiện câu của máy chủ, vẫn ở màn đăng nhập', (
    tester,
  ) async {
    await openAdmin(tester, server);
    expect(find.textContaining('Bản mẫu'), findsNothing);
    server.error = (401, 'login_failed', 'Email hoặc mật khẩu không đúng.');
    await signIn(tester);
    expect(find.text('Email hoặc mật khẩu không đúng.'), findsOneWidget);
    expect(find.byType(AdminShell), findsNothing);
    expect(find.textContaining('hết hạn'), findsNothing);
  });

  testWidgets(
    'Đăng nhập xong thì chân menu hiện tên thật, chỉ có trang đã nối',
    (tester) async {
      await open(tester);
      expect(server.sent('POST /admin/login').single, {
        'identifier': 'qt@example.com',
        'password': 'mat-khau',
      });
      expect(find.text('Quản Trị'), findsOneWidget);
      expect(find.text('qt@example.com'), findsOneWidget);
      expect(find.text('Tình huống'), findsWidgets);
      expect(find.text('Cấu hình mô hình'), findsNothing);
    },
  );

  testWidgets('Mở lại trang thì vào thẳng; đăng xuất rồi thì không', (
    tester,
  ) async {
    await open(tester);
    await tester.pumpWidget(const SizedBox());
    server = FakeAdminServer();
    await server.api.restore();
    await openAdmin(tester, server);
    expect(find.text('Quản Trị'), findsOneWidget);

    // Mất mạng vẫn đăng xuất được trên máy này.
    await tester.tap(find.byTooltip('Đăng xuất'));
    await settle(tester);
    server.error = (0, '', '');
    await tapText(tester, 'Đăng xuất');
    expect(find.byType(AdminLoginScreen), findsOneWidget);
    expect(server.sent('POST /auth/logout'), hasLength(1));
    final again = FakeAdminServer().api;
    await again.restore();
    expect(again.signedIn, isFalse);
  });

  testWidgets(
    'Hết phiên giữa hộp thoại: đóng hộp thoại, về đăng nhập kèm lý do',
    (tester) async {
      await open(tester);
      await openEditor(tester, 'Gọi món ở nhà hàng');
      expect(find.byType(Dialog), findsOneWidget);
      server.error = (401, 'unauthorized', 'Bạn cần đăng nhập.');
      await tapText(tester, 'Lưu');
      expect(find.byType(Dialog), findsNothing);
      expect(
        find.text('Phiên quản trị đã hết hạn, bạn đăng nhập lại nhé.'),
        findsOneWidget,
      );
      await signIn(tester);
      expect(find.byType(AdminShell), findsOneWidget);
    },
  );

  testWidgets('Gõ chữ, bấm chuột lâu mà không lưu thì phiên vẫn còn', (
    tester,
  ) async {
    await open(tester);
    await openEditor(tester, 'Gọi món ở nhà hàng');
    await tester.enterText(field('Tên tiếng Việt'), 'Tên mới');
    await tester.sendKeyEvent(LogicalKeyboardKey.keyA);
    expect(server.sent('GET /me'), isEmpty); // vừa gọi máy chủ xong

    void idle() => server.api.lastCall = DateTime.now().subtract(
      const Duration(minutes: 6),
    );
    idle();
    await tester.sendKeyEvent(LogicalKeyboardKey.keyA);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyA);
    expect(server.sent('GET /me'), hasLength(1));
    idle();
    await tester.tap(field('Tên tiếng Anh'));
    expect(server.sent('GET /me'), hasLength(2));
    // Mất mạng lúc này thì không làm phiền người đang gõ.
    idle();
    server.error = (0, '', '');
    await tester.sendKeyEvent(LogicalKeyboardKey.keyA);
    await settle(tester);
    expect(find.widgetWithText(Dialog, 'Tên mới'), findsOneWidget);
  });

  // Bộ nhớ trình duyệt hỏng thì báo Error, không phải Exception.
  testWidgets('Bộ nhớ trình duyệt hỏng vẫn mở được trang và đăng nhập được', (
    tester,
  ) async {
    FlutterSecureStorage.setMockInitialValues(const {'admin_session': '[]'});
    await server.api.restore();
    await openAdmin(tester, server);
    await signIn(tester);
    expect(find.byType(AdminShell), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Danh sách lỗi thì báo và thử lại được', (tester) async {
    await openAdmin(tester, server);
    server.answers.remove('GET /admin/scenarios'); // trả 204: dữ liệu lạ
    await signIn(tester);
    await tapText(tester, 'Tình huống');
    expect(find.text('Thử lại'), findsOneWidget);
    server.answers['GET /admin/scenarios'] = {
      'items': server.scenarios,
      'total': 15,
    };
    await tapText(tester, 'Thử lại');
    expect(find.text('Gọi món ở nhà hàng'), findsOneWidget);
  });

  testWidgets('Danh sách: đếm, tìm theo tên hai thứ tiếng', (tester) async {
    server.scenarios[2]['status'] = 'hidden';
    await open(tester);
    expect(find.text('15 tình huống, 1 đang ẩn'), findsOneWidget);
    expect(find.text('Đang ẩn'), findsOneWidget);
    for (final query in ['nhà hàng', 'restaurant']) {
      await tester.enterText(find.byType(TextField).first, query);
      await settle(tester);
      expect(find.text('Gọi món ở nhà hàng'), findsOneWidget);
      expect(find.byTooltip('Thao tác').evaluate().length, lessThan(5));
    }
    await tester.enterText(find.byType(TextField).first, 'không có gì');
    await settle(tester);
    expect(find.text('Không có tình huống phù hợp'), findsOneWidget);
  });

  testWidgets('Thiếu trường, dưới 2 mốc thì không gửi', (tester) async {
    await open(tester);
    await tapText(tester, 'Thêm tình huống');
    await tester.enterText(field('Các mốc hội thoại'), 'Chào hỏi\n  \n');
    await tester.enterText(field('Từ vựng mục tiêu'), ' , ');
    await tapText(tester, 'Lưu');
    // Tên hai thứ tiếng, mô tả, hai vai, câu mở đầu, từ vựng.
    expect(find.text('Không được để trống'), findsNWidgets(7));
    expect(find.text('Cần ít nhất 2 mốc'), findsOneWidget);
    expect(server.sent('POST /admin/scenarios'), isEmpty);
  });

  testWidgets('Thêm: gửi đủ trường, danh sách tải lại', (tester) async {
    await open(tester);
    await tapText(tester, 'Thêm tình huống');
    const typed = {
      'Tên tiếng Việt': 'Mua SIM',
      'Tên tiếng Anh': 'Buying a SIM card',
      'Mô tả cho người học': 'Mua SIM ở sân bay',
      'Vai AI': 'Shop assistant',
      'Vai người học': 'Traveller',
      'Câu mở đầu của AI (tiếng Anh)': 'Hi! Need a SIM?',
      'Các mốc hội thoại': 'Chào hỏi\n\nHỏi giá\n',
      'Từ vựng mục tiêu': 'plan, data,',
      'Thông tin AI được dùng': 'A SIM costs 10 dollars.',
    };
    for (final MapEntry(:key, :value) in typed.entries) {
      await tester.enterText(field(key), value);
    }
    await tapText(tester, 'Mạo từ');
    final reads = server.sent('GET /admin/scenarios').length;
    await tapText(tester, 'Lưu');
    expect(server.sent('POST /admin/scenarios').single, {
      'title_vi': 'Mua SIM',
      'title_en': 'Buying a SIM card',
      'level': 'A2',
      'goal': 'travel',
      'description_vi': 'Mua SIM ở sân bay',
      'ai_role': 'Shop assistant',
      'user_role': 'Traveller',
      'opening_line': 'Hi! Need a SIM?',
      'target_vocab': ['plan', 'data'],
      'milestones': ['Chào hỏi', 'Hỏi giá'],
      'common_error_types': ['article'],
      'ai_facts': 'A SIM costs 10 dollars.',
    });
    expect(find.byType(Dialog), findsNothing);
    expect(find.text('Đã thêm tình huống'), findsOneWidget);
    expect(server.sent('GET /admin/scenarios'), hasLength(reads + 1));
  });

  testWidgets('Sửa: giữ thông tin AI; lưu bị lỗi thì không mất chữ đã nhập', (
    tester,
  ) async {
    final facts = server.scenarios.firstWhere(
      (s) => s['id'] == 'restaurant_order',
    )['ai_facts'];
    expect(facts, isNotEmpty);
    await open(tester);
    await openEditor(tester, 'Gọi món ở nhà hàng');
    await tester.enterText(field('Tên tiếng Việt'), 'Tên mới');
    server.error = (503, 'db_unavailable', 'Máy chủ chưa kết nối được.');
    await tapText(tester, 'Lưu');
    expect(find.text('Máy chủ chưa kết nối được.'), findsOneWidget);
    expect(find.widgetWithText(Dialog, 'Tên mới'), findsOneWidget);

    await tapText(tester, 'Lưu');
    expect(find.byType(Dialog), findsNothing);
    final body = server.sent('PUT /admin/scenarios/restaurant_order').last;
    expect(body['title_vi'], 'Tên mới');
    expect(body['ai_facts'], facts);
  });

  // Hộp thoại đã đóng còn mờ dần thêm một lúc; đóng lần nữa là mất cả trang.
  testWidgets('Máy chủ chậm, bấm Lưu rồi bấm Hủy: vẫn lưu, vẫn còn trang', (
    tester,
  ) async {
    await open(tester);
    await openEditor(tester, 'Gọi món ở nhà hàng');
    final reads = server.sent('GET /admin/scenarios').length;
    server.delay = const Duration(milliseconds: 200);
    await tester.tap(find.text('Lưu'));
    await tester.pump(const Duration(milliseconds: 120));
    await tester.tap(find.text('Hủy'));
    await settle(tester);
    expect(find.byType(AdminShell), findsOneWidget);
    expect(find.byType(Dialog), findsNothing);
    expect(find.text('Đã lưu thay đổi'), findsOneWidget);
    expect(server.sent('GET /admin/scenarios'), hasLength(reads + 1));
  });

  testWidgets('Ẩn thì gửi ngay; xóa phải xác nhận', (tester) async {
    await open(tester);
    final first = server.scenarios.first['id'];
    final path = 'PATCH /admin/scenarios/$first/status';
    await menu(tester, 'Ẩn khỏi ứng dụng');
    expect(server.sent(path), [
      {'status': 'hidden'},
    ]);
    await menu(tester, 'Xóa');
    await tapText(tester, 'Hủy');
    expect(server.sent(path), hasLength(1));
    await menu(tester, 'Xóa');
    await tapText(tester, 'Xóa');
    expect(server.sent(path).last, {'status': 'deleted'});
  });

  testWidgets('Cửa sổ 1024 điểm ảnh không tràn khung', (tester) async {
    await open(tester, size: const Size(1024, 720));
    await openEditor(tester, 'Gọi món ở nhà hàng');
    await tapText(tester, 'Hủy');
    for (final icon in [
      Icons.dashboard_outlined,
      Icons.group_outlined,
      Icons.record_voice_over_outlined,
      Icons.insights_outlined,
      Icons.description_outlined,
    ]) {
      await openPage(tester, icon);
    }
    expect(tester.takeException(), isNull);
  });

  // NFR: web quản trị dùng được từ cửa sổ rộng 1024 điểm ảnh.
  for (final width in [1280.0, 1024.0]) {
    testWidgets('Cửa sổ ${width.toInt()}: bảng có nút thao tác khỏi cuộn '
        'ngang', (tester) async {
      await open(tester, size: Size(width, 800));
      for (final icon in [
        Icons.forum_outlined,
        Icons.group_outlined,
        Icons.record_voice_over_outlined,
      ]) {
        await openPage(tester, icon);
        final table = tester.widget<Scrollbar>(
          find.descendant(
            of: find.byType(AdminTable),
            matching: find.byType(Scrollbar),
          ),
        );
        expect(
          table.controller!.position.maxScrollExtent,
          lessThan(0.5),
          reason: '$icon',
        );
      }
    });
  }

  // PB-44: tổng quan, trang đầu tiên sau khi đăng nhập.
  group('Tổng quan', () {
    testWidgets('Hiện số thật, tỉ lệ cộng đúng 100%', (tester) async {
      await openAdmin(tester, server);
      await signIn(tester);
      for (final text in [
        '1.032',
        '1.030 đang hoạt động',
        '41',
        '15 phiên trong 7 ngày qua',
        '12',
        r'$0,0929',
        'Luyện tập · 63%',
        'Mô phỏng thực tế · 37%',
        'Mạo từ',
        'Giới từ',
        '14/12',
        '27/12',
      ]) {
        expect(find.text(text), findsOneWidget, reason: text);
      }
      expect(find.byTooltip('27/12: 14 phiên'), findsOneWidget);
      expect(find.byTooltip('26/12: 0 phiên'), findsOneWidget);
    });

    testWidgets('Chỉ một chế độ có phiên thì thanh tỉ lệ vẫn vẽ được', (
      tester,
    ) async {
      server.overview['modes'] = {'practice': 3, 'simulation': 0};
      await openAdmin(tester, server);
      await signIn(tester);
      expect(find.text('Luyện tập · 100%'), findsOneWidget);
      expect(find.text('Mô phỏng thực tế · 0%'), findsOneWidget);
    });

    // PB-47
    testWidgets('Phiên cần xem lại: bấm vào mở đúng phiên, quay lại được', (
      tester,
    ) async {
      await openAdmin(tester, server);
      await signIn(tester);
      expect(find.text('2 lượt bị đánh dấu'), findsOneWidget);
      await tapText(tester, 'Người học 30 · Gọi món ở nhà hàng');
      expect(find.text('Phiên 30'), findsOneWidget);
      expect(server.sent('GET /admin/sessions/30'), hasLength(1));
      await tester.tap(find.byTooltip('Quay lại'));
      await settle(tester);
      expect(find.text('Cần xem lại'), findsOneWidget);
    });

    testWidgets('Chưa có dữ liệu thì trang vẫn vẽ được', (tester) async {
      server.overview.addAll({
        'users': {'total': 0, 'active': 0},
        'sessions': {'total': 0, 'last_7_days': 0},
        'ai_cost_usd': 0,
        'sessions_by_day': [
          for (var i = 14; i < 28; i++) {'date': '2026-12-$i', 'count': 0},
        ],
        'modes': {'practice': 0, 'simulation': 0},
        'errors': <Object>[],
        'flagged': <Object>[],
      });
      await openAdmin(tester, server, size: const Size(1024, 768));
      await signIn(tester);
      expect(find.text('Chưa có phiên luyện nào.'), findsOneWidget);
      expect(find.text('Chưa ghi nhận lỗi nào.'), findsOneWidget);
      expect(
        find.text('Chưa có góp ý nào bị đánh dấu là sai.'),
        findsOneWidget,
      );
      expect(find.byTooltip('27/12: 0 phiên'), findsOneWidget);
    });
  });

  // PB-43: quản lý người dùng.
  group('Người dùng', () {
    Future<void> openUsers(WidgetTester tester) async {
      await open(tester);
      await tapText(tester, 'Người dùng');
    }

    testWidgets('Hiện 20 người mỗi trang, sang trang thì gọi trang sau', (
      tester,
    ) async {
      await openUsers(tester);
      expect(find.text('45 kết quả'), findsOneWidget);
      expect(find.text('1–20 trong 45'), findsOneWidget);
      expect(find.text('Người học 20'), findsOneWidget);
      expect(find.text('Người học 21'), findsNothing);
      expect(find.text('Đã khóa'), findsOneWidget);
      expect(find.text('Chưa khảo sát'), findsOneWidget);

      await tester.ensureVisible(find.byTooltip('Trang sau'));
      await tester.tap(find.byTooltip('Trang sau'));
      await settle(tester);
      expect(server.sent('GET /admin/users').last['page'], '2');
      expect(find.text('Người học 21'), findsOneWidget);
    });

    testWidgets('Gõ tìm chỉ gọi một lần; đổi bộ lọc thì về trang 1', (
      tester,
    ) async {
      await openUsers(tester);
      await tester.ensureVisible(find.byTooltip('Trang sau'));
      await tester.tap(find.byTooltip('Trang sau'));
      await settle(tester);
      final before = server.sent('GET /admin/users').length;
      final search = find.byType(TextField).first;
      for (final text in ['n', 'ng', 'ngu']) {
        await tester.enterText(search, text);
        await tester.pump(const Duration(milliseconds: 100));
      }
      await settle(tester);
      final sent = server.sent('GET /admin/users');
      expect(sent.length, before + 1);
      expect((sent.last['q'], sent.last['page']), ('ngu', '1'));

      await choose(tester, 'Trình độ', 'B2');
      await choose(tester, 'Trạng thái', 'Đã khóa');
      final last = server.sent('GET /admin/users').last;
      expect(
        (last['q'], last['level'], last['status']),
        ('ngu', 'B2', 'locked'),
      );
    });

    testWidgets('Không có ai khớp thì gợi ý bỏ bớt bộ lọc', (tester) async {
      server.answers['GET /admin/users'] = {'items': [], 'total': 0};
      await openUsers(tester);
      expect(find.text('Không tìm thấy người dùng'), findsOneWidget);
      expect(find.text('Thử bỏ bớt bộ lọc.'), findsOneWidget);
      expect(find.byTooltip('Trang sau'), findsNothing);
    });

    testWidgets('Khóa và mở khóa phải xác nhận', (tester) async {
      await openUsers(tester);
      await tester.tap(find.byTooltip('Khóa').first);
      await settle(tester);
      expect(server.sent('PATCH /admin/users/1'), isEmpty);
      await tapText(tester, 'Khóa');
      expect(server.sent('PATCH /admin/users/1').single, {'is_locked': true});

      await tester.tap(find.byTooltip('Mở khóa'));
      await settle(tester);
      await tapText(tester, 'Mở khóa');
      expect(server.sent('PATCH /admin/users/2').single, {'is_locked': false});
    });

    testWidgets('Xóa phải xác nhận; máy chủ báo lỗi thì hiện đúng câu đó', (
      tester,
    ) async {
      await openUsers(tester);
      await tester.tap(find.byTooltip('Xóa tài khoản').first);
      await settle(tester);
      expect(find.textContaining('Không khôi phục được'), findsOneWidget);
      await tapText(tester, 'Hủy');
      expect(server.sent('DELETE /admin/users/1'), isEmpty);

      await tester.tap(find.byTooltip('Xóa tài khoản').first);
      await settle(tester);
      server.error = (500, 'delete_failed', 'Chưa xóa được bản ghi âm.');
      await tapText(tester, 'Xóa vĩnh viễn');
      expect(find.text('Chưa xóa được bản ghi âm.'), findsOneWidget);
      expect(server.sent('DELETE /admin/users/1'), hasLength(1));
    });

    testWidgets('Xóa hết người ở trang cuối thì lùi về trang còn người', (
      tester,
    ) async {
      server.users.removeRange(21, 45);
      await openUsers(tester);
      await tester.ensureVisible(find.byTooltip('Trang sau'));
      await tester.tap(find.byTooltip('Trang sau'));
      await settle(tester);
      expect(find.text('21–21 trong 21'), findsOneWidget);
      server.users.removeLast();
      await tester.tap(find.byTooltip('Xóa tài khoản'));
      await settle(tester);
      await tapText(tester, 'Xóa vĩnh viễn');
      expect(find.text('Người học 20'), findsOneWidget);
    });
  });

  // PB-45: xem lại phiên luyện.
  group('Phiên luyện', () {
    Future<void> openSessions(WidgetTester tester) async {
      await open(tester);
      await openPage(tester, Icons.record_voice_over_outlined);
    }

    testWidgets('Danh sách: điểm trống hiện gạch, mô hình lạ hiện nguyên mã', (
      tester,
    ) async {
      await openSessions(tester);
      expect(find.text('1–20 trong 30'), findsOneWidget);
      expect(find.text('Người học 30'), findsOneWidget);
      expect(find.text('75'), findsNWidgets(19));
      expect(find.text('Gemini 3.5 Flash-Lite, mo-hinh-la'), findsOneWidget);
    });

    testWidgets('Lọc theo chế độ và theo lượt bị đánh dấu', (tester) async {
      await openSessions(tester);
      await tapText(tester, 'Mô phỏng thực tế');
      expect(server.sent('GET /admin/sessions').last['mode'], 'simulation');
      await tapText(tester, 'Có lượt bị đánh dấu');
      final last = server.sent('GET /admin/sessions').last;
      expect((last['mode'], last['flagged']), ('simulation', 'true'));
      expect(find.text('1 lượt'), findsOneWidget);
    });

    testWidgets('Chi tiết: lượt đã chấm đủ 4 tiêu chí, lượt chưa chấm nói rõ', (
      tester,
    ) async {
      await openSessions(tester);
      await tapText(tester, 'Người học 30');
      expect(find.text('Phiên 30'), findsOneWidget);
      expect(find.text('I go to airport yesterday.'), findsOneWidget);
      for (final text in [
        'Ngữ pháp: 1 lỗi',
        'Ngữ cảnh: Phù hợp một phần',
        'Từ mục tiêu: order',
        'Trôi chảy: câu quá ngắn để đo',
        'go → went (Thì động từ)',
        'Chưa chấm được',
      ]) {
        expect(find.text(text), findsOneWidget, reason: text);
      }
      expect(find.textContaining('Ngữ pháp:'), findsOneWidget);

      await tapText(tester, 'Kết quả phân tích thô (JSON)');
      final raw = tester.widget<SelectableText>(find.byType(SelectableText));
      expect(raw.data, contains('\n  "grammar": {\n    "corrected"'));

      await tester.tap(find.byTooltip('Quay lại'));
      await settle(tester);
      expect(find.text('1–20 trong 30'), findsOneWidget);
    });

    // PB-47: đánh dấu góp ý sai.
    testWidgets('Đánh dấu góp ý sai kèm ghi chú; lượt chưa chấm không có nút', (
      tester,
    ) async {
      await openSessions(tester);
      await tapText(tester, 'Người học 30');
      expect(find.text('Đánh dấu góp ý sai'), findsOneWidget);
      await tapText(tester, 'Đánh dấu góp ý sai');
      await tester.enterText(find.byType(TextField), 'bắt lỗi câu đúng');
      // Hỏng thì hộp thoại còn nguyên, không mất ghi chú vừa gõ.
      server.error = (0, '', '');
      await tapText(tester, 'Đánh dấu');
      expect(find.text('bắt lỗi câu đúng'), findsOneWidget);
      server.turns.first['flag'] = {
        'note': 'bắt lỗi câu đúng',
        'by': 'Quản Trị',
        'at': '2026-12-27T05:00:00+00:00',
      };
      await tapText(tester, 'Đánh dấu');
      expect(server.sent('PUT /admin/turns/71/flag').last, {
        'note': 'bắt lỗi câu đúng',
      });
      expect(find.byType(AlertDialog), findsNothing);
      expect(
        find.textContaining(RegExp('^Quản Trị đánh dấu.*bắt lỗi câu đúng')),
        findsOneWidget,
      );
    });

    testWidgets('Bấm đúp nút Đánh dấu: chỉ gửi một lần, vẫn còn trang', (
      tester,
    ) async {
      await openSessions(tester);
      await tapText(tester, 'Người học 30');
      await tapText(tester, 'Đánh dấu góp ý sai');
      server.delay = const Duration(milliseconds: 200);
      final button = find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(FilledButton),
      );
      await tester.tap(button);
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tap(button);
      await settle(tester);
      expect(server.sent('PUT /admin/turns/71/flag'), hasLength(1));
      expect(find.byType(AdminShell), findsOneWidget);
      expect(find.byType(AlertDialog), findsNothing);
    });

    testWidgets('Bỏ đánh dấu; người đánh dấu đã bị xóa vẫn hiện được', (
      tester,
    ) async {
      server.turns.first['flag'] = {
        'note': null,
        'by': null,
        'at': '2026-12-27T05:00:00+00:00',
      };
      await openSessions(tester);
      await tapText(tester, 'Người học 30');
      expect(
        find.textContaining(RegExp('^Quản trị viên đánh dấu')),
        findsOneWidget,
      );
      server.turns.first['flag'] = null;
      await tapText(tester, 'Bỏ đánh dấu');
      expect(server.sent('DELETE /admin/turns/71/flag'), hasLength(1));
      expect(find.text('Đánh dấu góp ý sai'), findsOneWidget);
    });

    testWidgets('Phiên vừa bị xóa thì báo lỗi, vẫn quay lại được', (
      tester,
    ) async {
      await openSessions(tester);
      server.error = (404, 'not_found', 'Không tìm thấy phiên luyện này.');
      await tapText(tester, 'Người học 30');
      expect(find.text('Không tìm thấy phiên luyện này.'), findsOneWidget);
      await tester.tap(find.byTooltip('Quay lại'));
      await settle(tester);
      expect(find.text('Người học 30'), findsOneWidget);
    });
  });

  // PB-45: theo dõi AI và xuất CSV.
  group('Theo dõi AI', () {
    Future<void> openMonitor(WidgetTester tester) async {
      await open(tester);
      await openPage(tester, Icons.insights_outlined);
    }

    testWidgets('Số liệu từng mô hình, cảnh báo và chi phí trống', (
      tester,
    ) async {
      await openMonitor(tester);
      expect(find.text('Mô hình chính'), findsOneWidget);
      expect(find.text('1,0%'), findsOneWidget);
      expect(find.text('Tỉ lệ lỗi từ 1% trở lên'), findsOneWidget);
      expect(find.text(r'$1,20'), findsNWidgets(2)); // thẻ và bảng
      expect(find.text('mo-hinh-la'), findsNWidgets(2));
      expect(find.text('–'), findsNWidgets(2)); // thiếu một loại lời gọi
    });

    testWidgets('Kết quả lời gọi ghi bằng chữ kèm lần thử', (tester) async {
      await openMonitor(tester);
      for (final text in [
        'Thành công (lần 2)',
        'Hết thời gian',
        'JSON không hợp lệ',
        'Lỗi',
      ]) {
        expect(find.widgetWithText(StatusBadge, text), findsOneWidget);
      }
      expect(find.text('1–20 trong 25'), findsOneWidget);
      await tester.ensureVisible(find.byTooltip('Trang sau'));
      await tester.tap(find.byTooltip('Trang sau'));
      await settle(tester);
      expect(server.sent('GET /admin/llm/calls').last['page'], '2');
      expect(server.sent('GET /admin/llm/stats'), hasLength(1));
    });

    testWidgets('Xuất CSV lưu đúng nội dung máy chủ trả', (tester) async {
      savedFiles.clear();
      await openMonitor(tester);
      await tapText(tester, 'Xuất CSV');
      final MapEntry(:key, :value) = savedFiles.entries.single;
      expect(key, matches(r'^llm_calls_\d{4}-\d{2}-\d{2}\.csv$'));
      expect(utf8.decode(value), FakeAdminServer.csv);

      server.error = (0, '', '');
      await tapText(tester, 'Xuất CSV');
      expect(find.byType(SnackBar), findsOneWidget);
      expect(savedFiles, hasLength(1));
    });

    testWidgets('Chưa có lời gọi nào thì nói rõ', (tester) async {
      server.stats.clear();
      server.calls30Days.clear();
      await openMonitor(tester);
      expect(
        find.text('Chưa có lời gọi AI nào trong 30 ngày qua.'),
        findsOneWidget,
      );
    });
  });

  // PB-47: prompt theo phiên bản.
  group('Prompt', () {
    Finder editor(String text) => find.widgetWithText(TextField, text);

    Future<void> openPrompts(WidgetTester tester) async {
      await open(tester);
      await openPage(tester, Icons.description_outlined);
    }

    testWidgets('Mở sẵn bản đang dùng, đổi được loại và phiên bản', (
      tester,
    ) async {
      await openPrompts(tester);
      expect(editor('Nội dung roleplay 2'), findsOneWidget);
      expect(find.text('Đặt làm bản đang dùng'), findsNothing);
      await tapText(tester, 'v1');
      expect(editor('Nội dung roleplay 1'), findsOneWidget);
      expect(find.text('Đặt làm bản đang dùng'), findsOneWidget);
      expect(find.textContaining('Ba ví dụ mẫu'), findsNothing);
      await tapText(tester, 'Phân tích');
      expect(editor('Nội dung analysis 1'), findsOneWidget);
      expect(find.textContaining('Ba ví dụ mẫu'), findsOneWidget);
    });

    testWidgets('Prompt hỏng: lỗi nằm dưới ô sửa, chữ còn nguyên; sửa xong '
        'lưu thành phiên bản mới', (tester) async {
      await openPrompts(tester);
      await tester.enterText(editor('Nội dung roleplay 2'), 'Xin chào {abc}');
      server.error = (422, 'invalid_prompt', 'Biến không dùng được: {abc}.');
      await tapText(tester, 'Lưu thành phiên bản mới');
      expect(find.text('Biến không dùng được: {abc}.'), findsOneWidget);
      expect(editor('Xin chào {abc}'), findsOneWidget);

      await tester.enterText(editor('Xin chào {abc}'), 'Xin chào');
      await tester.enterText(find.byType(TextField).last, 'Bỏ biến lạ');
      final saved = FakeAdminServer.prompt(14, 'roleplay', 3)
        ..['content'] = 'Xin chào';
      server.answers['POST /admin/prompts'] = saved;
      server.prompts.insert(1, saved);
      await tapText(tester, 'Lưu thành phiên bản mới');
      expect(server.sent('POST /admin/prompts').last, {
        'kind': 'roleplay',
        'content': 'Xin chào',
        'note': 'Bỏ biến lạ',
      });
      expect(find.text('Biến không dùng được: {abc}.'), findsNothing);
      expect(find.text('Prompt nhập vai – v3'), findsOneWidget);
      expect(find.text('Đặt làm bản đang dùng'), findsOneWidget);
      expect(find.text('Bỏ biến lạ'), findsNothing); // ô ghi chú đã trống
    });

    testWidgets('Đổi bản đang dùng phải xác nhận', (tester) async {
      await openPrompts(tester);
      await tapText(tester, 'v1');
      await tapText(tester, 'Đặt làm bản đang dùng');
      await tapText(tester, 'Hủy');
      expect(server.sent('PUT /admin/prompts/11/active'), isEmpty);
      await tapText(tester, 'Đặt làm bản đang dùng');
      server.prompts[1]['is_active'] = false;
      server.prompts[2]['is_active'] = true;
      await tapText(tester, 'Dùng phiên bản này');
      expect(server.sent('PUT /admin/prompts/11/active'), hasLength(1));
      expect(find.text('Prompt nhập vai – v1'), findsOneWidget);
      expect(find.text('Đặt làm bản đang dùng'), findsNothing);
    });

    testWidgets('Đang sửa dở mà mở phiên bản khác thì hỏi trước', (
      tester,
    ) async {
      await openPrompts(tester);
      await tester.enterText(editor('Nội dung roleplay 2'), 'Đang sửa dở');
      await tapText(tester, 'v1');
      await tapText(tester, 'Hủy');
      expect(editor('Đang sửa dở'), findsOneWidget);
      await tapText(tester, 'v1');
      await tapText(tester, 'Bỏ phần đang sửa');
      expect(editor('Nội dung roleplay 1'), findsOneWidget);
    });

    testWidgets('Đang sửa dở mà mở trang khác thì hỏi trước', (tester) async {
      await openPrompts(tester);
      await tester.enterText(editor('Nội dung roleplay 2'), 'Đang sửa dở');
      await openPage(tester, Icons.group_outlined);
      await tapText(tester, 'Hủy');
      expect(editor('Đang sửa dở'), findsOneWidget);
      await openPage(tester, Icons.group_outlined);
      await tapText(tester, 'Bỏ phần đang sửa');
      expect(find.byType(UsersPage), findsOneWidget);
      // Đã bỏ rồi thì sang trang khác không hỏi nữa.
      await openPage(tester, Icons.forum_outlined);
      expect(find.byType(AlertDialog), findsNothing);
    });
  });
}
