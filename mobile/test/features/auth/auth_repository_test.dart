import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:mobile/core/auth/token_store.dart';
import 'package:mobile/core/config/app_config.dart';
import 'package:mobile/features/auth/data/repository/auth_repository.dart';

class _FakeTokenStore extends TokenStore {
  String? written;
  bool cleared = false;

  @override
  Future<void> write(String token) async {
    written = token;
  }

  @override
  Future<void> clear() async {
    cleared = true;
  }
}

/// Captures the outgoing request and hands the encoded body to [respond].
class _FakeAdapter implements HttpClientAdapter {
  _FakeAdapter(this.respond);

  final Future<ResponseBody> Function(String? body) respond;
  RequestOptions? lastRequest;
  String? lastBody;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    String? body;
    if (requestStream != null) {
      final buffer = <int>[];
      await for (final chunk in requestStream) {
        buffer.addAll(chunk);
      }
      body = utf8.decode(buffer);
    }

    lastRequest = options;
    lastBody = body;
    return respond(body);
  }

  @override
  void close({bool force = false}) {}
}

ResponseBody _json(Object? body, {int status = 200}) => ResponseBody.fromString(
  jsonEncode(body),
  status,
  headers: {
    Headers.contentTypeHeader: [Headers.jsonContentType],
  },
);

AuthRepository _repo(_FakeAdapter adapter, TokenStore store) => AuthRepository(
  Dio(BaseOptions(baseUrl: AppConfig.apiBaseUrl))..httpClientAdapter = adapter,
  store,
);

