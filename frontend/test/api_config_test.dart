import 'package:flutter_test/flutter_test.dart';
import 'package:coffre_ui/config/api_config.dart';

void main() {
  test('ApiConfig.baseUrl is non-empty (default or compile-time env)', () {
    expect(ApiConfig.baseUrl, isNotEmpty);
    expect(ApiConfig.baseUrl, startsWith('http://'));
    expect(ApiConfig.baseUrl, endsWith('/api'));
  });
}
