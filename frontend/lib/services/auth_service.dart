import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:jwt_decoder/jwt_decoder.dart';
import '../config/api_config.dart';

/// Service for handling authentication
class AuthService {
  static const String _tokenKey = 'auth_token';
  static const String _userKey = 'user_data';
  
  final String baseUrl;
  
  // Temporary storage of password in memory (for decrypting conversation keys)
  // In production, use a more secure approach (e.g., key derivation, secure storage)
  String? _temporaryPassword;
  
  AuthService({required this.baseUrl});
  
  /// Store password temporarily in memory (for decrypting conversation keys)
  /// WARNING: This is stored in plain text in memory. For production, use secure key derivation.
  void setTemporaryPassword(String password) {
    _temporaryPassword = password;
  }
  
  /// Get the temporarily stored password
  String? getTemporaryPassword() {
    return _temporaryPassword;
  }
  
  /// Clear the temporarily stored password
  void clearTemporaryPassword() {
    _temporaryPassword = null;
  }
  
  /// Register a new user
  Future<AuthResult> register({
    required String email,
    required String password,
    required String name,
    String? avatarUrl,
  }) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/api/auth/register'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'email': email,
          'password': password,
          'name': name,
          if (avatarUrl != null) 'avatarUrl': avatarUrl,
        }),
      );
      
      if (response.statusCode == 201) {
        final data = jsonDecode(response.body);
        await _saveAuthData(data['token'], data['user']);
        // Store password temporarily for decrypting conversation keys
        setTemporaryPassword(password);
        return AuthResult.success(token: data['token'], user: data['user']);
      } else {
        final error = jsonDecode(response.body);
        return AuthResult.failure(error['error'] ?? 'Registration failed');
      }
    } catch (e) {
      return AuthResult.failure('Network error: $e');
    }
  }
  
  /// Login with email and password
  Future<AuthResult> login({
    required String email,
    required String password,
  }) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/api/auth/login'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'email': email,
          'password': password,
        }),
      );
      
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        await _saveAuthData(data['token'], data['user']);
        // Store password temporarily for decrypting conversation keys
        setTemporaryPassword(password);
        return AuthResult.success(token: data['token'], user: data['user']);
      } else {
        final error = jsonDecode(response.body);
        return AuthResult.failure(error['error'] ?? 'Login failed');
      }
    } catch (e) {
      return AuthResult.failure('Network error: $e');
    }
  }
  
  /// Get current authenticated user
  Future<Map<String, dynamic>?> getCurrentUser() async {
    final token = await getToken();
    if (token == null) return null;
    
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/api/auth/me'),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
      );
      
      if (response.statusCode == 200) {
        return jsonDecode(response.body);
      }
    } catch (e) {
      print('Error getting current user: $e');
    }
    return null;
  }
  
  /// Check if user is authenticated
  Future<bool> isAuthenticated() async {
    final token = await getToken();
    if (token == null) return false;
    
    // Check if token is expired
    try {
      if (JwtDecoder.isExpired(token)) {
        await logout();
        return false;
      }
      return true;
    } catch (e) {
      return false;
    }
  }
  
  /// Get stored auth token
  Future<String?> getToken() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_tokenKey);
  }
  
  /// Get stored user data
  Future<Map<String, dynamic>?> getUserData() async {
    final prefs = await SharedPreferences.getInstance();
    final userJson = prefs.getString(_userKey);
    if (userJson != null) {
      return jsonDecode(userJson);
    }
    return null;
  }
  
  /// Save auth data to local storage
  Future<void> _saveAuthData(String token, Map<String, dynamic> user) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_tokenKey, token);
    await prefs.setString(_userKey, jsonEncode(user));
    
    // Update global config
    ApiConfig.authToken = token;
    ApiConfig.userId = user['id'];
  }
  
  /// Logout and clear stored data
  Future<void> logout() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_tokenKey);
    await prefs.remove(_userKey);
    
    // Clear temporary password
    clearTemporaryPassword();
    
    // Clear global config
    ApiConfig.authToken = null;
    ApiConfig.userId = null;
  }
  
  /// Get user ID from token
  String? getUserIdFromToken(String token) {
    try {
      final decoded = JwtDecoder.decode(token);
      return decoded['user_id'] as String?;
    } catch (e) {
      return null;
    }
  }
}

/// Result class for authentication operations
class AuthResult {
  final bool success;
  final String? error;
  final String? token;
  final Map<String, dynamic>? user;
  
  AuthResult.success({required this.token, required this.user})
      : success = true,
        error = null;
  
  AuthResult.failure(this.error)
      : success = false,
        token = null,
        user = null;
}

