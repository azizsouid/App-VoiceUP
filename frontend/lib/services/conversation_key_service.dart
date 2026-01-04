import 'dart:convert';
import 'package:http/http.dart' as http;
import 'auth_service.dart';

/// Service for managing conversation encryption keys
class ConversationKeyService {
  final String baseUrl;
  final AuthService authService;
  
  ConversationKeyService({
    required this.baseUrl,
    required this.authService,
  });
  
  /// Get the decrypted conversation key for the current user
  /// Requires the user's password to decrypt the key
  Future<String?> getConversationKey(String conversationId, String userPassword) async {
    try {
      final token = await authService.getToken();
      if (token == null) {
        throw Exception('Not authenticated');
      }
      
      final response = await http.post(
        Uri.parse('$baseUrl/api/conversations/$conversationId/key'),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
        body: jsonEncode({
          'password': userPassword,
        }),
      );
      
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        return data['conversationKey'] as String?;
      } else {
        final error = jsonDecode(response.body);
        throw Exception(error['error'] ?? 'Failed to get conversation key');
      }
    } catch (e) {
      print('Error getting conversation key: $e');
      return null;
    }
  }
}

