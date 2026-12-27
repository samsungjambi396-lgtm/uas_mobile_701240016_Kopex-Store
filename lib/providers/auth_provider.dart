import 'package:flutter/foundation.dart';

import '../core/api_client.dart';
import '../models.dart';

enum AuthStatus { initial, authenticated, unauthenticated }

/// Menjaga sesi login dan menjadi satu-satunya pemilik state autentikasi.
class AuthProvider extends ChangeNotifier {
  AuthProvider(this._api);

  final ApiClient _api;

  AuthStatus _status = AuthStatus.initial;
  AuthStatus get status => _status;

  User? _user;
  User? get user => _user;

  bool _isLoading = false;
  bool get isLoading => _isLoading;

  String? _message;
  String? get message => _message;

  Map<String, String> _fieldErrors = <String, String>{};
  Map<String, String> get fieldErrors => Map<String, String>.unmodifiable(
        _fieldErrors,
      );

  bool get isAuthenticated => _status == AuthStatus.authenticated;

  /// Dipanggil sekali saat aplikasi dibuka.
  Future<void> restoreSession() async {
    _update(loading: true);
    try {
      if (!await _api.tokenStorage.hasToken()) {
        _reset(status: AuthStatus.unauthenticated);
        return;
      }
      _user = await _api.me();
      _status = AuthStatus.authenticated;
      _message = null;
      _fieldErrors = <String, String>{};
      _update(loading: false);
    } on ApiException catch (error) {
      if (error.isUnauthorized ||
          error.kind == ApiExceptionKind.forbidden ||
          error.kind == ApiExceptionKind.notFound) {
        await _clearToken();
      }
      _reset(status: AuthStatus.unauthenticated, message: error.message);
    } catch (_) {
      _reset(
        status: AuthStatus.unauthenticated,
        message: 'Gagal memulihkan sesi. Silakan masuk kembali.',
      );
    }
  }

  Future<bool> login({required String email, required String password}) =>
      _authenticate(
        () => _api.login(email: email, password: password),
      );

  Future<bool> register({
    required String name,
    required String email,
    required String phone,
    required String password,
  }) =>
      _authenticate(
        () => _api.register(
          name: name,
          email: email,
          phone: phone,
          password: password,
        ),
      );

  Future<bool> _authenticate(Future<AuthResult> Function() run) async {
    _update(loading: true, clearFieldErrors: true);
    try {
      final AuthResult result = await run();
      if (result.token.isEmpty) {
        throw const ApiException(
          kind: ApiExceptionKind.unknown,
          message: 'Server tidak mengembalikan token.',
        );
      }
      await _api.tokenStorage.saveToken(result.token);

      User user = result.user;
      if (user.email.isEmpty) {
        try {
          user = await _api.me();
        } catch (_) {
          // Token tersimpan; data user bisa diambil saat sesi dipulihkan.
        }
      }

      _user = user;
      _status = AuthStatus.authenticated;
      _message = null;
      _fieldErrors = <String, String>{};
      _update(loading: false);
      return true;
    } on ApiException catch (error) {
      _reset(
        status: AuthStatus.unauthenticated,
        message: error.message,
        fieldErrors: Map<String, String>.from(error.fieldErrors),
      );
      return false;
    } catch (_) {
      _reset(
        status: AuthStatus.unauthenticated,
        message: 'Tidak dapat terhubung ke server. Coba lagi.',
      );
      return false;
    }
  }

  Future<void> logout() async {
    _update(loading: true);
    await _api.logout();
    await _clearToken();
    _reset(status: AuthStatus.unauthenticated);
  }

  /// Simpan nomor HP ke profil (dipakai setelah checkout agar prefill konsisten).
  Future<void> syncPhone(String phone) async {
    final String clean = phone.trim();
    if (clean.isEmpty || _user?.phone == clean) return;
    try {
      _user = await _api.updatePhone(clean);
      notifyListeners();
    } catch (_) {
      // Best-effort: checkout tetap berhasil walau sinkron profil gagal.
    }
  }

  /// Dipanggil ketika ApiClient mendeteksi 401 di request mana pun.
  void expireSession() {
    if (_status == AuthStatus.unauthenticated) return;
    _clearToken();
    _reset(
      status: AuthStatus.unauthenticated,
      message: 'Sesi berakhir. Silakan masuk kembali.',
    );
  }

  Future<void> _clearToken() async {
    try {
      await _api.tokenStorage.deleteToken();
    } catch (_) {
      // Token lokal gagal dihapus; status tetap tidak terautentikasi.
    }
  }

  void _reset({
    required AuthStatus status,
    String? message,
    Map<String, String>? fieldErrors,
  }) {
    _status = status;
    _user = null;
    _message = message;
    _fieldErrors = fieldErrors ?? <String, String>{};
    _isLoading = false;
    notifyListeners();
  }

  void _update({bool? loading, bool clearFieldErrors = false}) {
    if (loading != null) _isLoading = loading;
    if (clearFieldErrors) _fieldErrors = <String, String>{};
    notifyListeners();
  }
}
