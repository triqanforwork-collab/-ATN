import 'package:flutter/material.dart';

import '../core/theme/app_colors.dart';
import '../data/mock_repository.dart';

/// Đồng ý xử lý dữ liệu trước phiên luyện đầu tiên (PRAC-02, UR-05).
///
/// Trả về `true` khi người học tích ô và bấm "Đồng ý và bắt đầu".
class ConsentScreen extends StatefulWidget {
  final MockRepository repository;

  const ConsentScreen({super.key, required this.repository});

  @override
  State<ConsentScreen> createState() => _ConsentScreenState();
}

class _ConsentScreenState extends State<ConsentScreen> {
  bool _checked = false;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    Widget item(String text) => Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.check_circle,
            size: 20,
            color: AppColors.primaryGreen,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: textTheme.titleMedium?.copyWith(fontSize: 15),
            ),
          ),
        ],
      ),
    );

    return Scaffold(
      appBar: AppBar(),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          children: [
            const Icon(
              Icons.privacy_tip_outlined,
              size: 56,
              color: AppColors.primaryGreen,
            ),
            const SizedBox(height: 12),
            Text(
              'Trước khi bắt đầu luyện nói',
              textAlign: TextAlign.center,
              style: textTheme.headlineMedium?.copyWith(fontSize: 22),
            ),
            const SizedBox(height: 16),
            Text(
              'Để chấm và góp ý cho bạn, WeeSay cần xử lý:',
              style: textTheme.bodyMedium,
            ),
            const SizedBox(height: 10),
            item('Giọng nói và văn bản câu nói của bạn'),
            item('Lịch sử hội thoại và kết quả chấm'),
            const SizedBox(height: 8),
            Text(
              'Mục đích: nhận dạng giọng nói, chấm 4 tiêu chí và gợi ý bài '
              'luyện. Dữ liệu được gửi tới dịch vụ AI qua máy chủ của WeeSay.',
              style: textTheme.bodyMedium,
            ),
            const SizedBox(height: 8),
            Text(
              'Bạn có thể xóa tài khoản và toàn bộ dữ liệu bất cứ lúc nào '
              'trong Hồ sơ.',
              style: textTheme.bodyMedium,
            ),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: () => ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Chính sách dữ liệu sẽ có ở bản sau.'),
                  ),
                ),
                child: const Text('Xem chính sách dữ liệu đầy đủ ›'),
              ),
            ),
            CheckboxListTile(
              value: _checked,
              onChanged: (v) => setState(() => _checked = v ?? false),
              controlAffinity: ListTileControlAffinity.leading,
              contentPadding: EdgeInsets.zero,
              title: const Text('Tôi đã đọc và đồng ý'),
            ),
            const SizedBox(height: 8),
            FilledButton(
              onPressed: _checked
                  ? () {
                      widget.repository.consentGiven = true;
                      Navigator.pop(context, true);
                    }
                  : null,
              child: const Text('Đồng ý và bắt đầu'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Để sau'),
            ),
            Text(
              'Chưa đồng ý thì chưa luyện được, vì câu nói phải gửi tới '
              'dịch vụ AI.',
              textAlign: TextAlign.center,
              style: textTheme.bodyMedium?.copyWith(fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }
}
