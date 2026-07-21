import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/user_provider.dart';
import '../services/api_service.dart';
import '../services/encryption_service.dart';
import '../theme/app_theme.dart';
import 'dart:convert';
import 'dart:typed_data';

class DiscussionsListScreen extends StatefulWidget {
  const DiscussionsListScreen({super.key});

  @override
  State<DiscussionsListScreen> createState() => _DiscussionsListScreenState();
}

class _DiscussionsListScreenState extends State<DiscussionsListScreen> {
  final ApiService _apiService = ApiService();
  final EncryptionService _encryptionService = EncryptionService();
  List<dynamic> _discussions = [];
  bool _isLoading = true;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _loadDiscussions();
  }

  Future<void> _loadDiscussions() async {
    if (!mounted) return;
    try {
      final userProvider = Provider.of<UserProvider>(context, listen: false);
      final orgId = userProvider.currentOrganisationId;
      if (orgId == null) {
        throw Exception('Pas d\'organisation sélectionnée');
      }
      final discussions = await _apiService.getDiscussions(orgId);
      if (!mounted) return;
      setState(() {
        _discussions = discussions;
        _isLoading = false;
        _errorMessage = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Impossible de charger les discussions: $e';
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: AppBar(
        title: const Text(
          'DISCUSSIONS',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w900,
            letterSpacing: 1.2,
          ),
        ),
        actions: [
          IconButton(
            onPressed: () => _showCreateDialog(),
            icon: const Icon(Icons.add_rounded),
          ),
          IconButton(
            onPressed: _loadDiscussions,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _errorMessage != null
          ? Center(child: Text(_errorMessage!))
          : _discussions.isEmpty
          ? const Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.chat_bubble_outline_rounded, size: 64),
                  SizedBox(height: 16),
                  Text('Aucune discussion'),
                ],
              ),
            )
          : ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: _discussions.length,
              itemBuilder: (context, index) {
                final discussion = _discussions[index];
                return Card(
                  child: ListTile(
                    leading: const Icon(Icons.forum_rounded),
                    title: Text(discussion['titre'] ?? 'Sans titre'),
                    subtitle: Text(
                      'Créée le ${_formatDate(discussion['dateCreation'])}',
                    ),
                    onTap: () {
                      final userProvider = Provider.of<UserProvider>(
                        context,
                        listen: false,
                      );
                      final orgId = userProvider.currentOrganisationId;
                      if (orgId == null) return;
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => DiscussionDetailScreen(
                            organisationId: orgId,
                            discussionId: discussion['id'],
                          ),
                        ),
                      );
                    },
                  ),
                );
              },
            ),
    );
  }

  void _showCreateDialog() {
    final TextEditingController titleController = TextEditingController();
    final scaffoldMessenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Nouvelle discussion'),
        content: TextField(
          controller: titleController,
          decoration: const InputDecoration(labelText: 'Titre'),
        ),
        actions: [
          TextButton(
            onPressed: () => navigator.pop(),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () async {
              if (titleController.text.isNotEmpty) {
                try {
                  final userProvider = Provider.of<UserProvider>(
                    context,
                    listen: false,
                  );
                  final orgId = userProvider.currentOrganisationId;

                  if (orgId == null) {
                    throw Exception('Pas d\'organisation sélectionnée');
                  }

                  await _apiService.createDiscussion(
                    organisationId: orgId,
                    titre: titleController.text,
                  );

                  if (!mounted) return;
                  navigator.pop();
                  _loadDiscussions();
                } catch (e) {
                  if (!mounted) return;
                  scaffoldMessenger.showSnackBar(
                    SnackBar(content: Text('Erreur: $e')),
                  );
                }
              }
            },
            child: const Text('Créer'),
          ),
        ],
      ),
    );
  }

  String _formatDate(String? dateStr) {
    if (dateStr == null) return 'Date inconnue';
    try {
      final date = DateTime.parse(dateStr);
      return '${date.day}/${date.month}/${date.year} à ${date.hour}:${date.minute.toString().padLeft(2, '0')}';
    } catch (_) {
      return dateStr;
    }
  }
}

