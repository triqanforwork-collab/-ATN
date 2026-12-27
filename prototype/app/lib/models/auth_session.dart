/// Phiên đăng nhập đã lưu trên thiết bị (UR-27).
class AuthSession {
  /// Mã tài khoản trên máy chủ.
  final int id;

  /// JWT gửi kèm mọi lời gọi máy chủ.
  final String token;
  final String displayName;
  final bool surveyCompleted;

  /// Email hoặc số điện thoại của tài khoản.
  final String? contact;

  /// Ngày đồng ý xử lý dữ liệu (yyyy-MM-dd); null là chưa đồng ý.
  final String? consentDate;

  const AuthSession({
    this.id = 0,
    this.token = '',
    required this.displayName,
    required this.surveyCompleted,
    this.contact,
    this.consentDate,
  });

  /// [user] là phần thông tin tài khoản máy chủ trả về (SRS mục 6.3).
  factory AuthSession.fromServer(String token, Map<String, dynamic> user) {
    final consentAt = user['consent_at'] as String?;
    return AuthSession(
      id: user['id'] as int,
      token: token,
      displayName: user['full_name'] as String,
      surveyCompleted: user['survey_done'] as bool,
      contact: (user['email'] ?? user['phone']) as String?,
      consentDate: consentAt == null
          ? null
          : DateTime.parse(
              consentAt,
            ).toLocal().toIso8601String().substring(0, 10),
    );
  }

  factory AuthSession.fromJson(Map<String, dynamic> json) => AuthSession(
    id: json['id'] as int,
    token: json['token'] as String,
    displayName: json['displayName'] as String,
    surveyCompleted: json['surveyCompleted'] as bool,
    contact: json['contact'] as String?,
    consentDate: json['consentDate'] as String?,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'token': token,
    'displayName': displayName,
    'surveyCompleted': surveyCompleted,
    'contact': contact,
    'consentDate': consentDate,
  };

  AuthSession copyWith({bool? surveyCompleted}) => AuthSession(
    id: id,
    token: token,
    displayName: displayName,
    surveyCompleted: surveyCompleted ?? this.surveyCompleted,
    contact: contact,
    consentDate: consentDate,
  );
}
