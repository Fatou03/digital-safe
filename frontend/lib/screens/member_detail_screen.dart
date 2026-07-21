import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../providers/user_provider.dart';
import '../services/api_service.dart';

/// Fiche membre : photo, coordonnées et journal d’activité dans l’organisation.
class MemberDetailScreen extends StatefulWidget {
  const MemberDetailScreen({
    super.key,
    required this.organisationId,
    required this.memberId,
    required this.nomComplet,
    required this.email,
    required this.role,
    this.avatarBase64,
  });

  final String organisationId;
  final String memberId;
  final String nomComplet;
  final String email;
  final String role;
  final String? avatarBase64;

  @override
  State<MemberDetailScreen> createState() => _MemberDetailScreenState();
}

class _MemberDetailScreenState extends State<MemberDetailScreen> {
  final ApiService _api = ApiService();
  List<Map<String, dynamic>> _logs = [];
  Map<String, dynamic>? _memberProfile;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final profile = await _api.getOrganisationMemberProfile(
        organisationId: widget.organisationId,
        userId: widget.memberId,
      );
      final logs = await _api.getJournal(
        organisationId: widget.organisationId,
        memberUserId: widget.memberId,
      );
      if (!mounted) return;
      setState(() {
        _memberProfile = profile;
        _logs = logs;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = '$e';
        _loading = false;
      });
    }
  }

  Widget _avatar() {
    final raw = _memberProfile?['avatarBase64']?.toString() ?? widget.avatarBase64;
    final nomComplet =
        _memberProfile?['nomComplet']?.toString() ?? widget.nomComplet;
    if (raw == null || raw.isEmpty) {
      return CircleAvatar(
        radius: 48,
        backgroundColor: const Color(0xFF14426E).withValues(alpha: 0.2),
        child: Text(
          nomComplet.isNotEmpty
              ? nomComplet[0].toUpperCase()
              : '?',
          style: const TextStyle(
            fontSize: 36,
            fontWeight: FontWeight.w900,
            color: Color(0xFF14426E),
          ),
        ),
      );
    }
    try {
      late Uint8List bytes;
      if (raw.startsWith('data:')) {
        final i = raw.indexOf(',');
        bytes = base64Decode(raw.substring(i + 1));
      } else {
        bytes = base64Decode(raw);
      }
      return CircleAvatar(radius: 48, backgroundImage: MemoryImage(bytes));
    } catch (_) {
      return CircleAvatar(
        radius: 48,
        child: Text(nomComplet.isNotEmpty ? nomComplet[0] : '?'),
      );
    }
  }

  String _roleLabel(String r) {
    switch (r) {
      case 'ORG_SUPER_ADMIN':
        return 'Super administrateur';
      case 'ORG_ADMIN':
        return 'Administrateur';
      case 'ORG_MANAGER':
        return 'Gestionnaire';
      case 'ORG_CONSULTANT':
        return 'Consultant';
      default:
        return r;
    }
  }

  String _roleRights(String r) {
    switch (r) {
      case 'ORG_SUPER_ADMIN':
        return 'Tous les droits : membres, rôles, partages, audit.';
      case 'ORG_ADMIN':
        return 'Gère les membres et les partages. Audit complet.';
      case 'ORG_MANAGER':
        return 'Accès étendu : audit complet, ajout et partage.';
      case 'ORG_CONSULTANT':
        return 'Lecture seule : consultation des fichiers autorisés.';
      default:
        return 'Droits personnalisés.';
    }
  }

  String _actionLabel(String action) {
    switch (action) {
      case 'UPLOAD':
        return 'Ajout de fichier';
      case 'DOWNLOAD':
        return 'Consultation';
      case 'DELETE':
        return 'Suppression';
      case 'SHARE':
        return 'Partage';
      case 'INVITE':
        return 'Invitation';
      case 'LOGIN':
        return 'Connexion';
      case 'LOGOUT':
        return 'Déconnexion';
      case 'ORG_ROLE_UPDATE':
        return 'Changement de rôle';
      case 'ORG_MEMBER_REMOVE':
        return 'Retrait d’un membre';
      case 'REGISTER':
        return 'Création du compte';
      default:
        return action;
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = Provider.of<UserProvider>(context, listen: false);
    final canSeeAudit = user.canViewMemberAudit;
    final profile = _memberProfile;
    final displayName = profile?['nomComplet']?.toString() ?? widget.nomComplet;
    final displayEmail = profile?['email']?.toString() ?? widget.email;
    final displayRole = profile?['role']?.toString() ?? widget.role;
    final typeCompte = profile?['typeCompte']?.toString();
    final createdAtRaw = profile?['createdAt']?.toString();
    String? createdAtLabel;
    if (createdAtRaw != null && createdAtRaw.isNotEmpty) {
      try {
        createdAtLabel = DateFormat(
          'dd/MM/yyyy HH:mm',
        ).format(DateTime.parse(createdAtRaw).toLocal());
      } catch (_) {
        createdAtLabel = createdAtRaw;
      }
    }

    return Scaffold(
      backgroundColor: const Color(0xFFF4F7FA),
      appBar: AppBar(
        title: const Text('Membre'),
        actions: [
          IconButton(onPressed: _load, icon: const Icon(Icons.refresh_rounded)),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                children: [
                  _avatar(),
                  const SizedBox(height: 16),
                  Text(
                    displayName,
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w900,
                        ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    displayEmail,
                    style: TextStyle(color: Colors.blueGrey[600]),
                  ),
                  const SizedBox(height: 12),
                  Chip(
                    label: Text(_roleLabel(displayRole)),
                    backgroundColor: const Color(0xFF14426E).withValues(alpha: 0.12),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    _roleRights(displayRole),
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Colors.blueGrey[700],
                      height: 1.35,
                    ),
                  ),
                  if (typeCompte != null || createdAtLabel != null) ...[
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      alignment: WrapAlignment.center,
                      children: [
                        if (typeCompte != null)
                          Chip(
                            label: Text('Type de compte : $typeCompte'),
                            backgroundColor: Colors.blueGrey.withValues(alpha: 0.12),
                          ),
                        if (createdAtLabel != null)
                          Chip(
                            label: Text('Créé le: $createdAtLabel'),
                            backgroundColor: Colors.blueGrey.withValues(alpha: 0.12),
                          ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),
          Text(
            'ACTIVITÉ DANS L’ORGANISATION',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w900,
              color: Colors.blueGrey[400],
              letterSpacing: 1.1,
            ),
          ),
          const SizedBox(height: 8),
          if (!canSeeAudit)
            const Text(
              'Votre rôle ne permet pas l’audit détaillé par membre.',
            )
          else if (_loading)
            const Center(child: Padding(
              padding: EdgeInsets.all(32),
              child: CircularProgressIndicator(),
            ))
          else if (_error != null)
            Text(_error!, style: TextStyle(color: Colors.red[700]))
          else if (_logs.isEmpty)
            Text(
              'Aucune activité enregistrée pour ce membre dans cet espace.',
              style: TextStyle(color: Colors.blueGrey[600]),
            )
          else
            ..._logs.map((log) {
              final raw = '${log['timestamp'] ?? ''}';
              String when = raw;
              try {
                when = DateFormat('dd/MM/yyyy HH:mm').format(
                  DateTime.parse(raw).toLocal(),
                );
              } catch (_) {}
              return Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  leading: const Icon(Icons.history_rounded, size: 22),
                  title: Text(_actionLabel('${log['action'] ?? ''}')),
                  subtitle: Text(
                    '${log['description'] ?? ''}\n$when',
                  ),
                  isThreeLine: true,
                ),
              );
            }),
        ],
      ),
    );
  }
}
