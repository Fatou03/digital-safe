import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../providers/user_provider.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import '../widgets/surface_card.dart';
import 'member_detail_screen.dart';

class MembersScreen extends StatefulWidget {
  const MembersScreen({
    super.key,
    required this.organisationId,
    required this.organisationNom,
  });

  final String organisationId;
  final String organisationNom;

  @override
  State<MembersScreen> createState() => _MembersScreenState();
}

class _MembersScreenState extends State<MembersScreen> {
  final ApiService _apiService = ApiService();
  final TextEditingController _searchController = TextEditingController();
  List<dynamic> _members = [];
  bool _isLoading = true;
  String _query = '';
  String _roleFilter = 'ALL';

  @override
  void initState() {
    super.initState();
    _loadMembers();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadMembers() async {
    setState(() => _isLoading = true);
    try {
      final members = await _apiService.getOrganisationMembers(
        widget.organisationId,
      );
      if (!mounted) {
        return;
      }
      setState(() {
        _members = members;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) {
        return;
      }
      setState(() => _isLoading = false);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Chargement impossible: $e')));
    }
  }

  void _showInviteDialog() {
    final emailController = TextEditingController();
    final nameController = TextEditingController();
    final user = Provider.of<UserProvider>(context, listen: false);
    final isSuper = user.roleInCurrentOrganisation == 'ORG_SUPER_ADMIN';
    String role = isSuper ? 'ORG_MANAGER' : 'ORG_MANAGER';

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Inviter un membre'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameController,
                decoration: const InputDecoration(labelText: 'Nom complet'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: emailController,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(labelText: 'Email'),
              ),
              const SizedBox(height: 14),
              DropdownButtonFormField<String>(
                key: ValueKey<String>(role),
                initialValue: role,
                decoration: const InputDecoration(labelText: 'Rôle'),
                items: [
                  if (isSuper)
                    const DropdownMenuItem(
                      value: 'ORG_SUPER_ADMIN',
                      child: Text('Super administrateur'),
                    ),
                  const DropdownMenuItem(
                    value: 'ORG_ADMIN',
                    child: Text('Administrateur'),
                  ),
                  const DropdownMenuItem(
                    value: 'ORG_MANAGER',
                    child: Text('Gestionnaire'),
                  ),
                  const DropdownMenuItem(
                    value: 'ORG_CONSULTANT',
                    child: Text('Consultant (lecture)'),
                  ),
                ],
                onChanged: (value) {
                  if (value != null) {
                    setDialogState(() => role = value);
                  }
                },
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Annuler'),
            ),
            FilledButton(
              onPressed: () async {
                final email = emailController.text.trim();
                final fullName = nameController.text.trim();
                final isValidEmail = RegExp(
                  r'^[^@]+@[^@]+\.[^@]+$',
                ).hasMatch(email);

                if (email.isEmpty || fullName.isEmpty || !isValidEmail) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text(
                        'Renseignez un nom complet et une adresse email valide.',
                      ),
                    ),
                  );
                  return;
                }
                Navigator.pop(context);
                try {
                  await _apiService.inviteMember(
                    organisationId: widget.organisationId,
                    email: email,
                    nomComplet: fullName,
                    role: role,
                  );
                  await _loadMembers();
                  if (!context.mounted) {
                    return;
                  }
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Invitation envoyee avec succes.'),
                    ),
                  );
                } catch (e) {
                  if (!context.mounted) {
                    return;
                  }
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Invitation impossible: $e')),
                  );
                }
              },
              child: const Text('Inviter'),
            ),
          ],
        ),
      ),
    );
  }

  Color _roleColor(String role) {
    switch (role) {
      case 'ORG_SUPER_ADMIN':
        return const Color(0xFF5C2D91);
      case 'ORG_ADMIN':
        return const Color(0xFF14426E);
      case 'ORG_MANAGER':
        return const Color(0xFF1E8E5A);
      case 'ORG_CONSULTANT':
        return const Color(0xFF8A6A00);
      default:
        return const Color(0xFF64748B);
    }
  }

  Future<void> _changeRoleDialog(String memberId, String currentRole) async {
    final user = Provider.of<UserProvider>(context, listen: false);
    final scaffoldMessenger = ScaffoldMessenger.of(context);
    final isSuper = user.roleInCurrentOrganisation == 'ORG_SUPER_ADMIN';
    final roles = <String>['ORG_ADMIN', 'ORG_MANAGER', 'ORG_CONSULTANT'];
    if (isSuper) {
      roles.insert(0, 'ORG_SUPER_ADMIN');
    }

    await showDialog<void>(
      context: context,
      builder: (ctx) {
        var selected = roles.contains(currentRole)
            ? currentRole
            : 'ORG_CONSULTANT';
        return StatefulBuilder(
          builder: (context, setSt) {
            return AlertDialog(
              title: const Text('Modifier le rôle'),
              content: DropdownButtonFormField<String>(
                key: ValueKey<String>(selected),
                initialValue: selected,
                decoration: const InputDecoration(labelText: 'Rôle'),
                items: roles
                    .map(
                      (r) => DropdownMenuItem(
                        value: r,
                        child: Text(_roleLabel(r)),
                      ),
                    )
                    .toList(),
                onChanged: (v) {
                  if (v != null) {
                    setSt(() => selected = v);
                  }
                },
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('Annuler'),
                ),
                FilledButton(
                  onPressed: () async {
                    HapticFeedback.selectionClick();
                    Navigator.pop(ctx);
                    try {
                      await _apiService.updateOrganisationMemberRole(
                        organisationId: widget.organisationId,
                        userId: memberId,
                        roleNom: selected,
                      );
                      await _loadMembers();
                      if (!mounted) {
                        return;
                      }
                      scaffoldMessenger.showSnackBar(
                        const SnackBar(content: Text('Rôle mis à jour')),
                      );
                    } catch (e) {
                      if (!mounted) {
                        return;
                      }
                      scaffoldMessenger.showSnackBar(
                        SnackBar(content: Text('Erreur: $e')),
                      );
                    }
                  },
                  child: const Text('Enregistrer'),
                ),
              ],
            );
          },
        );
      },
    );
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
        return 'Tous les droits • Gestion des membres • Audit complet';
      case 'ORG_ADMIN':
        return 'Gestion des membres • Audit complet • Partage et gestion';
      case 'ORG_MANAGER':
        return 'Audit complet • Ajout et partage';
      case 'ORG_CONSULTANT':
        return 'Consultation uniquement • Pas d’ajout • Pas de gestion';
      default:
        return 'Droits personnalisés';
    }
  }

  Future<void> _confirmRemove(String memberId, String name) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Retirer le collaborateur'),
        content: Text(
          'Révoquer l’accès de $name à cette organisation ? '
          'Les documents restent selon la politique de conservation.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Annuler'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red.shade800),
            onPressed: () {
              HapticFeedback.mediumImpact();
              Navigator.pop(ctx, true);
            },
            child: const Text('Retirer'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) {
      return;
    }
    try {
      await _apiService.removeOrganisationMember(
        organisationId: widget.organisationId,
        userId: memberId,
      );
      await _loadMembers();
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Membre retiré')));
    } catch (e) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Erreur: $e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final filteredMembers = _members.where((member) {
      final role = '${member['role'] ?? 'ORG_CONSULTANT'}';
      final name = '${member['nomComplet'] ?? ''}'.toLowerCase();
      final email = '${member['email'] ?? ''}'.toLowerCase();
      final matchesRole = _roleFilter == 'ALL' || role == _roleFilter;
      final q = _query.toLowerCase();
      final matchesQuery = q.isEmpty || name.contains(q) || email.contains(q);
      return matchesRole && matchesQuery;
    }).toList();

    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: AppBar(
        title: const Text(
          'GESTION DES ÉQUIPES',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w900,
            letterSpacing: 1.2,
          ),
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _showInviteDialog,
        backgroundColor: const Color(0xFF0052CC),
        foregroundColor: Colors.white,
        icon: const Icon(Icons.person_add_alt_1_rounded),
        label: const Text(
          'Inviter un collaborateur',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
      ),
      body: RefreshIndicator(
        onRefresh: _loadMembers,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF081A2F), Color(0xFF14426E)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(24),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF081A2F).withValues(alpha: 0.2),
                    blurRadius: 20,
                    offset: const Offset(0, 10),
                  ),
                ],
              ),
              child: Row(
                children: [
                  Container(
                    width: 64,
                    height: 64,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: const Icon(
                      Icons.groups_rounded,
                      color: Colors.white,
                      size: 32,
                    ),
                  ),
                  const SizedBox(width: 20),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.organisationNom.toUpperCase(),
                          style: theme.textTheme.titleMedium?.copyWith(
                            color: Colors.white,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 1.1,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          '${_members.length} membre(s) actif(s) dans cet espace sécurisé.',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: Colors.white.withValues(alpha: 0.7),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 28),
            TextField(
              controller: _searchController,
              onChanged: (v) => setState(() => _query = v.trim()),
              decoration: const InputDecoration(
                hintText: 'Rechercher un membre par nom ou email',
                prefixIcon: Icon(Icons.search_rounded),
              ),
            ),
            const SizedBox(height: 12),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  _RoleFilterChip(
                    label: 'Tous',
                    selected: _roleFilter == 'ALL',
                    onTap: () => setState(() => _roleFilter = 'ALL'),
                  ),
                  _RoleFilterChip(
                    label: 'Super admin',
                    selected: _roleFilter == 'ORG_SUPER_ADMIN',
                    onTap: () =>
                        setState(() => _roleFilter = 'ORG_SUPER_ADMIN'),
                  ),
                  _RoleFilterChip(
                    label: 'Admin',
                    selected: _roleFilter == 'ORG_ADMIN',
                    onTap: () => setState(() => _roleFilter = 'ORG_ADMIN'),
                  ),
                  _RoleFilterChip(
                    label: 'Manager',
                    selected: _roleFilter == 'ORG_MANAGER',
                    onTap: () => setState(() => _roleFilter = 'ORG_MANAGER'),
                  ),
                  _RoleFilterChip(
                    label: 'Consultant',
                    selected: _roleFilter == 'ORG_CONSULTANT',
                    onTap: () => setState(() => _roleFilter = 'ORG_CONSULTANT'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'COLLABORATEURS (${filteredMembers.length})',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w900,
                color: Colors.blueGrey[400],
                letterSpacing: 1.2,
              ),
            ),
            const SizedBox(height: 12),
            if (_isLoading)
              const Padding(
                padding: EdgeInsets.all(60),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (filteredMembers.isEmpty)
              _EmptyMembersPlaceholder(scheme: scheme, theme: theme)
            else
              ...filteredMembers.map((member) {
                final role = '${member['role'] ?? 'ORG_CONSULTANT'}';
                final accent = _roleColor(role);

                return SurfaceCard(
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: EdgeInsets.zero,
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    curve: Curves.easeOutCubic,
                    decoration: BoxDecoration(
                      color: AppColors.card,
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.025),
                          blurRadius: 12,
                          offset: const Offset(0, 5),
                        ),
                      ],
                    ),
                    child: ListTile(
                      onTap: () {
                        Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => MemberDetailScreen(
                              organisationId: widget.organisationId,
                              memberId: member['id']?.toString() ?? '',
                              nomComplet:
                                  member['nomComplet']?.toString() ?? '',
                              email: member['email']?.toString() ?? '',
                              role: role,
                              avatarBase64: member['avatarBase64']?.toString(),
                            ),
                          ),
                        );
                      },
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 8,
                      ),
                      leading: _MemberAvatar(
                        accent: accent,
                        nom: member['nomComplet']?.toString() ?? '?',
                        avatarBase64: member['avatarBase64']?.toString(),
                      ),
                      title: Text(
                        '${member['nomComplet'] ?? 'Sans nom'}',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                          color: const Color(0xFF081A2F),
                        ),
                      ),
                      subtitle: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${member['email'] ?? ''}',
                            style: TextStyle(
                              fontSize: 13,
                              color: Colors.blueGrey[400],
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            _roleRights(role),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.blueGrey[600],
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                      isThreeLine: true,
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: accent.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(
                                color: accent.withValues(alpha: 0.2),
                              ),
                            ),
                            child: Text(
                              role.replaceAll('ORG_', ''),
                              style: TextStyle(
                                color: accent,
                                fontWeight: FontWeight.w800,
                                fontSize: 10,
                              ),
                            ),
                          ),
                          // Vérifie si le membre n'a pas activé son compte
                          if (member['active'] == false)
                            IconButton(
                              tooltip: 'Renvoyer l\'invitation',
                              onPressed: () async {
                                HapticFeedback.selectionClick();
                                final id = member['id']?.toString() ?? '';
                                final scaffoldMessenger = ScaffoldMessenger.of(
                                  context,
                                );
                                try {
                                  await _apiService.resendInvitation(
                                    organisationId: widget.organisationId,
                                    membreId: id,
                                  );
                                  scaffoldMessenger.showSnackBar(
                                    const SnackBar(
                                      content: Text('Invitation renvoyée !'),
                                    ),
                                  );
                                } catch (e) {
                                  scaffoldMessenger.showSnackBar(
                                    SnackBar(content: Text('Erreur: $e')),
                                  );
                                }
                              },
                              icon: const Icon(
                                Icons.send_rounded,
                                color: Colors.blue,
                              ),
                            ),
                          PopupMenuButton<String>(
                            tooltip: 'Actions',
                            onSelected: (v) {
                              HapticFeedback.selectionClick();
                              final id = member['id']?.toString() ?? '';
                              final name =
                                  member['nomComplet']?.toString() ?? '';
                              if (v == 'role') {
                                _changeRoleDialog(id, role);
                              } else if (v == 'remove') {
                                _confirmRemove(id, name);
                              }
                            },
                            itemBuilder: (context) => const [
                              PopupMenuItem(
                                value: 'role',
                                child: ListTile(
                                  leading: Icon(Icons.manage_accounts_rounded),
                                  title: Text('Changer le rôle'),
                                  contentPadding: EdgeInsets.zero,
                                ),
                              ),
                              PopupMenuItem(
                                value: 'remove',
                                child: ListTile(
                                  leading: Icon(
                                    Icons.person_off_rounded,
                                    color: Colors.red,
                                  ),
                                  title: Text('Retirer de l’équipe'),
                                  contentPadding: EdgeInsets.zero,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }),
            const SizedBox(height: 100),
          ],
        ),
      ),
    );
  }
}

