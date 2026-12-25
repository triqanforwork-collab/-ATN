/// Phiên đăng nhập đã lưu trên thiết bị (UR-27).
///
/// Prototype giữ phiên trong bộ nhớ của MockRepository. Khi có backend,
/// phiên sẽ là JWT lưu bằng secure storage để còn sau khi tắt app.
class AuthSession {
  final String displayName;
  final bool surveyCompleted;

  /// Email hoặc số điện thoại dùng để đăng ký; null thì dùng email mẫu.
  final String? contact;

  const AuthSession({
    required this.displayName,
    required this.surveyCompleted,
    this.contact,
  });

  AuthSession copyWith({bool? surveyCompleted}) {
    return AuthSession(
      displayName: displayName,
      surveyCompleted: surveyCompleted ?? this.surveyCompleted,
      contact: contact,
    );
  }
}
