import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../database/database_helper.dart';
import '../models/user_model.dart';

class AuthProvider with ChangeNotifier {
  UserModel? _currentUser;
  bool _isLoading = false;
  String? _error;

  UserModel? get currentUser => _currentUser;
  bool get isLoading => _isLoading;
  String? get error => _error;
  bool get isAuthenticated => _currentUser != null;

  final DatabaseHelper _dbHelper = DatabaseHelper();

  /// Uygulama başladığında mevcut oturumu kontrol eder.
  Future<void> checkAuthStatus() async {
    _isLoading = true;
    notifyListeners();

    try {
      final prefs = await SharedPreferences.getInstance();
      final userId = prefs.getInt('userId');

      if (userId != null) {
        _currentUser = await _dbHelper.getUserById(userId);
      }
    } catch (e) {
      _error = e.toString();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Yeni kullanıcı kaydı oluşturur.
  Future<bool> register(String username, String email, String password, String fullName) async {
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      final newUser = UserModel(
        username: username,
        email: email,
        password: password,
        fullName: fullName,
      );

      final id = await _dbHelper.insertUser(newUser);
      
      if (id > 0) {
        // Kayıt başarılı, login işlemini isLoading durumunu bozmadan yap
        return await _internalLogin(email, password);
      }
      return false;
    } catch (e) {
      if (e.toString().contains('UNIQUE constraint failed')) {
        _error = 'Bu kullanıcı adı veya e-posta zaten kullanımda.';
      } else {
        _error = 'Kayıt sırasında bir hata oluştu.';
      }
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Kullanıcı girişi yapar.
  Future<bool> login(String email, String password) async {
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      return await _internalLogin(email, password);
    } catch (e) {
      _error = 'Giriş sırasında bir hata oluştu.';
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// İç login fonksiyonu - loading durumunu yönetmez, sadece işi yapar.
  Future<bool> _internalLogin(String email, String password) async {
    final user = await _dbHelper.getUserByEmail(email);

    if (user != null && user.password == password) {
      _currentUser = user;
      
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt('userId', user.id!);
      
      return true;
    } else {
      _error = 'E-posta veya şifre hatalı.';
      return false;
    }
  }

  /// Oturumu kapatır.
  Future<void> logout() async {
    _currentUser = null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('userId');
    notifyListeners();
  }
}