class DiscussionDetailScreen extends StatefulWidget {
  final String organisationId;
  final String discussionId;

  const DiscussionDetailScreen({
    super.key,
    required this.organisationId,
    required this.discussionId,
  });

  @override
  State<DiscussionDetailScreen> createState() => _DiscussionDetailScreenState();
}

class _DiscussionDetailScreenState extends State<DiscussionDetailScreen> {
  final ApiService _apiService = ApiService();
  final TextEditingController _messageController = TextEditingController();
  final EncryptionService _encryptionService = EncryptionService();
  List<dynamic> _messages = [];
  bool _isLoading = true;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _loadMessages();
  }

  Future<void> _loadMessages() async {
    if (!mounted) return;
    try {
      final messages = await _apiService.getMessages(
        widget.organisationId,
        widget.discussionId,
      );
      if (!mounted) return;
      setState(() {
        _messages = messages;
        _isLoading = false;
        _errorMessage = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Impossible de charger les messages: $e';
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final userProvider = Provider.of<UserProvider>(context);
    final userId = userProvider.userProfile?['id']?.toString();
    final scaffoldMessenger = ScaffoldMessenger.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Discussion')),
      body: Column(
        children: [
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _errorMessage != null
                ? Center(child: Text(_errorMessage!))
                : _messages.isEmpty
                ? const Center(child: Text('Aucun message'))
                : ListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: _messages.length,
                    itemBuilder: (context, index) {
                      final msg = _messages[index];
                      final isMine = msg['utilisateurId'] == userId;
                      return Align(
                        alignment: isMine
                            ? Alignment.centerRight
                            : Alignment.centerLeft,
                        child: Container(
                          margin: const EdgeInsets.symmetric(vertical: 4),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            color: isMine
                                ? theme.colorScheme.primaryContainer
                                : Colors.grey[200],
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Message chiffré (déchiffrement côté client)',
                                style: TextStyle(
                                  color: isMine
                                      ? theme.colorScheme.onPrimaryContainer
                                      : Colors.black87,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                _formatDate(msg['dateCreation']),
                                style: TextStyle(
                                  fontSize: 11,
                                  color: isMine
                                      ? theme.colorScheme.onPrimaryContainer
                                            .withValues(alpha: 0.6)
                                      : Colors.black54,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _messageController,
                    decoration: InputDecoration(
                      hintText: 'Écrire un message...',
                      filled: true,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(24),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filled(
                  onPressed: () async {
                    if (_messageController.text.isNotEmpty) {
                      try {
                        // 1. Générer un DEK pour le message (ou utiliser le DEK de la discussion)
                        final dek = await _encryptionService.generateDEK();

                        // 2. Chiffrer le contenu du message avec le DEK
                        final messageBytes = utf8.encode(
                          _messageController.text,
                        );
                        final encrypted = await _encryptionService.encryptData(
                          Uint8List.fromList(messageBytes),
                          dek,
                        );

                        await _apiService.sendMessage(
                          widget.organisationId,
                          widget.discussionId,
                          contenuChiffre: base64Encode(encrypted['cipherText']),
                          nonce: base64Encode(encrypted['nonce']),
                          tagMac: base64Encode(encrypted['mac']),
                          signatureEd25519: 'SIGNATURE_PLACEHOLDER',
                        );
                        _messageController.clear();
                        _loadMessages();
                      } catch (e) {
                        if (!mounted) return;
                        scaffoldMessenger.showSnackBar(
                          SnackBar(content: Text('Erreur: $e')),
                        );
                      }
                    }
                  },
                  icon: const Icon(Icons.send_rounded),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _formatDate(String? dateStr) {
    if (dateStr == null) return 'Date inconnue';
    try {
      final date = DateTime.parse(dateStr);
      return '${date.day}/${date.month}/${date.year} à ${date.hour}:${date.minute.toString().padLeft(2, '0')}';
    } catch (_) {
      return dateStr;
    }
  }
}
