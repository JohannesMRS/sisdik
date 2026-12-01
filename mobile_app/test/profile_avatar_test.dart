import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_app/core/api_client.dart';
import 'package:mobile_app/core/formatters.dart';
import 'package:mobile_app/core/widgets/profile_avatar.dart';
import 'package:mobile_app/providers/auth_provider.dart';

/// Adapter Dio palsu: membalas sesuai path tanpa jaringan.
class FakeAdapter implements HttpClientAdapter {
  final Map<String, ResponseBody Function(RequestOptions)> routes;
  final List<String> calls = [];
  FakeAdapter(this.routes);

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? requestStream, Future<void>? cancelFuture) async {
    final key = '${options.method} ${options.path}';
    calls.add(key);
    final handler = routes[key];
    if (handler == null) return ResponseBody.fromString('{}', 404, headers: _json);
    return handler(options);
  }

  @override
  void close({bool force = false}) {}
}

const _json = {Headers.contentTypeHeader: [Headers.jsonContentType]};

ResponseBody jsonBody(int status, Object body) => ResponseBody.fromString(jsonEncode(body), status, headers: _json);

void main() {
  setUp(() => FlutterSecureStorage.setMockInitialValues({'auth_token': 'token-uji'}));

  group('initials', () {
    test('satu kata, banyak spasi, kosong, null', () {
      expect(initials('Budi'), 'B');
      expect(initials('budi mahasiswa'), 'BM');
      expect(initials('  Budi   Mahasiswa  Santoso '), 'BS');
      expect(initials(''), '?');
      expect(initials('   '), '?');
      expect(initials(null), '?');
    });
  });

  group('ProfileAvatar', () {
    testWidgets('tanpa foto menampilkan inisial', (tester) async {
      await tester.pumpWidget(const MaterialApp(home: ProfileAvatar(name: 'Budi Mahasiswa')));
      expect(find.text('BM'), findsOneWidget);
    });

    testWidgets('bytes foto rusak jatuh ke inisial, bukan error', (tester) async {
      await tester.pumpWidget(MaterialApp(home: ProfileAvatar(name: 'Siti', photo: Uint8List.fromList([1, 2, 3]))));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('S'), findsOneWidget);
    });
  });

  group('AuthProvider foto', () {
    late HttpClientAdapter original;
    setUp(() => original = ApiClient.dio.httpClientAdapter);
    tearDown(() => ApiClient.dio.httpClientAdapter = original);

    test('loadPhoto: server 404 → photoBytes null tanpa error', () async {
      ApiClient.dio.httpClientAdapter = FakeAdapter({'GET /me/photo': (_) => jsonBody(404, {'error': {'code': 'NOT_FOUND'}})});
      final auth = AuthProvider()..user = {'name': 'Budi'};
      await auth.loadPhoto();
      expect(auth.photoBytes, isNull);
    });

    test('loadPhoto: server 200 → photoBytes terisi', () async {
      ApiClient.dio.httpClientAdapter = FakeAdapter({
        'GET /me/photo': (_) => ResponseBody.fromBytes([0xFF, 0xD8, 0xFF, 0x00], 200, headers: {Headers.contentTypeHeader: ['image/jpeg']}),
      });
      final auth = AuthProvider()..user = {'name': 'Budi'};
      await auth.loadPhoto();
      expect(auth.photoBytes, [0xFF, 0xD8, 0xFF, 0x00]);
    });

    test('deletePhoto mengosongkan foto dan memperbarui user', () async {
      ApiClient.dio.httpClientAdapter = FakeAdapter({
        'DELETE /me/photo': (_) => jsonBody(200, {'data': {'hasPhoto': false, 'photoUpdatedAt': null}}),
      });
      final auth = AuthProvider()
        ..user = {'name': 'Budi', 'hasPhoto': true}
        ..photoBytes = Uint8List.fromList([1]);
      await auth.deletePhoto();
      expect(auth.photoBytes, isNull);
      expect(auth.user!['hasPhoto'], isFalse);
    });

    test('logout mengosongkan foto di memori', () async {
      ApiClient.dio.httpClientAdapter = FakeAdapter({'POST /auth/logout': (_) => jsonBody(200, {'data': null})});
      final auth = AuthProvider()
        ..user = {'name': 'Budi'}
        ..photoBytes = Uint8List.fromList([1]);
      await auth.logout();
      expect(auth.photoBytes, isNull);
    });
  });
}
