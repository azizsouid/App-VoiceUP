import 'package:flutter/material.dart';
import '../models/user.dart';
import '../services/api_service.dart';
import '../config/api_config.dart';
import '../services/auth_service.dart';
import 'chat_page.dart';

/// Page for selecting friends to start a conversation with
class FriendsSelectionPage extends StatefulWidget {
  const FriendsSelectionPage({super.key});

  @override
  State<FriendsSelectionPage> createState() => _FriendsSelectionPageState();
}

class _FriendsSelectionPageState extends State<FriendsSelectionPage> {
  final ApiService _apiService = ApiConfig.createApiService();
  final AuthService _authService = AuthService(baseUrl: ApiConfig.baseUrl);
  
  List<User> _friends = [];
  final Set<String> _selectedFriendIds = {};
  bool _isLoading = true;
  bool _isCreatingConversation = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _loadFriends();
  }

  Future<void> _loadFriends() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final friends = await _apiService.contacts.getContacts();
      setState(() {
        _friends = friends;
        _isLoading = false;
      });
    } catch (e) {
      print('Error loading friends: $e');
      setState(() {
        _isLoading = false;
        _errorMessage = 'Failed to load friends: $e';
      });
    }
  }

  void _toggleFriendSelection(String friendId) {
    setState(() {
      if (_selectedFriendIds.contains(friendId)) {
        _selectedFriendIds.remove(friendId);
      } else {
        _selectedFriendIds.add(friendId);
      }
    });
  }

  Future<void> _createConversation() async {
    if (_selectedFriendIds.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please select at least one friend'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    setState(() {
      _isCreatingConversation = true;
    });

    try {
      // Get current user ID
      final currentUser = await _authService.getUserData();
      if (currentUser == null) {
        throw Exception('Not authenticated');
      }
      final currentUserId = currentUser['id'] as String;

      // Create participant list (current user + selected friends)
      final participantIds = [currentUserId, ..._selectedFriendIds];

      // Get user passwords for key encryption (from temporary storage)
      final userPassword = _authService.getTemporaryPassword();
      final userPasswords = <String, String>{};
      
      if (userPassword != null) {
        // For now, we'll use the current user's password for all participants
        // In production, each user would provide their own password
        userPasswords[currentUserId] = userPassword;
        // Note: In a real implementation, you'd need to get passwords from each user
        // For testing, we'll create the conversation without keys for now
      }

      // Create conversation
      final conversation = await _apiService.conversations.createConversation(
        participantIds: participantIds,
        title: null, // Will be auto-generated
      );

      // If we have password, try to create conversation keys
      if (userPassword != null && userPasswords.isNotEmpty) {
        try {
          // Note: This requires all participants' passwords
          // For testing, we'll skip this and use default encryption
          print('Note: Conversation keys not created (requires all participants\' passwords)');
        } catch (e) {
          print('Warning: Could not create conversation keys: $e');
        }
      }

      // Navigate to chat page
      if (mounted) {
        // Get the first selected friend for display (or use conversation title)
        final firstFriend = _friends.firstWhere(
          (f) => _selectedFriendIds.contains(f.id),
          orElse: () => _friends.first,
        );

        // Navigate to chat page
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(
            builder: (context) => ChatPage(
              conversation: conversation,
              otherUser: firstFriend, // For display purposes
            ),
          ),
        );
      }
    } catch (e) {
      print('Error creating conversation: $e');
      if (mounted) {
        setState(() {
          _isCreatingConversation = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to create conversation: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  String _getAvatarInitial(String name) {
    return name.isNotEmpty ? name[0].toUpperCase() : '?';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        elevation: 0,
        backgroundColor: const Color(0xFF1976D2),
        title: const Text(
          'Select Friends',
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
          ),
        ),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: Stack(
        children: [
          // Blue background shape
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: Container(
              height: 120,
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  colors: [Color(0xFF1976D2), Color(0xFF42A5F5)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
              ),
            ),
          ),
          // Friends list
          _isLoading
              ? const Center(
                  child: Padding(
                    padding: EdgeInsets.only(top: 100),
                    child: CircularProgressIndicator(),
                  ),
                )
              : _errorMessage != null
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24.0),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.error_outline,
                              size: 64,
                              color: Colors.red[700],
                            ),
                            const SizedBox(height: 16),
                            Text(
                              _errorMessage!,
                              style: TextStyle(
                                color: Colors.red[700],
                                fontSize: 14,
                              ),
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: 24),
                            ElevatedButton.icon(
                              onPressed: _loadFriends,
                              icon: const Icon(Icons.refresh),
                              label: const Text('Retry'),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFF1976D2),
                                foregroundColor: Colors.white,
                              ),
                            ),
                          ],
                        ),
                      ),
                    )
                  : _friends.isEmpty
                      ? const Center(
                          child: Padding(
                            padding: EdgeInsets.only(top: 100),
                            child: Text(
                              'No friends available',
                              style: TextStyle(
                                fontSize: 16,
                                color: Colors.grey,
                              ),
                            ),
                          ),
                        )
                      : Column(
                          children: [
                            const SizedBox(height: 20),
                            Expanded(
                              child: ListView.builder(
                                padding: const EdgeInsets.symmetric(horizontal: 16),
                                itemCount: _friends.length,
                                itemBuilder: (context, index) {
                                  final friend = _friends[index];
                                  final isSelected = _selectedFriendIds.contains(friend.id);

                                  return Container(
                                    margin: const EdgeInsets.only(bottom: 8),
                                    decoration: BoxDecoration(
                                      color: Colors.white,
                                      borderRadius: BorderRadius.circular(16),
                                      border: Border.all(
                                        color: isSelected
                                            ? const Color(0xFF1976D2)
                                            : Colors.grey.shade300,
                                        width: isSelected ? 2 : 1,
                                      ),
                                      boxShadow: [
                                        BoxShadow(
                                          color: Colors.blue.shade50,
                                          blurRadius: 8,
                                          offset: const Offset(0, 2),
                                        ),
                                      ],
                                    ),
                                    child: CheckboxListTile(
                                      value: isSelected,
                                      onChanged: (value) => _toggleFriendSelection(friend.id),
                                      title: Text(
                                        friend.displayName,
                                        style: const TextStyle(
                                          fontSize: 16,
                                          fontWeight: FontWeight.w600,
                                          color: Color(0xFF0D47A1),
                                        ),
                                      ),
                                      subtitle: friend.avatarUrl.isNotEmpty
                                          ? null
                                          : Text(
                                              friend.email ?? '',
                                              style: TextStyle(
                                                fontSize: 12,
                                                color: Colors.grey[600],
                                              ),
                                            ),
                                      secondary: Container(
                                        width: 48,
                                        height: 48,
                                        decoration: BoxDecoration(
                                          gradient: const LinearGradient(
                                            colors: [Color(0xFF1976D2), Color(0xFF64B5F6)],
                                            begin: Alignment.topLeft,
                                            end: Alignment.bottomRight,
                                          ),
                                          shape: BoxShape.circle,
                                        ),
                                        child: Center(
                                          child: Text(
                                            _getAvatarInitial(friend.displayName),
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontSize: 20,
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                        ),
                                      ),
                                      activeColor: const Color(0xFF1976D2),
                                    ),
                                  );
                                },
                              ),
                            ),
                            // Create conversation button
                            Container(
                              padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.grey.shade300,
                                    blurRadius: 4,
                                    offset: const Offset(0, -2),
                                  ),
                                ],
                              ),
                              child: SafeArea(
                                child: SizedBox(
                                  width: double.infinity,
                                  height: 52,
                                  child: ElevatedButton(
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: _selectedFriendIds.isEmpty
                                          ? Colors.grey
                                          : const Color(0xFF1976D2),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(16),
                                      ),
                                      elevation: 4,
                                    ),
                                    onPressed: _selectedFriendIds.isEmpty || _isCreatingConversation
                                        ? null
                                        : _createConversation,
                                    child: _isCreatingConversation
                                        ? const SizedBox(
                                            height: 20,
                                            width: 20,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                              valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                                            ),
                                          )
                                        : Text(
                                            _selectedFriendIds.length == 1
                                                ? 'Start Conversation'
                                                : 'Start Group Conversation (${_selectedFriendIds.length})',
                                            style: const TextStyle(
                                              fontSize: 16,
                                              fontWeight: FontWeight.w600,
                                              color: Colors.white,
                                            ),
                                          ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
        ],
      ),
    );
  }
}

