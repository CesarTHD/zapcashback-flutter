import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sat_cashback/core/router/app_router.dart';
import 'package:sat_cashback/features/access/sat_access.dart';
import 'package:sat_cashback/features/auth/data/auth_repository.dart';
import 'package:sat_cashback/features/auth/data/session_storage.dart';
import 'package:sat_cashback/features/auth/domain/auth_session.dart';
import 'package:sat_cashback/features/auth/presentation/auth_controller.dart';

AuthSession _session(String token, {Duration expiresIn = const Duration(hours: 1)}) => AuthSession(
      accessToken: token,
      refreshToken: 'refresh-$token',
      expiresAt: DateTime.now().add(expiresIn),
      user: const AuthUser(id: 'u1', email: 'operador@app.local'),
    );

class _FakeRepository extends AuthRepository {
  _FakeRepository() : super(dio: Dio());

  int refreshCalls = 0;
  String? lastEmail;
  AuthException? refreshError;

  @override
  Future<AuthSession> signIn(String username, String password) async {
    lastEmail = AuthRepository.emailFor(username);
    if (password != 'certa') throw const AuthException('Usuário ou senha inválidos.');
    return _session('novo');
  }

  @override
  Future<AuthSession> refresh(String refreshToken) async {
    refreshCalls++;
    await Future<void>.delayed(const Duration(milliseconds: 10));
    if (refreshError != null) throw refreshError!;
    return _session('renovado');
  }

  @override
  Future<void> signOut(String accessToken) async {}
}

Future<ProviderContainer> _container(_FakeRepository repository, SessionStorage storage) async {
  final container = ProviderContainer(overrides: [
    authRepositoryProvider.overrideWithValue(repository),
    sessionStorageProvider.overrideWithValue(storage),
  ]);
  container.read(authControllerProvider);
  await Future<void>.delayed(Duration.zero);
  await Future<void>.delayed(const Duration(milliseconds: 30));
  return container;
}

