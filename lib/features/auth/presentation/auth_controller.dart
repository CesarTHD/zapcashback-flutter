import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/auth_repository.dart';
import '../data/session_storage.dart';
import '../domain/auth_session.dart';

enum AuthStatus { unknown, authenticated, unauthenticated }

class AuthState {
  const AuthState._(this.status, {this.session, this.message});

  const AuthState.unknown() : this._(AuthStatus.unknown);
  const AuthState.authenticated(AuthSession session) : this._(AuthStatus.authenticated, session: session);
  const AuthState.unauthenticated({String? message}) : this._(AuthStatus.unauthenticated, message: message);

  final AuthStatus status;
  final AuthSession? session;

  /// Aviso exibido no login (ex.: sessão expirada).
  final String? message;

  AuthUser? get user => session?.user;
}

final authRepositoryProvider = Provider<AuthRepository>((ref) => AuthRepository());
final sessionStorageProvider = Provider<SessionStorage>((ref) => SecureSessionStorage());

final authControllerProvider = NotifierProvider<AuthController, AuthState>(AuthController.new);

class AuthController extends Notifier<AuthState> {
  Future<AuthSession?>? _refreshing;
  bool _persist = true;

  AuthRepository get _repository => ref.read(authRepositoryProvider);
  SessionStorage get _storage => ref.read(sessionStorageProvider);

  @override
  AuthState build() {
    Future.microtask(_restore);
    return const AuthState.unknown();
  }

  Future<void> _restore() async {
    final saved = await _storage.read();
    if (saved == null) {
      state = const AuthState.unauthenticated();
      return;
    }
    state = AuthState.authenticated(saved);
    if (saved.expiresSoon()) await _refresh(saved);
  }

  Future<void> login(String username, String password, {bool remember = true}) async {
    final session = await _repository.signIn(username, password);
    _persist = remember;
    if (remember) {
      await _storage.write(session);
    } else {
      await _storage.clear();
    }
    state = AuthState.authenticated(session);
  }

  Future<void> logout() async {
    final session = state.session;
    state = const AuthState.unauthenticated();
    await _storage.clear();
    if (session != null) await _repository.signOut(session.accessToken);
  }

  /// Token válido para a API SAT, renovado se estiver perto de expirar.
  Future<String?> validAccessToken() async {
    final session = state.session;
    if (session == null) return null;
    if (!session.expiresSoon()) return session.accessToken;
    return (await _refresh(session))?.accessToken ?? state.session?.accessToken;
  }

  /// Chamado quando a API responde 401: tenta renovar uma vez; se falhar, encerra a sessão.
  Future<String?> recoverFromUnauthorized(String rejectedToken) async {
    final session = state.session;
    if (session == null) return null;
    if (session.accessToken != rejectedToken) return session.accessToken;
    final renewed = await _refresh(session);
    if (renewed == null) await expire();
    return renewed?.accessToken;
  }

  Future<void> expire() async {
    if (state.status != AuthStatus.authenticated) return;
    state = const AuthState.unauthenticated(message: 'Sua sessão expirou. Entre novamente.');
    await _storage.clear();
  }

  /// Uma única renovação por vez; chamadas simultâneas aguardam o mesmo resultado.
  Future<AuthSession?> _refresh(AuthSession current) {
    return _refreshing ??= () async {
      try {
        final renewed = await _repository.refresh(current.refreshToken);
        if (state.session?.refreshToken != current.refreshToken) return state.session;
        if (_persist) await _storage.write(renewed);
        state = AuthState.authenticated(renewed);
        return renewed;
      } on AuthException catch (error) {
        // Sem rede, mantém a sessão; as chamadas à API mostrarão a indisponibilidade.
        if (error.network) return null;
        await expire();
        return null;
      } finally {
        _refreshing = null;
      }
    }();
  }
}
