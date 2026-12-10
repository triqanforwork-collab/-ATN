import 'package:flutter/material.dart';

import '../core/theme/app_colors.dart';
import '../data/mock_repository.dart';
import '../features/authentication/screens/login_screen.dart';
import '../models/labels.dart';
import '../models/user_profile.dart';
import 'common_widgets.dart';
import 'survey_screen.dart';

/// Hồ sơ (ACC-02, UR-06) và hộp thoại xác nhận xóa tài khoản (ACC-03).
class ProfileScreen extends StatelessWidget {
  final MockRepository repository;

  const ProfileScreen({super.key, required this.repository});

  Future<void> _confirmDelete(BuildContext context) async {
    final nav = Navigator.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => const _DeleteAccountDialog(),
    );
    if (confirmed != true) return;
    // Prototype: chỉ xóa phiên trong bộ nhớ. Bản thật gọi API xóa dữ liệu.
    repository
      ..clearSession()
      ..survey = null
      ..consentGiven = false
      ..isNewUser = false;
    nav.pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => LoginScreen(repository: repository)),
      (_) => false,
    );
  }

  Future<(UserProfile, SurveyResult)> _load() async =>
      (await repository.getUserProfile(), await repository.getSurvey());

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final name = repository.savedSession?.displayName ?? 'Người học';

    return SafeArea(
      child: FutureBuilder<(UserProfile, SurveyResult)>(
        future: _load(),
        builder: (context, snapshot) {
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final (profile, survey) = snapshot.data!;
          Widget row(String label, String value, [VoidCallback? onTap]) =>
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(label),
                onTap: onTap,
                trailing: onTap == null
                    ? Text(value, style: textTheme.titleMedium)
                    : const Icon(Icons.chevron_right),
              );

          return ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Text(
                'Hồ sơ',
                style: textTheme.headlineMedium?.copyWith(fontSize: 24),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  CircleAvatar(
                    radius: 28,
                    backgroundColor: AppColors.lightMint,
                    child: Text(
                      name.split(' ').last.characters.first,
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                        color: AppColors.primaryGreen,
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(name, style: textTheme.titleMedium),
                        Text(profile.email, style: textTheme.bodyMedium),
                      ],
                    ),
                  ),
                ],
              ),
              const SectionTitle('Học tập'),
              row('Trình độ hiện tại', survey.level),
              row('Mục tiêu', Labels.goal(survey.goal)),
              row('Thời gian mỗi ngày', '${survey.minutesPerDay} phút'),
              row(
                'Làm lại khảo sát đầu vào',
                '',
                () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => SurveyScreen(repository: repository),
                  ),
                ),
              ),
              const SectionTitle('Dữ liệu và quyền riêng tư'),
              row(
                'Chính sách dữ liệu',
                '',
                () => ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Chính sách dữ liệu sẽ có ở bản sau.'),
                  ),
                ),
              ),
              row(
                'Đã đồng ý xử lý dữ liệu',
                repository.consentGiven
                    ? Labels.date(profile.consentDate)
                    : 'Chưa',
              ),
              const SizedBox(height: 24),
              OutlinedButton(
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.errorRed,
                ),
                onPressed: () => _confirmDelete(context),
                child: const Text('Xóa tài khoản'),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// ACC-03: nút "Xóa vĩnh viễn" chỉ bấm được sau khi tích ô xác nhận.
class _DeleteAccountDialog extends StatefulWidget {
  const _DeleteAccountDialog();

  @override
  State<_DeleteAccountDialog> createState() => _DeleteAccountDialogState();
}

class _DeleteAccountDialogState extends State<_DeleteAccountDialog> {
  bool _understood = false;

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Xóa tài khoản?'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text(
            'Dữ liệu định danh, lịch sử luyện tập và các bản ghi giọng nói '
            'của bạn sẽ bị xóa. Thao tác này không hoàn tác được.',
          ),
          CheckboxListTile(
            value: _understood,
            onChanged: (v) => setState(() => _understood = v ?? false),
            controlAffinity: ListTileControlAffinity.leading,
            contentPadding: EdgeInsets.zero,
            title: const Text('Tôi hiểu dữ liệu sẽ bị xóa vĩnh viễn'),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Hủy'),
        ),
        FilledButton(
          style: dialogButtonStyle.copyWith(
            backgroundColor: WidgetStatePropertyAll(
              _understood ? AppColors.errorRed : AppColors.border,
            ),
          ),
          onPressed: _understood ? () => Navigator.pop(context, true) : null,
          child: const Text('Xóa vĩnh viễn'),
        ),
      ],
    );
  }
}