void main() {
  test('sessão a partir da resposta do Supabase Auth', () {
    final session = AuthSession.fromTokenResponse({
      'access_token': 'a',
      'refresh_token': 'r',
      'expires_at': 2000000000,
      'user': {'id': 'abc', 'email': 'x@y.z'},
    });
    expect(session.expiresAt, DateTime.fromMillisecondsSinceEpoch(2000000000 * 1000));
    expect(session.user.id, 'abc');
    expect(AuthSession.fromJson(session.toJson()).accessToken, 'a');
    expect(_session('t', expiresIn: const Duration(seconds: 30)).expiresSoon(), isTrue);
    expect(_session('t').expiresSoon(), isFalse);
  });

  test('usuário sem @ usa o domínio app.local, como no React', () {
    expect(AuthRepository.emailFor('caixa1'), 'caixa1@app.local');
    expect(AuthRepository.emailFor(' gerente@loja.com '), 'gerente@loja.com');
  });

  test('login persiste a sessão somente com "Lembrar de mim"', () async {
    final storage = MemorySessionStorage();
    final repository = _FakeRepository();
    final container = await _container(repository, storage);
    expect(container.read(authControllerProvider).status, AuthStatus.unauthenticated);

    await expectLater(container.read(authControllerProvider.notifier).login('caixa', 'errada'), throwsA(isA<AuthException>()));

    await container.read(authControllerProvider.notifier).login('caixa', 'certa', remember: false);
    expect(repository.lastEmail, 'caixa@app.local');
    expect(container.read(authControllerProvider).status, AuthStatus.authenticated);
    expect(await storage.read(), isNull);

    await container.read(authControllerProvider.notifier).login('caixa', 'certa');
    expect((await storage.read())?.accessToken, 'novo');

    await container.read(authControllerProvider.notifier).logout();
    expect(container.read(authControllerProvider).status, AuthStatus.unauthenticated);
    expect(await storage.read(), isNull);
  });

  test('restaura sessão salva e renova uma única vez para chamadas simultâneas', () async {
    final storage = MemorySessionStorage();
    await storage.write(_session('antigo', expiresIn: const Duration(hours: 1)));
    final repository = _FakeRepository();
    final container = await _container(repository, storage);
    final controller = container.read(authControllerProvider.notifier);
    expect(await controller.validAccessToken(), 'antigo');

    final results = await Future.wait([
      controller.recoverFromUnauthorized('antigo'),
      controller.recoverFromUnauthorized('antigo'),
    ]);
    expect(results, ['renovado', 'renovado']);
    expect(repository.refreshCalls, 1);
    expect((await storage.read())?.accessToken, 'renovado');
  });

  test('refresh token rejeitado encerra a sessão com aviso', () async {
    final storage = MemorySessionStorage();
    await storage.write(_session('vencido', expiresIn: const Duration(seconds: -10)));
    final repository = _FakeRepository()..refreshError = const AuthException('Sua sessão expirou. Entre novamente.');
    final container = await _container(repository, storage);
    final state = container.read(authControllerProvider);
    expect(state.status, AuthStatus.unauthenticated);
    expect(state.message, contains('expirou'));
    expect(await storage.read(), isNull);
  });

  test('falha de rede na renovação mantém a sessão', () async {
    final storage = MemorySessionStorage();
    await storage.write(_session('offline', expiresIn: const Duration(seconds: -10)));
    final repository = _FakeRepository()..refreshError = const AuthException('sem rede', network: true);
    final container = await _container(repository, storage);
    expect(container.read(authControllerProvider).status, AuthStatus.authenticated);
  });

  group('redirecionamento de rotas protegidas', () {
    test('sessão desconhecida aguarda na splash', () {
      expect(authRedirect(AuthStatus.unknown, Uri.parse('/contacts/5')), '/splash?from=%2Fcontacts%2F5');
      expect(authRedirect(AuthStatus.unknown, Uri.parse('/splash?from=%2Fcashback')), isNull);
    });

    test('sem sessão vai para o login preservando o destino', () {
      expect(authRedirect(AuthStatus.unauthenticated, Uri.parse('/cashback?customer=7')), '/login?from=%2Fcashback%3Fcustomer%3D7');
      expect(authRedirect(AuthStatus.unauthenticated, Uri.parse('/splash?from=%2Fdashboard')), '/login?from=%2Fdashboard');
      expect(authRedirect(AuthStatus.unauthenticated, Uri.parse('/login')), isNull);
    });

    test('com sessão sai do login para o destino ou dashboard', () {
      expect(authRedirect(AuthStatus.authenticated, Uri.parse('/login?from=%2Fcontacts%2F9')), '/contacts/9');
      expect(authRedirect(AuthStatus.authenticated, Uri.parse('/login')), '/dashboard');
      expect(authRedirect(AuthStatus.authenticated, Uri.parse('/login?from=https%3A%2F%2Fevil.example')), '/dashboard');
      expect(authRedirect(AuthStatus.authenticated, Uri.parse('/settings')), isNull);
    });
  });

  test('permissões derivadas de /sat/access', () {
    final admin = SatAccess.fromJson({'role': 'admin', 'branches': null, 'erpWrite': true});
    expect(admin.isNetworkAdmin, isTrue);
    expect(admin.canWriteErp, isTrue);
    expect(admin.branchesLabel, 'Toda a rede');

    final operator = SatAccess.fromJson({'role': 'operator', 'branches': [1, 2], 'erpWrite': false});
    expect(operator.canOperate, isTrue);
    expect(operator.canWriteErp, isFalse);
    expect(operator.isAdmin, isFalse);
    expect(operator.branchesLabel, 'Filial 1, Filial 2');

    final branchAdmin = SatAccess.fromJson({'role': 'admin', 'branches': [3], 'erpWrite': true});
    expect(branchAdmin.isNetworkAdmin, isFalse);

    final reader = SatAccess.fromJson({'role': 'reader', 'branches': null});
    expect(reader.canOperate, isFalse);
  });
}
