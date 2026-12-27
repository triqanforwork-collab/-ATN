import 'package:flutter/material.dart';

import '../core/theme/app_colors.dart';
import '../data/mock_repository.dart';
import '../features/authentication/screens/login_screen.dart';
import '../models/labels.dart';
import '../models/learning.dart';
import '../models/scenario.dart';
import '../models/user_profile.dart';
import 'common_widgets.dart';
import 'home_screen.dart';
import 'survey_screen.dart';

/// Hồ sơ (ACC-02, UR-06): thông tin, tiến độ học, cài đặt, cách dùng,
/// đăng xuất.
class ProfileScreen extends StatelessWidget {
  final MockRepository repository;

  const ProfileScreen({super.key, required this.repository});

  Future<(UserProfile, SurveyResult, int)> _load() async => (
    await repository.getUserProfile(),
    await repository.getSurvey(),
    currentStreak(await repository.getPracticeDates(), DateTime.now()),
  );

  /// Đăng xuất (ACC-02a): bỏ phiên đăng nhập, dữ liệu học vẫn giữ (khác xóa tài khoản).
  Future<void> _confirmLogout(BuildContext context) async {
    final nav = Navigator.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Đăng xuất?'),
        content: const Text(
          'Dữ liệu học của bạn vẫn được giữ. Các thiết bị khác đang dùng '
          'tài khoản này cũng sẽ bị đăng xuất.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Hủy'),
          ),
          FilledButton(
            style: dialogButtonStyle,
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Đăng xuất'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await repository.logout();
    nav.pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => LoginScreen(repository: repository)),
      (_) => false,
    );
  }

  void _showGuide(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (context) => const Padding(
        padding: EdgeInsets.fromLTRB(24, 0, 24, 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SectionTitle('Cách dùng WeeSay'),
            Text(
              '1. Chọn một tình huống ở tab Luyện nói rồi bấm micro để nói với AI '
              'nhập vai.\n\n'
              '2. Chế độ luyện tập: sau mỗi câu có chấm xanh (tốt) hoặc vàng '
              '(cần sửa), bấm vào để xem góp ý chi tiết.\n\n'
              '3. Chế độ mô phỏng thực tế: không hiện góp ý trong lúc nói, '
              'xem tất cả ở màn tổng kết.\n\n'
              '4. Tab Củng cố có thẻ từ vựng, ngữ pháp A1–C2 và bảng IPA để '
              'ôn thêm. Chủ điểm ngữ pháp bạn hay sai được đánh dấu.\n\n'
              '5. Học mỗi ngày (một phiên nói hoặc một bài ôn) để giữ chuỗi.',
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final name = repository.savedSession?.displayName ?? 'Người học';

    return SafeArea(
      child: FutureBuilder<(UserProfile, SurveyResult, int)>(
        future: _load(),
        builder: (context, snapshot) {
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final (profile, survey, streak) = snapshot.data!;
          final t = Theme.of(context).textTheme;

          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
            children: [
              const ScreenHeader('Hồ sơ'),
              // Thẻ người dùng: linh vật làm ảnh đại diện.
              SectionGroup(
                padding: const EdgeInsets.all(14),
                children: [
                  Row(
                    children: [
                      Container(
                        decoration: const BoxDecoration(
                          color: AppColors.white,
                          shape: BoxShape.circle,
                        ),
                        padding: const EdgeInsets.all(4),
                        child: const MascotImage(size: 56),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(name, style: t.titleLarge),
                            Text(
                              repository.savedSession?.contact ?? profile.email,
                              style: t.bodySmall,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              SectionGroup(
                title: 'Tiến độ học',
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(8, 8, 8, 4),
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        StatPill(
                          'Trình độ ${survey.level}',
                          icon: Icons.school_outlined,
                          color: AppColors.white,
                        ),
                        StatPill(
                          '${survey.minutesPerDay} phút/ngày',
                          icon: Icons.timer_outlined,
                          color: AppColors.white,
                        ),
                      ],
                    ),
                  ),
                  GroupTile(
                    icon: Icons.local_fire_department,
                    iconColor: AppColors.streakOrange,
                    title: 'Chuỗi ngày học',
                    subtitle: '$streak ngày',
                    onTap: () => showStreakSheet(context, repository),
                  ),
                  GroupTile(
                    icon: Icons.flag_outlined,
                    title: 'Mục tiêu',
                    subtitle: Labels.goal(survey.goal),
                  ),
                ],
              ),
              SectionGroup(
                title: 'Giao diện và trải nghiệm',
                children: [
                  GroupTile(
                    icon: Icons.settings_outlined,
                    title: 'Cài đặt',
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => SettingsScreen(repository: repository),
                      ),
                    ),
                  ),
                  GroupTile(
                    icon: Icons.menu_book_outlined,
                    title: 'Cách dùng',
                    onTap: () => _showGuide(context),
                  ),
                ],
              ),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(26),
                  ),
                ),
                onPressed: () => _confirmLogout(context),
                icon: const Icon(Icons.logout),
                label: const Text('Đăng xuất'),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Cài đặt (ACC-04): chế độ mặc định, giọng đọc, nhắc học, khảo sát,
/// dữ liệu và quyền riêng tư, xóa tài khoản (ACC-03).
class SettingsScreen extends StatefulWidget {
  final MockRepository repository;

  const SettingsScreen({super.key, required this.repository});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  MockRepository get _repo => widget.repository;

  Future<void> _confirmDelete() async {
    final nav = Navigator.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => const _DeleteAccountDialog(),
    );
    if (confirmed != true) return;
    // ponytail: mới xóa phiên và tiến độ trên máy, tài khoản trên máy chủ vẫn
    // còn. PB-48 gọi DELETE /me; chưa có thì chưa được đưa cho người dùng thật.
    await _repo.resetLearning();
    await _repo.logout();
    _repo
      ..survey = null
      ..isNewUser = false;
    nav.pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => LoginScreen(repository: _repo)),
      (_) => false,
    );
  }

  Future<void> _pickTime() async {
    final parts = _repo.reminderTime.split(':');
    final t = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(
        hour: int.parse(parts[0]),
        minute: int.parse(parts[1]),
      ),
    );
    if (t == null) return;
    setState(() {
      _repo.reminderTime =
          '${t.hour.toString().padLeft(2, '0')}:'
          '${t.minute.toString().padLeft(2, '0')}';
    });
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Cài đặt')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
        children: [
          SectionGroup(
            title: 'Luyện nói',
            padding: const EdgeInsets.fromLTRB(6, 6, 6, 10),
            children: [
              const GroupTile(
                icon: Icons.tune,
                title: 'Chế độ phản hồi mặc định',
                subtitle: 'Vẫn đổi được ở từng tình huống',
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(10, 0, 10, 8),
                child: SegmentedButton<PracticeMode>(
                  style: SegmentedButton.styleFrom(
                    backgroundColor: AppColors.white,
                    selectedBackgroundColor: AppColors.primaryGreen,
                    selectedForegroundColor: AppColors.white,
                    side: const BorderSide(color: AppColors.border),
                  ),
                  segments: const [
                    ButtonSegment(
                      value: PracticeMode.practice,
                      label: Text('Luyện tập'),
                    ),
                    ButtonSegment(
                      value: PracticeMode.simulation,
                      label: Text('Mô phỏng thực tế'),
                    ),
                  ],
                  selected: {_repo.defaultMode},
                  onSelectionChanged: (v) =>
                      setState(() => _repo.defaultMode = v.first),
                ),
              ),
              GroupTile(
                icon: Icons.record_voice_over_outlined,
                title: 'Tốc độ giọng đọc AI',
                trailing: Text(
                  '${_repo.ttsSpeed.toStringAsFixed(2)}x',
                  style: t.titleMedium,
                ),
              ),
              Slider(
                value: _repo.ttsSpeed,
                min: 0.5,
                max: 1.5,
                divisions: 4,
                label: '${_repo.ttsSpeed}x',
                inactiveColor: AppColors.white,
                onChanged: (v) => setState(() => _repo.ttsSpeed = v),
              ),
            ],
          ),
          SectionGroup(
            title: 'Nhắc học',
            children: [
              GroupTile(
                icon: Icons.notifications_none,
                title: 'Nhắc học hằng ngày',
                subtitle: 'Giữ chuỗi ngày học',
                trailing: Switch(
                  value: _repo.reminderOn,
                  onChanged: (v) => setState(() => _repo.reminderOn = v),
                ),
                onTap: () =>
                    setState(() => _repo.reminderOn = !_repo.reminderOn),
              ),
              Opacity(
                opacity: _repo.reminderOn ? 1 : 0.5,
                child: GroupTile(
                  icon: Icons.schedule,
                  title: 'Giờ nhắc',
                  trailing: StatPill(
                    _repo.reminderTime,
                    color: AppColors.white,
                  ),
                  onTap: _repo.reminderOn ? _pickTime : null,
                ),
              ),
            ],
          ),
          SectionGroup(
            title: 'Học tập',
            children: [
              GroupTile(
                icon: Icons.quiz_outlined,
                title: 'Làm lại khảo sát đầu vào',
                subtitle: 'Cập nhật trình độ, mục tiêu, thời gian học',
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => SurveyScreen(repository: _repo),
                  ),
                ),
              ),
            ],
          ),
          SectionGroup(
            title: 'Dữ liệu và quyền riêng tư',
            children: [
              GroupTile(
                icon: Icons.privacy_tip_outlined,
                title: 'Chính sách dữ liệu',
                onTap: () => ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Chính sách dữ liệu sẽ có ở bản sau.'),
                  ),
                ),
              ),
              FutureBuilder<UserProfile>(
                future: _repo.getUserProfile(),
                builder: (context, s) => GroupTile(
                  icon: Icons.verified_user_outlined,
                  title: 'Đồng ý xử lý dữ liệu',
                  subtitle: _repo.consentGiven && s.hasData
                      ? 'Đã đồng ý ngày ${Labels.date(_repo.savedSession!.consentDate!)}'
                      : 'Chưa đồng ý',
                ),
              ),
            ],
          ),
          // Vùng nguy hiểm tách riêng, chữ đỏ, mở hộp thoại xác nhận 2 bước.
          SectionGroup(
            title: 'Tài khoản',
            children: [
              GroupTile(
                icon: Icons.delete_outline,
                iconColor: AppColors.errorRed,
                title: 'Xóa tài khoản',
                subtitle: 'Xóa vĩnh viễn dữ liệu và bản ghi giọng nói',
                onTap: _confirmDelete,
              ),
            ],
          ),
        ],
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
