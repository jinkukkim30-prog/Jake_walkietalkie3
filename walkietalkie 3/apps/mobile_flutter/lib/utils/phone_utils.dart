import '../config/app_config.dart';

/// 매우 단순한 전화번호 정규화(예: +8210...)
/// 실제 서비스에서는 libphonenumber 기반의 E.164 정규화를 권장합니다.
String? normalizeToE164(String raw) {
  var s = raw.trim();
  if (s.isEmpty) return null;

  // remove common separators
  s = s.replaceAll(RegExp(r'[\s\-\(\)\.]'), '');

  if (s.startsWith('+')) {
    // keep
    return s;
  }

  if (s.startsWith('00')) {
    return '+${s.substring(2)}';
  }

  // digits only?
  s = s.replaceAll(RegExp(r'[^0-9]'), '');
  if (s.isEmpty) return null;

  // Heuristic: local leading zero
  if (s.startsWith('0')) {
    final without0 = s.substring(1);
    return '${AppConfig.defaultCountryCallingCode}$without0';
  }

  // Fallback: prefix default country calling code
  return '${AppConfig.defaultCountryCallingCode}$s';
}
