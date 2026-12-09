/// Phiên đăng nhập đã lưu trên thiết bị (UR-27).
///
/// Prototype giữ phiên trong bộ nhớ của MockRepository. Khi có backend,
/// phiên sẽ là JWT lưu bằng secure storage để còn sau khi tắt app.
class AuthSession {
  final String displayName;
  final bool surveyCompleted;

  const AuthSession({
    required this.displayName,
    required this.surveyCompleted,
  });

  AuthSession copyWith({bool? surveyCompleted}) {
    return AuthSession(
      displayName: displayName,
      surveyCompleted: surveyCompleted ?? this.surveyCompleted,
    );
  }
}
