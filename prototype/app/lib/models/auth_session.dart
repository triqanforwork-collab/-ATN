import 'user_profile.dart';

/// Phiên đăng nhập đã lưu trên thiết bị (UR-27).
class AuthSession {
  /// Mã tài khoản trên máy chủ.
  final int id;

  /// JWT gửi kèm mọi lời gọi máy chủ.
  final String token;
  final String displayName;

  /// Khảo sát đầu vào máy chủ đang giữ; null là chưa làm.
  final SurveyResult? survey;

  /// Email hoặc số điện thoại của tài khoản.
  final String? contact;

  /// Ngày đồng ý xử lý dữ liệu (yyyy-MM-dd); null là chưa đồng ý.
  final String? consentDate;

  const AuthSession({
    this.id = 0,
    this.token = '',
    required this.displayName,
    this.survey,
    this.contact,
    this.consentDate,
  });

  bool get surveyCompleted => survey != null;

  /// [user] là phần thông tin tài khoản máy chủ trả về (SRS mục 6.3).
  factory AuthSession.fromServer(String token, Map<String, dynamic> user) {
    final consentAt = user['consent_at'] as String?;
    return AuthSession(
      id: user['id'] as int,
      token: token,
      displayName: user['full_name'] as String,
      survey: user['survey_done'] as bool ? SurveyResult.fromJson(user) : null,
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
    survey: json['survey'] == null
        ? null
        : SurveyResult.fromJson(json['survey'] as Map<String, dynamic>),
    contact: json['contact'] as String?,
    consentDate: json['consentDate'] as String?,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'token': token,
    'displayName': displayName,
    'survey': survey?.toJson(),
    'contact': contact,
    'consentDate': consentDate,
  };
}
