import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mampir_app/services/auth_service.dart';

void main() {
  group('AuthService.signUp audit & rate-limit guards', () {
    test('client validation rejects invalid input without HTTP request', () async {
      var requestCount = 0;
      final client = MockClient((request) async {
        requestCount++;
        return http.Response('{}', 200);
      });
      final auth = AuthService(client: client);

      final emptyName = await auth.signUp(
        email: 'user@example.com',
        password: 'password123',
        name: '   ',
      );
      expect(emptyName.success, isFalse);
      expect(emptyName.message, contains('Nama lengkap'));

      final badEmail = await auth.signUp(
        email: 'bukan-email',
        password: 'password123',
        name: 'Budi',
      );
      expect(badEmail.success, isFalse);
      expect(badEmail.message, contains('Format alamat email'));

      final shortPass = await auth.signUp(
        email: 'user@example.com',
        password: '123',
        name: 'Budi',
      );
      expect(shortPass.success, isFalse);
      expect(shortPass.message, contains('6 karakter'));

      expect(requestCount, equals(0));
    });

    test('trims and lowercases email and sends exactly 1 request', () async {
      var requestCount = 0;
      late Map<String, dynamic> sentBody;
      final client = MockClient((request) async {
        requestCount++;
        sentBody = jsonDecode(request.body) as Map<String, dynamic>;
        return http.Response(
          jsonEncode({
            'user': {
              'id': 'u-1',
              'email': 'budi@example.com',
              'identities': [
                {'id': 'id-1'},
              ],
              'user_metadata': {'name': 'Budi'},
            },
            'session': null,
          }),
          200,
        );
      });
      final auth = AuthService(client: client);

      final res = await auth.signUp(
        email: '  Budi.Test@Example.COM  ',
        password: 'password123',
        name: ' Budi ',
      );

      expect(requestCount, equals(1));
      expect(sentBody['email'], equals('budi.test@example.com'));
      expect(res.success, isTrue);
      expect(res.requiresEmailConfirmation, isTrue);
    });

    test('returns auto-login success when access_token / session is present', () async {
      final client = MockClient((request) async {
        return http.Response(
          jsonEncode({
            'access_token': 'jwt-abc',
            'user': {
              'id': 'u-2',
              'identities': [
                {'id': 'id-2'},
              ],
              'user_metadata': {'name': 'Siti'},
            },
            'session': {'access_token': 'jwt-abc'},
          }),
          200,
        );
      });
      final auth = AuthService(client: client);

      final res = await auth.signUp(
        email: 'siti@example.com',
        password: 'password123',
        name: 'Siti',
      );

      expect(res.success, isTrue);
      expect(res.requiresEmailConfirmation, isFalse);
      expect(res.accessToken, equals('jwt-abc'));
      expect(res.userName, equals('Siti'));
    });

    test('detects empty identities array as already registered', () async {
      var requestCount = 0;
      final client = MockClient((request) async {
        requestCount++;
        return http.Response(
          jsonEncode({
            'id': 'existing-user-id',
            'identities': [],
          }),
          200,
        );
      });
      final auth = AuthService(client: client);

      final res = await auth.signUp(
        email: 'Terdaftar@Example.com',
        password: 'password123',
        name: 'Tester',
      );

      expect(requestCount, equals(1));
      expect(res.success, isFalse);
      expect(res.alreadyRegistered, isTrue);
      expect(res.userEmail, equals('terdaftar@example.com'));
      expect(res.message, equals('Email sudah terdaftar, silakan masuk.'));
    });

    test('handles HTTP 429 over_email_send_rate_limit without retry', () async {
      var requestCount = 0;
      final client = MockClient((request) async {
        requestCount++;
        return http.Response(
          jsonEncode({
            'code': 429,
            'error_code': 'over_email_send_rate_limit',
            'msg': 'email rate limit exceeded',
          }),
          429,
          headers: {'retry-after': '60'},
        );
      });
      final auth = AuthService(client: client);

      final res = await auth.signUp(
        email: 'test@example.com',
        password: 'password123',
        name: 'Tester',
      );

      expect(requestCount, equals(1));
      expect(res.success, isFalse);
      expect(res.rateLimited, isTrue);
      expect(res.retryAfterSeconds, equals(60));
      expect(res.errorCode, equals('over_email_send_rate_limit'));
      expect(res.message, contains('Terlalu banyak percobaan'));
    });
  });
}
