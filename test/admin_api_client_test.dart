import 'package:ExaHub/features/admin/data/admin_api_client.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('isAdminAuthCallbackUri', () {
    test('accepts only the verified HTTPS Android App Link callback', () {
      expect(
        isAdminAuthCallbackUri(
          Uri.parse(
            'https://www.saoudi.online/exahub-admin/auth/mobile/callback?code=abc&state=xyz',
          ),
        ),
        isTrue,
      );
      expect(
        isAdminAuthCallbackUri(
          Uri.parse('exahub://admin-auth/callback?code=abc&state=xyz'),
        ),
        isFalse,
      );
      expect(
        isAdminAuthCallbackUri(
          Uri.parse(
            'http://www.saoudi.online/exahub-admin/auth/mobile/callback',
          ),
        ),
        isFalse,
      );
      expect(
        isAdminAuthCallbackUri(
          Uri.parse('https://evil.example/exahub-admin/auth/mobile/callback'),
        ),
        isFalse,
      );
      expect(
        isAdminAuthCallbackUri(
          Uri.parse('https://www.saoudi.online/exahub-admin/auth/callback'),
        ),
        isFalse,
      );
    });
  });

  group('AdminApiClient helpers', () {
    test('buildMobileAuthorizeUrl includes PKCE S256 parameters', () async {
      final client = AdminApiClient();
      final uri = await client.buildMobileAuthorizeUrl();
      expect(uri.scheme, 'https');
      expect(uri.host, 'www.saoudi.online');
      expect(uri.path, '/exahub-admin/auth/mobile');
      expect(uri.queryParameters['code_challenge_method'], 'S256');
      expect(uri.queryParameters['state'], matches(RegExp(r'^[A-Za-z0-9_-]{43}$')));
      expect(
        uri.queryParameters['code_challenge'],
        matches(RegExp(r'^[A-Za-z0-9_-]{43}$')),
      );
    });

    test('slugifyAdminId and suggestDocumentTitle normalize safely', () {
      expect(slugifyAdminId('Computer Science L2!'), 'computer-science-l2');
      expect(suggestDocumentTitle('Final_Exam_2025-2026.pdf'), 'Final Exam 2025 2026');
    });
  });
}
