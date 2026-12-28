import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reweu_business/core/network/api_service.dart';
import 'package:reweu_business/core/network/secure_http_client.dart';
import 'package:reweu_business/core/storage/storage_service.dart';
import 'package:reweu_business/data/repositories/auth_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/fake_http_adapter.dart';
import '../helpers/test_translations.dart';

void main() {
  setUpAll(loadEnglishTranslations);

  group('SecureHttpClient TLS Pinning', () {
    test('builds isolated ISRG root-CA SecurityContext without error', () {
      final ctx = SecureHttpClient.buildPinnedSecurityContext();
      expect(ctx, isNotNull);
    });

    test('rejects null peer certificates', () {
      expect(
        SecureHttpClient.verifyPeerCertificate(null, SecureHttpClient.pinnedApiHost),
        isFalse,
      );
    });

    test('contains ISRG Root X1/X2 and Let\'s Encrypt intermediate SPKI pins', () {
      expect(SecureHttpClient.pinnedSpkiSha256.length, 4);
      expect(
        SecureHttpClient.sha256Base64(Uint8List.fromList([1, 2, 3])),
        isNotEmpty,
      );
    });
  });

  group('StorageService PII & Refresh Token Security', () {
    test('keeps refreshToken, userEmail, and userName out of SharedPreferences', () async {
      SharedPreferences.setMockInitialValues({});
      FlutterSecureStorage.setMockInitialValues({});
      final storage = await StorageService.init();

      await storage.saveToken('access-1');
      await storage.saveRefreshToken('refresh-1');
      await storage.saveUserContext(
        userId: 42,
        userEmail: 'owner@reweu.app',
        userName: 'Hashir Fazal',
      );

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('refresh_token'), isNull);
      expect(prefs.getString('user_email'), isNull);
      expect(prefs.getString('user_name'), isNull);

      final reloaded = await StorageService.init();
      expect(reloaded.refreshToken, 'refresh-1');
      expect(reloaded.getUserEmail(), 'owner@reweu.app');
      expect(reloaded.getUserName(), 'Hashir Fazal');

      await reloaded.clearAll();
      expect(reloaded.refreshToken, isNull);
      expect(reloaded.getUserEmail(), isNull);
      expect(reloaded.getUserName(), isNull);
    });

    test('migrates legacy plaintext email and name out of SharedPreferences', () async {
      SharedPreferences.setMockInitialValues({
        'user_email': 'legacy@reweu.app',
        'user_name': 'Legacy Owner',
      });
      FlutterSecureStorage.setMockInitialValues({});

      final storage = await StorageService.init();
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('user_email'), isNull);
      expect(prefs.getString('user_name'), isNull);
      expect(storage.getUserEmail(), 'legacy@reweu.app');
      expect(storage.getUserName(), 'Legacy Owner');
    });
  });

  group('Refresh Token Rotation & Server Logout', () {
    test('silently refreshes token on 401 and retries original request', () async {
      SharedPreferences.setMockInitialValues({});
      FlutterSecureStorage.setMockInitialValues({});
      final storage = await StorageService.init();
      await storage.saveToken('expired-access');
      await storage.saveRefreshToken('valid-refresh');

      var expiredCalled = false;
      ApiService.onSessionExpired = () => expiredCalled = true;

      final adapter = FakeHttpAdapter((req) {
        if (req.path == '/api/auth/refresh') {
          expect(req.data, {'refreshToken': 'valid-refresh'});
          return jsonBody(envelope({
            'token': 'fresh-access',
            'refreshToken': 'rotated-refresh',
          }));
        }
        if (req.headers['Authorization'] == 'Bearer expired-access') {
          return jsonBody({'status': 401, 'message': 'Expired'}, status: 401);
        }
        if (req.headers['Authorization'] == 'Bearer fresh-access') {
          return jsonBody(envelope({'id': 9, 'code': 'INT-9'}));
        }
        return jsonBody({'status': 500}, status: 500);
      });

      final dio = Dio(BaseOptions(baseUrl: 'https://api.test'))..httpClientAdapter = adapter;
      final api = ApiService(storageService: storage, dioClient: dio);

      final detail = await api.getIncidentDetails(9);
      expect(detail['code'], 'INT-9');
      expect(expiredCalled, isFalse);
      expect(storage.token, 'fresh-access');
      expect(storage.refreshToken, 'rotated-refresh');
    });

    test('AuthRepository.logout revokes refresh token on server before clearing storage', () async {
      SharedPreferences.setMockInitialValues({});
      FlutterSecureStorage.setMockInitialValues({});
      final storage = await StorageService.init();
      await storage.saveToken('access-1');
      await storage.saveRefreshToken('refresh-to-revoke');

      final adapter = FakeHttpAdapter((_) => jsonBody(envelope(true)));
      final dio = Dio(BaseOptions(baseUrl: 'https://api.test'))..httpClientAdapter = adapter;
      final api = ApiService(storageService: storage, dioClient: dio);
      final authRepo = AuthRepository(apiService: api, storageService: storage);

      await authRepo.logout();

      expect(adapter.requests.any((r) => r.path == '/api/auth/logout'), isTrue);
      final logoutReq = adapter.requests.firstWhere((r) => r.path == '/api/auth/logout');
      expect(logoutReq.data, {'refreshToken': 'refresh-to-revoke'});
      expect(storage.hasToken, isFalse);
      expect(storage.refreshToken, isNull);
    });
  });
}