class _MemberAvatar extends StatelessWidget {
  const _MemberAvatar({
    required this.accent,
    required this.nom,
    this.avatarBase64,
  });

  final Color accent;
  final String nom;
  final String? avatarBase64;

  @override
  Widget build(BuildContext context) {
    final initial = nom.isNotEmpty ? nom[0].toUpperCase() : '?';
    final raw = avatarBase64;
    if (raw != null && raw.isNotEmpty) {
      try {
        late Uint8List bytes;
        if (raw.startsWith('data:')) {
          final i = raw.indexOf(',');
          bytes = base64Decode(raw.substring(i + 1));
        } else {
          bytes = base64Decode(raw);
        }
        return CircleAvatar(radius: 24, backgroundImage: MemoryImage(bytes));
      } catch (_) {}
    }
    return CircleAvatar(
      radius: 24,
      backgroundColor: accent.withValues(alpha: 0.1),
      child: Text(
        initial,
        style: TextStyle(
          color: accent,
          fontWeight: FontWeight.w900,
          fontSize: 18,
        ),
      ),
    );
  }
}

class _EmptyMembersPlaceholder extends StatelessWidget {
  const _EmptyMembersPlaceholder({required this.scheme, required this.theme});

  final ColorScheme scheme;
  final ThemeData theme;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(40),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        children: [
          Icon(Icons.group_off_rounded, size: 64, color: Colors.blueGrey[100]),
          const SizedBox(height: 20),
          Text(
            'Aucun collaborateur',
            style: theme.textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.w900,
              color: const Color(0xFF081A2F),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Invitez vos premiers membres pour commencer à collaborer en toute sécurité.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.blueGrey[400]),
          ),
        ],
      ),
    );
  }
}

class _RoleFilterChip extends StatelessWidget {
  const _RoleFilterChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: InkWell(
        borderRadius: BorderRadius.circular(999),
        onTap: onTap,
        child: Ink(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: selected ? AppColors.primary : Colors.white,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: AppColors.border),
          ),
          child: Text(
            label,
            style: TextStyle(
              color: selected ? Colors.white : const Color(0xFF334155),
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ),
    );
  }
}
