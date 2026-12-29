import 'dart:convert';

/// JWT içindeki son kullanma zamanını okur. İmza burada denetlenmez;
/// doğrulama her istekte API'de yapılır.
DateTime? tokenExpiry(String token) {
  try {
    final payload = base64Url.decode(base64Url.normalize(token.split('.')[1]));
    final claims = jsonDecode(utf8.decode(payload)) as Map<String, dynamic>;

    return DateTime.fromMillisecondsSinceEpoch(
      (claims['exp'] as int) * 1000,
      isUtc: true,
    );
  } on Object {
    return null;
  }
}