void main() {
  test('UT-MOB-AUTH-REPO-001 posts credentials to /api/auth/login and stores the session token', () async {
    final store = _FakeTokenStore();
    final adapter = _FakeAdapter(
      (_) async => _json({
        'token': 'tok-123',
        'expires_at': '2026-10-21T12:00:00.000Z',
        'user': {'user_id': 'u1', 'username': 'test_owner', 'role': 'OWNER'},
      }),
    );
    final repo = _repo(adapter, store);

    final token = await repo.login(
      username: 'test_owner',
      password: 'Password123!',
    );

    expect(token, 'tok-123');
    expect(store.written, 'tok-123');

    final request = adapter.lastRequest!;
    expect(request.method, 'POST');
    expect(request.uri.toString(), 'http://localhost:3000/api/auth/login');
    expect(jsonDecode(adapter.lastBody!), {
      'username': 'test_owner',
      'password': 'Password123!',
    });
  });

  test('UT-MOB-AUTH-REPO-007 includes X-Action-Pin header when pin is provided during login', () async {
    final store = _FakeTokenStore();
    final adapter = _FakeAdapter(
      (_) async => _json({
        'token': 'super-tok-123',
        'expires_at': '2026-10-21T12:00:00.000Z',
        'user': {
          'user_id': 'u_admin',
          'username': 'admin',
          'role': 'SUPERADMIN',
        },
      }),
    );
    final repo = _repo(adapter, store);

    final token = await repo.login(
      username: 'admin',
      password: 'Password123!',
      pin: '1234',
    );

    expect(token, 'super-tok-123');
    final request = adapter.lastRequest!;
    expect(request.headers['X-Action-Pin'], '1234');
  });

  test(
    'UT-MOB-AUTH-REPO-008 a 401 with PIN_REQUIRED becomes pinRequired failure',
    () async {
      final store = _FakeTokenStore();
      final adapter = _FakeAdapter(
        (_) async => _json({
          'code': 'PIN_REQUIRED',
          'message': 'Enter your PIN to sign in.',
        }, status: 401),
      );
      final repo = _repo(adapter, store);

      try {
        await repo.login(username: 'admin', password: 'Password123!');
        fail('Expected an AuthException.');
      } on AuthException catch (e) {
        expect(e.kind, AuthFailure.pinRequired);
        expect(e.message, 'Enter your PIN to sign in.');
      }
      expect(store.written, isNull);
    },
  );

  test(
    'UT-MOB-AUTH-REPO-009 a 401 with INVALID_PIN becomes invalidPin failure',
    () async {
      final store = _FakeTokenStore();
      final adapter = _FakeAdapter(
        (_) async => _json({
          'code': 'INVALID_PIN',
          'message': 'Incorrect PIN.',
        }, status: 401),
      );
      final repo = _repo(adapter, store);

      try {
        await repo.login(
          username: 'admin',
          password: 'Password123!',
          pin: '0000',
        );
        fail('Expected an AuthException.');
      } on AuthException catch (e) {
        expect(e.kind, AuthFailure.invalidPin);
        expect(e.message, 'Incorrect PIN.');
      }
      expect(store.written, isNull);
    },
  );

  test('UT-MOB-AUTH-REPO-010 a 403 with PIN_SETUP_REQUIRED becomes pinSetupRequired failure', () async {
    final store = _FakeTokenStore();
    final adapter = _FakeAdapter(
      (_) async => _json({
        'code': 'PIN_SETUP_REQUIRED',
        'message': 'Set up your 4-digit PIN to finish signing in.',
      }, status: 403),
    );
    final repo = _repo(adapter, store);

    try {
      await repo.login(username: 'admin', password: 'Password123!');
      fail('Expected an AuthException.');
    } on AuthException catch (e) {
      expect(e.kind, AuthFailure.pinSetupRequired);
      expect(e.message, contains('web dashboard'));
    }
    expect(store.written, isNull);
  });

  test('UT-MOB-AUTH-REPO-002 a 401 becomes an invalidCredentials failure with the server message', () async {
    final store = _FakeTokenStore();
    final adapter = _FakeAdapter(
      (_) async => _json({
        'code': 'INVALID_CREDENTIALS',
        'message': 'Invalid username or password.',
      }, status: 401),
    );
    final repo = _repo(adapter, store);

    try {
      await repo.login(username: 'test_owner', password: 'wrong');
      fail('Expected an AuthException.');
    } on AuthException catch (e) {
      expect(e.kind, AuthFailure.invalidCredentials);
      expect(e.message, 'Invalid username or password.');
    }
    expect(store.written, isNull);
  });

  test(
    'UT-MOB-AUTH-REPO-003 a connection failure becomes a network failure',
    () async {
      final store = _FakeTokenStore();
      final adapter = _FakeAdapter((_) async {
        throw DioException.connectionError(
          requestOptions: RequestOptions(
            baseUrl: AppConfig.apiBaseUrl,
            path: '/auth/login',
          ),
          reason: 'Connection refused',
        );
      });
      final repo = _repo(adapter, store);

      try {
        await repo.login(username: 'test_owner', password: 'Password123!');
        fail('Expected an AuthException.');
      } on AuthException catch (e) {
        expect(e.kind, AuthFailure.network);
      }
      expect(store.written, isNull);
    },
  );

  test('UT-MOB-AUTH-REPO-004 a success payload without a token becomes an unexpected failure', () async {
    final store = _FakeTokenStore();
    final adapter = _FakeAdapter(
      (_) async => _json({'expires_at': '2026-10-21T12:00:00.000Z'}),
    );
    final repo = _repo(adapter, store);

    try {
      await repo.login(username: 'test_owner', password: 'Password123!');
      fail('Expected an AuthException.');
    } on AuthException catch (e) {
      expect(e.kind, AuthFailure.unexpected);
      expect(e.message, 'Server response did not include a token.');
    }
    expect(store.written, isNull);
  });

  test('UT-MOB-AUTH-REPO-005 logout ends the server session with the token and clears the store', () async {
    final store = _FakeTokenStore();
    final adapter = _FakeAdapter((_) async => ResponseBody.fromString('', 204));
    final repo = _repo(adapter, store);

    await repo.logout('tok-123');

    final request = adapter.lastRequest!;
    expect(request.method, 'POST');
    expect(request.uri.toString(), 'http://localhost:3000/api/auth/logout');
    expect(request.headers['Authorization'], 'Bearer tok-123');
    expect(store.cleared, isTrue);
  });

  test('UT-MOB-AUTH-REPO-006 logout still clears the store when the server is unreachable', () async {
    final store = _FakeTokenStore();
    final adapter = _FakeAdapter((_) async {
      throw DioException.connectionError(
        requestOptions: RequestOptions(
          baseUrl: AppConfig.apiBaseUrl,
          path: '/auth/logout',
        ),
        reason: 'Connection refused',
      );
    });
    final repo = _repo(adapter, store);

    await repo.logout('tok-123');

    expect(store.cleared, isTrue);
  });

  test(
    'UT-MOB-AUTH-REPO-007 RECIPE_MANAGER login is blocked with unauthorizedRole and session is not stored',
    () async {
      final store = _FakeTokenStore();
      var callCount = 0;
      late _FakeAdapter adapter;
      adapter = _FakeAdapter((_) async {
        callCount++;
        if (adapter.lastRequest?.path.endsWith('/auth/logout') == true) {
          return ResponseBody.fromString('', 204);
        }
        return _json({
          'token': 'rm-tok',
          'user': {'user_id': 'u-rm', 'role': 'RECIPE_MANAGER'},
        });
      });
      final repo = _repo(adapter, store);

      try {
        await repo.login(username: 'recipe_mgr', password: 'Password123!');
        fail('Expected an AuthException.');
      } on AuthException catch (e) {
        expect(e.kind, AuthFailure.unauthorizedRole);
      }

      expect(callCount, 2);
      expect(adapter.lastRequest?.path, endsWith('/auth/logout'));
      expect(store.written, isNull);
      expect(store.cleared, isTrue);
      expect(repo.cachedRole, isNull);
    },
  );
}
