import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:hazy_mobile/core/auth/hazy_auth.dart';
import 'package:hazy_mobile/features/share_intake/share_intake_listener.dart';
import 'package:hazy_mobile/main.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('PkcePair generates valid S256 challenge', () {
    final pair = PkcePair.generate();
    final expected = base64Url
        .encode(sha256.convert(utf8.encode(pair.codeVerifier)).bytes)
        .replaceAll('=', '');

    expect(pair.codeChallenge, expected);
    expect(pair.codeVerifier, isNot(contains('=')));
    expect(pair.codeChallenge, isNot(contains('=')));
    expect(pair.state, isNotEmpty);
  });

  test('buildConnectAuthorizeUri builds expected /connector/add URL', () {
    final uri = buildConnectAuthorizeUri(
      webAppUrl: 'https://hz.nknighta.me/',
      clientName: 'Hazy Mobile',
      redirectUri: 'http://127.0.0.1:4321/callback',
      codeChallenge: 'abc123',
      state: 'xyz',
    );

    expect(uri.scheme, 'https');
    expect(uri.host, 'hz.nknighta.me');
    expect(uri.path, '/connector/add');
    expect(uri.queryParameters['client_name'], 'Hazy Mobile');
    expect(uri.queryParameters['redirect_uri'], 'http://127.0.0.1:4321/callback');
    expect(uri.queryParameters['code_challenge'], 'abc123');
    expect(uri.queryParameters['code_challenge_method'], 'S256');
    expect(uri.queryParameters['state'], 'xyz');
  });

  testWidgets('routes to sign-in screen when no token is stored',
      (tester) async {
    await tester.pumpWidget(const ProviderScope(child: HazyApp()));
    await tester.pumpAndSettle();
    expect(find.text('Connect with Hazy'), findsOneWidget);
  });

  test('ShareIntakeListener.extractUrl handles bare and titled URLs', () {
    expect(
      ShareIntakeListener.extractUrl('https://example.com/article?a=1'),
      'https://example.com/article?a=1',
    );
    expect(
      ShareIntakeListener.extractUrl('Great article https://example.com/post'),
      'https://example.com/post',
    );
    expect(ShareIntakeListener.extractUrl('no link here'), isNull);

    final memoPayload = ShareIntakeListener.parsePayload('買い物メモ: 牛乳とパン');
    expect(memoPayload, isNotNull);
    expect(memoPayload!.hasUrl, isFalse);
    expect(memoPayload.rawText, '買い物メモ: 牛乳とパン');
  });
}
