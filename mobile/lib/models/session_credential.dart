import 'dart:convert';

class SessionCredential {
  const SessionCredential({
    required this.sessionId,
    required this.qrToken,
    required this.beaconCode,
    required this.expiresAt,
  });

  final String sessionId;
  final String qrToken;
  final String beaconCode;
  final DateTime expiresAt;

  // The BLE value is deliberately NOT placed inside the QR code.
  String get qrPayload => jsonEncode({
        'sessionId': sessionId,
        'qrToken': qrToken,
        'expiresAt': expiresAt.toIso8601String(),
      });

  factory SessionCredential.fromJson(Map<String, dynamic> json) {
    return SessionCredential(
      sessionId: json['sessionId'] as String,
      qrToken: json['qrToken'] as String,
      beaconCode: json['beaconCode'] as String,
      expiresAt: DateTime.parse(json['expiresAt'] as String),
    );
  }
}

class ScannedSession {
  const ScannedSession({
    required this.sessionId,
    required this.qrToken,
    required this.expiresAt,
  });

  final String sessionId;
  final String qrToken;
  final DateTime expiresAt;

  factory ScannedSession.fromRawQr(String raw) {
    final decoded = jsonDecode(raw);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('ساختار QR معتبر نیست.');
    }

    final sessionId = decoded['sessionId'];
    final qrToken = decoded['qrToken'];
    final expiresAt = decoded['expiresAt'];

    if (sessionId is! String || qrToken is! String || expiresAt is! String) {
      throw const FormatException('اطلاعات QR ناقص است.');
    }

    return ScannedSession(
      sessionId: sessionId,
      qrToken: qrToken,
      expiresAt: DateTime.parse(expiresAt),
    );
  }
}
