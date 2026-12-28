import 'package:flutter/material.dart';

import '../core/theme/app_colors.dart';
import '../data/api.dart';
import '../data/mock_repository.dart';
import 'common_widgets.dart';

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
  bool _saving = false;

  Future<void> _agree() async {
    setState(() => _saving = true);
    try {
      await widget.repository.giveConsent();
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(e.message)));
      return;
    }
    if (mounted) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    // Đang ghi nhận đồng ý thì chưa cho rời màn: bấm "Để sau" lúc này thì máy
    // chủ vẫn lưu là đã đồng ý.
    return PopScope(canPop: !_saving, child: _screen(t));
  }

  Widget _screen(TextTheme t) {
    return Scaffold(
      appBar: AppBar(),
      // Nút ghim dưới đáy để luôn thấy, không phải cuộn.
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.fromLTRB(20, 8, 20, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            FilledButton(
              onPressed: _checked && !_saving ? _agree : null,
              child: const Text('Đồng ý và bắt đầu'),
            ),
            TextButton(
              onPressed: _saving ? null : () => Navigator.pop(context, false),
              child: const Text('Để sau'),
            ),
          ],
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        children: [
          const HeroCard(
            eyebrow: 'Trước khi luyện nói',
            title: 'Dữ liệu của bạn',
            body:
                'Để chấm và góp ý, WeeSay gửi câu nói tới dịch vụ AI qua máy '
                'chủ của WeeSay. Chưa đồng ý thì chưa luyện được.',
          ),
          const SectionGroup(
            title: 'WeeSay cần xử lý',
            children: [
              GroupTile(
                icon: Icons.mic_none,
                title: 'Giọng nói và văn bản câu nói',
                subtitle: 'Để nhận dạng giọng nói và chấm 4 tiêu chí',
              ),
              GroupTile(
                icon: Icons.history,
                title: 'Lịch sử hội thoại và kết quả chấm',
                subtitle: 'Để gợi ý bài luyện hợp với bạn',
              ),
            ],
          ),
          // Danh sách này phải khớp FR-ACC-01 trong SRS.
          const SectionGroup(
            title: 'Dịch vụ nhận dữ liệu',
            children: [
              GroupTile(
                icon: Icons.graphic_eq,
                title: 'Groq',
                subtitle: 'Chuyển giọng nói thành văn bản',
              ),
              GroupTile(
                icon: Icons.auto_awesome_outlined,
                title: 'Google, OpenAI, Anthropic',
                subtitle: 'Tạo lời đáp và chấm câu nói',
              ),
            ],
          ),
          SectionGroup(
            title: 'Quyền của bạn',
            children: [
              const GroupTile(
                icon: Icons.delete_outline,
                title: 'Xóa dữ liệu bất cứ lúc nào',
                subtitle: 'Xóa tài khoản trong Hồ sơ → Cài đặt',
              ),
              GroupTile(
                icon: Icons.privacy_tip_outlined,
                title: 'Chính sách dữ liệu đầy đủ',
                onTap: () => ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Chính sách dữ liệu sẽ có ở bản sau.'),
                  ),
                ),
              ),
            ],
          ),
          Material(
            color: _checked ? AppColors.heroMint : AppColors.lightMint,
            borderRadius: BorderRadius.circular(20),
            child: CheckboxListTile(
              value: _checked,
              onChanged: (v) => setState(() => _checked = v ?? false),
              controlAffinity: ListTileControlAffinity.leading,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
              title: Text('Tôi đã đọc và đồng ý', style: t.titleMedium),
            ),
          ),
        ],
      ),
    );
  }
}
