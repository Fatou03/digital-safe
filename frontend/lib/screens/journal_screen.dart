import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../providers/user_provider.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import '../widgets/surface_card.dart';

class JournalScreen extends StatefulWidget {
  const JournalScreen({super.key});

  @override
  State<JournalScreen> createState() => _JournalScreenState();
}

class _JournalScreenState extends State<JournalScreen> {
  final ApiService _apiService = ApiService();
  final TextEditingController _searchController = TextEditingController();
  final List<String> _actions = const [
    'ALL',
    'UPLOAD',
    'DOWNLOAD',
    'DELETE',
    'SHARE',
    'INVITE',
    'INVITATION_RENVOYEE',
    'DEMANDE_NOUVEAU_LIEN_INVITATION',
    'LOGIN',
    'LOGOUT',
    'ORG_ROLE_UPDATE',
    'ORG_MEMBER_REMOVE',
    'REGISTER',
    'VIEW_MEMBERS',
    'VIEW_MEMBER_PROFILE',
    'CREATE_DOSSIER',
    'DELETE_DOSSIER',
    'RENAME_DOSSIER',
    'RENAME_DOCUMENT',
    'MOVE_DOSSIER',
    'VIEW_METADATA',
    'VIEW_ACCESS',
    'VIEW_JOURNAL',
    'VIEW_JOURNAL_MEMBER',
    'FINALIZE_ACCOUNT',
    'UPDATE_AVATAR',
    'DELETE_AVATAR',
    'UPDATE_SECURITY',
    'CHANGE_PASSWORD',
    'CREATE_MEMBER_DOSSIER',
  ];
  final List<String> _statuses = const ['ALL', 'SUCCESS', 'FAILED'];
  final List<String> _entityTypes = const [
    'ALL',
    'DOCUMENT',
    'DOSSIER',
    'MEMBRE',
    'PARTAGE',
  ];

  List<Map<String, dynamic>> _logs = [];
  bool _isLoading = true;
  String? _errorMessage;
  String _selectedAction = 'ALL';
  String _selectedStatus = 'ALL';
  String _selectedEntityType = 'ALL';
  String _query = '';
  UserProvider? _userProvider;
  String? _lastLoadedOrgId;
  List<dynamic> _orgMembers = [];
  String? _filterMemberId;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _userProvider = Provider.of<UserProvider>(context, listen: false);
      _userProvider!.addListener(_onUserOrContextChanged);
      _loadMembersForFilter();
      _loadJournal();
    });
  }

  Future<void> _loadMembersForFilter() async {
    final user = Provider.of<UserProvider>(context, listen: false);
    final oid = user.currentOrganisationId;
    if (oid == null || !user.canViewMemberAudit) {
      if (mounted) setState(() => _orgMembers = []);
      return;
    }
    try {
      final m = await _apiService.getOrganisationMembers(oid);
      if (!mounted) return;
      var clearedFilter = false;
      setState(() {
        _orgMembers = m;
        if (_filterMemberId != null) {
          final ids = m
              .map((x) => x['id']?.toString())
              .whereType<String>()
              .toSet();
          if (!ids.contains(_filterMemberId)) {
            _filterMemberId = null;
            clearedFilter = true;
          }
        }
      });
      if (clearedFilter) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _loadJournal();
        });
      }
    } catch (_) {
      if (mounted) setState(() => _orgMembers = []);
    }
  }

  @override
  void dispose() {
    _userProvider?.removeListener(_onUserOrContextChanged);
    _searchController.dispose();
    super.dispose();
  }

  void _onUserOrContextChanged() {
    final oid = _userProvider?.currentOrganisationId;
    if (oid == _lastLoadedOrgId) {
      return;
    }
    _filterMemberId = null;
    _selectedAction = 'ALL';
    _selectedStatus = 'ALL';
    _selectedEntityType = 'ALL';
    _query = '';
    _searchController.text = '';
    _loadMembersForFilter();
    _loadJournal();
  }

  Future<void> _loadJournal() async {
    if (!mounted) return;
    final user = Provider.of<UserProvider>(context, listen: false);
    final orgId = user.currentOrganisationId;
    final profile = user.userProfile;
    final scopedMemberId = user.orgMemberScopedView
        ? (profile == null ? null : profile['id']?.toString())
        : null;
    setState(() => _isLoading = true);
    try {
      final logs = await _apiService.getJournal(
        organisationId: orgId,
        memberUserId: _filterMemberId ?? scopedMemberId,
      );
      if (!mounted) return;
      setState(() {
        _logs = logs;
        _lastLoadedOrgId = orgId;
        _errorMessage = null;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Impossible de charger le journal: $e';
        _isLoading = false;
      });
    }
  }

  /// Valeur sûre pour le menu (évite une valeur absente si la liste des membres change).
  String? get _safeFilterMemberId {
    if (_filterMemberId == null || _filterMemberId!.isEmpty) {
      return null;
    }
    final ids = _orgMembers
        .map((m) => m['id']?.toString())
        .whereType<String>()
        .toSet();
    return ids.contains(_filterMemberId) ? _filterMemberId : null;
  }

  List<Map<String, dynamic>> get _filteredLogs {
    return _logs.where((log) {
      final action = '${log['action'] ?? ''}';
      final status = '${log['statut'] ?? ''}';
      final description = '${log['description'] ?? log['details'] ?? ''}';
      final entityType = _resolveEntityType(log);
      final matchesAction =
          _selectedAction == 'ALL' || action == _selectedAction;
      final matchesStatus =
          _selectedStatus == 'ALL' || status == _selectedStatus;
      final matchesEntityType =
          _selectedEntityType == 'ALL' || entityType == _selectedEntityType;
      final matchesQuery =
          _query.isEmpty ||
          action.toLowerCase().contains(_query.toLowerCase()) ||
          description.toLowerCase().contains(_query.toLowerCase());
      return matchesAction &&
          matchesStatus &&
          matchesEntityType &&
          matchesQuery;
    }).toList();
  }

  String _resolveEntityType(Map<String, dynamic> log) {
    final action = '${log['action'] ?? ''}'.toUpperCase();
    final description = '${log['description'] ?? log['details'] ?? ''}'
        .toLowerCase();

    if (action == 'SHARE' ||
        description.contains('partage') ||
        action == 'VIEW_ACCESS') {
      return 'PARTAGE';
    }
    if (description.contains('dossier') ||
        action == 'CREATE_DOSSIER' ||
        action == 'DELETE_DOSSIER' ||
        action == 'RENAME_DOSSIER' ||
        action == 'MOVE_DOSSIER' ||
        action == 'CREATE_MEMBER_DOSSIER') {
      return 'DOSSIER';
    }
    if (description.contains('document') ||
        action == 'UPLOAD' ||
        action == 'DOWNLOAD' ||
        action == 'DELETE' ||
        action == 'VIEW_METADATA' ||
        action == 'RENAME_DOCUMENT') {
      return 'DOCUMENT';
    }
    if (action == 'INVITE' ||
        action == 'ORG_ROLE_UPDATE' ||
        action == 'ORG_MEMBER_REMOVE' ||
        action == 'REGISTER' ||
        action == 'LOGIN' ||
        action == 'LOGOUT' ||
        action == 'VIEW_MEMBERS' ||
        action == 'VIEW_MEMBER_PROFILE' ||
        action == 'FINALIZE_ACCOUNT' ||
        action.startsWith('VIEW_JOURNAL') ||
        action == 'UPDATE_AVATAR' ||
        action == 'DELETE_AVATAR' ||
        action == 'UPDATE_SECURITY' ||
        action == 'CHANGE_PASSWORD' ||
        description.contains('membre')) {
      return 'MEMBRE';
    }
    return 'DOCUMENT';
  }

  ({Color bg, Color fg, IconData icon}) _entityTypeStyle(
    String entityType,
    ColorScheme scheme,
  ) {
    switch (entityType) {
      case 'DOSSIER':
        return (
          bg: const Color(0xFFE8F0FE),
          fg: const Color(0xFF1A73E8),
          icon: Icons.folder_open_rounded,
        );
      case 'MEMBRE':
        return (
          bg: const Color(0xFFEFF7EC),
          fg: const Color(0xFF2E7D32),
          icon: Icons.people_alt_rounded,
        );
      case 'PARTAGE':
        return (
          bg: const Color(0xFFF3E8FD),
          fg: const Color(0xFF7B1FA2),
          icon: Icons.share_rounded,
        );
      case 'DOCUMENT':
      default:
        return (
          bg: const Color(0xFFFFF4E5),
          fg: const Color(0xFFEF6C00),
          icon: Icons.description_rounded,
        );
    }
  }

  String _resolveEntityBadgeLabel(Map<String, dynamic> log) {
    final entityType = _resolveEntityType(log);
    final description = '${log['description'] ?? log['details'] ?? ''}'
        .toLowerCase();

    if (entityType == 'PARTAGE') {
      if (description.contains('dossier')) return 'Partage dossier';
      if (description.contains('document')) return 'Partage document';
      return 'Partage';
    }
    switch (entityType) {
      case 'DOCUMENT':
        return 'Fichier';
      case 'DOSSIER':
        return 'Dossier';
      case 'MEMBRE':
        return 'Collaborateur';
      default:
        return entityType;
    }
  }

  String _actionLabel(String action, {required bool isOrg}) {
    switch (action) {
      case 'ALL':
        return 'Toutes les actions';
      case 'UPLOAD':
        return 'Fichier ajouté';
      case 'DOWNLOAD':
        return 'Fichier consulté';
      case 'DELETE':
        return 'Suppression effectuée';
      case 'SHARE':
        return 'Partage effectué';
      case 'INVITE':
        return 'Invitation envoyée';
      case 'INVITATION_RENVOYEE':
        return 'Invitation renvoyée';
      case 'DEMANDE_NOUVEAU_LIEN_INVITATION':
        return 'Demande de nouveau lien';
      case 'LOGIN':
        return 'Connexion réussie';
      case 'LOGOUT':
        return 'Déconnexion';
      case 'ORG_ROLE_UPDATE':
        return 'Rôle modifié';
      case 'ORG_MEMBER_REMOVE':
        return 'Membre retiré';
      case 'REGISTER':
        return 'Compte créé';
      case 'VIEW_MEMBERS':
        return 'Liste des membres consultée';
      case 'VIEW_MEMBER_PROFILE':
        return 'Profil consulté';
      case 'CREATE_DOSSIER':
        return 'Dossier créé';
      case 'DELETE_DOSSIER':
        return 'Dossier supprimé';
      case 'RENAME_DOSSIER':
        return 'Dossier renommé';
      case 'RENAME_DOCUMENT':
        return 'Fichier renommé';
      case 'VIEW_METADATA':
        return 'Détails consultés';
      case 'VIEW_ACCESS':
        return 'Accès consultés';
      case 'VIEW_JOURNAL':
        return 'Journal consulté';
      case 'VIEW_JOURNAL_MEMBER':
        return 'Journal d’un membre consulté';
      case 'FINALIZE_ACCOUNT':
        return 'Compte sécurisé';
      case 'UPDATE_AVATAR':
        return 'Photo mise à jour';
      case 'DELETE_AVATAR':
        return 'Photo supprimée';
      case 'UPDATE_SECURITY':
        return 'Sécurité mise à jour';
      case 'CHANGE_PASSWORD':
        return 'Mot de passe modifié';
      case 'MOVE_DOSSIER':
        return 'Dossier déplacé';
      case 'CREATE_MEMBER_DOSSIER':
        return 'Dossier membre créé';
      default:
        return 'Autre action';
    }
  }

  String _statusLabel(String status) {
    switch (status) {
      case 'ALL':
        return 'Tous';
      case 'SUCCESS':
        return 'Succès';
      case 'FAILED':
        return 'Échec';
      default:
        return status;
    }
  }

  String _formatDate(String? rawValue) {
    if (rawValue == null || rawValue.isEmpty) return 'Non renseigné';
    try {
      return DateFormat(
        'dd/MM/yyyy à HH:mm',
      ).format(DateTime.parse(rawValue).toLocal());
    } catch (_) {
      return rawValue;
    }
  }

  Color _statusColor(String status, ColorScheme scheme) {
    switch (status) {
      case 'SUCCESS':
        return const Color(0xFF1E8E5A);
      case 'FAILED':
        return Colors.red;
      default:
        return scheme.primary;
    }
  }

  IconData _actionIcon(String action) {
    switch (action) {
      case 'UPLOAD':
        return Icons.cloud_upload_rounded;
      case 'DOWNLOAD':
        return Icons.download_rounded;
      case 'DELETE':
        return Icons.delete_outline_rounded;
      case 'SHARE':
        return Icons.ios_share_rounded;
      case 'INVITE':
        return Icons.group_add_rounded;
      case 'LOGIN':
        return Icons.login_rounded;
      case 'LOGOUT':
        return Icons.logout_rounded;
      case 'ORG_ROLE_UPDATE':
        return Icons.manage_accounts_rounded;
      case 'ORG_MEMBER_REMOVE':
        return Icons.person_off_rounded;
      case 'REGISTER':
        return Icons.app_registration_rounded;
      default:
        return Icons.verified_user_outlined;
    }
  }

  void _showLogDetails(Map<String, dynamic> log) {
    final user = Provider.of<UserProvider>(context, listen: false);
    final isOrg = user.currentOrganisationId != null;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => Container(
        padding: const EdgeInsets.all(20),
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Détail de l\'événement',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 20),
            ),
            const SizedBox(height: 16),
            _LogDetail(
              label: 'Action',
              value: _actionLabel('${log['action'] ?? 'N/A'}', isOrg: isOrg),
            ),
            if (log['utilisateurNom'] != null ||
                log['utilisateurEmail'] != null)
              _LogDetail(
                label: 'Auteur',
                value:
                    '${log['utilisateurNom'] ?? ''} (${log['utilisateurEmail'] ?? ''})',
              ),
            _LogDetail(
              label: 'Résultat',
              value: _statusLabel('${log['statut'] ?? 'N/A'}'),
            ),
            _LogDetail(
              label: 'Détail',
              value:
                  '${log['description'] ?? log['details'] ?? 'Aucun détail'}',
            ),
            _LogDetail(
              label: 'Date',
              value: _formatDate(
                '${log['timestamp'] ?? log['dateHeure'] ?? ''}',
              ),
            ),
            _LogDetail(
              label: 'Adresse IP',
              value: '${log['ipAddress'] ?? 'Non renseignée'}',
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Fermer'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final filteredLogs = _filteredLogs;
    final user = Provider.of<UserProvider>(context);
    final isOrg = user.currentOrganisationId != null;
    final visibleActions = isOrg
        ? _actions
        : _actions
              .where(
                (a) =>
                    a != 'INVITE' &&
                    a != 'ORG_ROLE_UPDATE' &&
                    a != 'ORG_MEMBER_REMOVE' &&
                    a != 'VIEW_MEMBERS' &&
                    a != 'VIEW_MEMBER_PROFILE' &&
                    a != 'VIEW_JOURNAL_MEMBER',
              )
              .toList();
    final visibleEntityTypes = isOrg
        ? _entityTypes
        : _entityTypes.where((e) => e != 'MEMBRE').toList();
    if (!visibleActions.contains(_selectedAction)) {
      _selectedAction = 'ALL';
    }
    if (!visibleEntityTypes.contains(_selectedEntityType)) {
      _selectedEntityType = 'ALL';
    }
    final auditHint = isOrg
        ? (user.isOrgConsultantOnly
              ? 'Vos actions dans cette organisation (consultant).'
              : (user.canViewMemberAudit
                    ? 'Journal organisation — filtrez par membre ou voyez toute l’activité.'
                    : 'Audit organisation : activités tracées pour cette structure.'))
        : 'Journal personnel : activités sur votre coffre.';

    final gradientColors = isOrg
        ? const [Color(0xFF0A3D2E), Color(0xFF1E8E5A)]
        : const [Color(0xFF2C1A4A), Color(0xFF5C2D91)];

    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: AppBar(
        title: const Text(
          'JOURNAL',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w900,
            letterSpacing: 1.2,
          ),
        ),
        actions: [
          IconButton(
            onPressed: _loadJournal,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: Stack(
        fit: StackFit.expand,
        children: [
          RefreshIndicator(
            onRefresh: _loadJournal,
            child: CustomScrollView(
              slivers: [
                SliverToBoxAdapter(
                  child: Container(
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(colors: gradientColors),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.1),
                                borderRadius: BorderRadius.circular(16),
                              ),
                              child: const Icon(
                                Icons.history_edu_rounded,
                                color: Colors.white,
                                size: 32,
                              ),
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    isOrg
                                        ? 'Journal de l’organisation'
                                        : 'Journal personnel',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.w900,
                                      fontSize: 20,
                                    ),
                                  ),
                                  Text(
                                    auditHint,
                                    style: const TextStyle(
                                      color: Colors.white70,
                                      fontSize: 12,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 24),
                        Row(
                          children: [
                            _AuditSummaryItem(
                              label: 'Opérations',
                              value: '${filteredLogs.length}',
                              icon: Icons.list_alt_rounded,
                            ),
                            const SizedBox(width: 12),
                            _AuditSummaryItem(
                              label: 'Succès',
                              value:
                                  '${filteredLogs.where((log) => log['statut'] == 'SUCCESS').length}',
                              icon: Icons.check_circle_outline_rounded,
                              color: const Color(0xFF90F0BF),
                            ),
                            const SizedBox(width: 12),
                            _AuditSummaryItem(
                              label: 'Alertes',
                              value:
                                  '${filteredLogs.where((log) => log['statut'] == 'FAILED').length}',
                              icon: Icons.warning_amber_rounded,
                              color: const Color(0xFFFFC0C0),
                            ),
                          ],
                        ),
                        if (isOrg &&
                            user.canViewMemberAudit &&
                            _orgMembers.isNotEmpty) ...[
                          const SizedBox(height: 16),
                          Material(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(12),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                              ),
                              child: DropdownButtonHideUnderline(
                                child: DropdownButton<String?>(
                                  value: _safeFilterMemberId,
                                  isExpanded: true,
                                  hint: const Text('Toute l’organisation'),
                                  items: [
                                    const DropdownMenuItem<String?>(
                                      value: null,
                                      child: Text('Toute l’organisation'),
                                    ),
                                    ..._orgMembers.map((m) {
                                      final id = m['id']?.toString();
                                      final name =
                                          '${m['nomComplet'] ?? m['email'] ?? id}'
                                              .trim();
                                      return DropdownMenuItem<String?>(
                                        value: id,
                                        child: Text(
                                          name.isEmpty ? '$id' : name,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      );
                                    }),
                                  ],
                                  onChanged: (v) {
                                    setState(() => _filterMemberId = v);
                                    _loadJournal();
                                  },
                                ),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 24, 20, 12),
                    child: Column(
                      children: [
                        TextField(
                          controller: _searchController,
                          onChanged: (value) =>
                              setState(() => _query = value.trim()),
                          decoration: const InputDecoration(
                            hintText: 'Rechercher...',
                            prefixIcon: Icon(Icons.search_rounded),
                            border: InputBorder.none,
                            filled: true,
                            fillColor: Colors.white,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: _FilterDropdown(
                                label: 'Action',
                                value: _selectedAction,
                                items: visibleActions,
                                itemLabelBuilder: (v) =>
                                    _actionLabel(v, isOrg: isOrg),
                                onChanged: (v) =>
                                    setState(() => _selectedAction = v!),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: _FilterDropdown(
                                label: 'Statut',
                                value: _selectedStatus,
                                items: _statuses,
                                itemLabelBuilder: _statusLabel,
                                onChanged: (v) =>
                                    setState(() => _selectedStatus = v!),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        _FilterDropdown(
                          label: 'Type entité',
                          value: _selectedEntityType,
                          items: visibleEntityTypes,
                          itemLabelBuilder: (e) {
                            if (e == 'ALL') return 'Tous les types';
                            switch (e) {
                              case 'DOCUMENT':
                                return 'Fichier';
                              case 'DOSSIER':
                                return 'Dossier';
                              case 'MEMBRE':
                                return 'Collaborateur';
                              case 'PARTAGE':
                                return 'Partage';
                              default:
                                return e;
                            }
                          },
                          onChanged: (v) =>
                              setState(() => _selectedEntityType = v!),
                        ),
                      ],
                    ),
                  ),
                ),
                if (_isLoading)
                  const SliverFillRemaining(
                    child: Center(child: CircularProgressIndicator()),
                  )
                else if (_errorMessage != null)
                  SliverFillRemaining(
                    child: Center(child: Text(_errorMessage!)),
                  )
                else if (filteredLogs.isEmpty)
                  const SliverFillRemaining(child: _EmptyAuditState())
                else
                  SliverPadding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 12,
                    ),
                    sliver: SliverList(
                      delegate: SliverChildBuilderDelegate((context, index) {
                        final log = filteredLogs[index];
                        return _LogCard(
                          log: log,
                          onTap: () => _showLogDetails(log),
                          formatDate: _formatDate,
                          statusColor: (s) => _statusColor(s, scheme),
                          actionIcon: _actionIcon,
                          actionLabel: (a) => _actionLabel(a, isOrg: isOrg),
                          statusLabel: _statusLabel,
                          resolveEntityType: _resolveEntityType,
                          entityBadgeLabel: _resolveEntityBadgeLabel,
                          entityTypeStyle: (t) => _entityTypeStyle(t, scheme),
                        );
                      }, childCount: filteredLogs.length),
                    ),
                  ),
              ],
            ),
          ),
          // Filigrane retiré du journal - uniquement sur SecureDocumentViewerScreen
        ],
      ),
    );
  }
}

class _AuditSummaryItem extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final Color? color;

  const _AuditSummaryItem({
    required this.label,
    required this.value,
    required this.icon,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: color ?? Colors.white60, size: 20),
            const SizedBox(height: 12),
            Text(
              value,
              style: TextStyle(
                color: color ?? Colors.white,
                fontSize: 20,
                fontWeight: FontWeight.w900,
              ),
            ),
            Text(
              label,
              style: const TextStyle(color: Colors.white54, fontSize: 10),
            ),
          ],
        ),
      ),
    );
  }
}

class _FilterDropdown extends StatelessWidget {
  final String label;
  final String value;
  final List<String> items;
  final String Function(String value)? itemLabelBuilder;
  final ValueChanged<String?> onChanged;

  const _FilterDropdown({
    required this.label,
    required this.value,
    required this.items,
    this.itemLabelBuilder,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: value,
          isExpanded: true,
          items: items
              .map(
                (e) => DropdownMenuItem(
                  value: e,
                  child: Text(
                    itemLabelBuilder?.call(e) ?? (e == 'ALL' ? 'Tous' : e),
                  ),
                ),
              )
              .toList(),
          onChanged: onChanged,
        ),
      ),
    );
  }
}

class _LogCard extends StatelessWidget {
  final Map<String, dynamic> log;
  final VoidCallback onTap;
  final String Function(String?) formatDate;
  final Color Function(String) statusColor;
  final IconData Function(String) actionIcon;
  final String Function(String) actionLabel;
  final String Function(String) statusLabel;
  final String Function(Map<String, dynamic>) resolveEntityType;
  final String Function(Map<String, dynamic>) entityBadgeLabel;
  final ({Color bg, Color fg, IconData icon}) Function(String) entityTypeStyle;

  const _LogCard({
    required this.log,
    required this.onTap,
    required this.formatDate,
    required this.statusColor,
    required this.actionIcon,
    required this.actionLabel,
    required this.statusLabel,
    required this.resolveEntityType,
    required this.entityBadgeLabel,
    required this.entityTypeStyle,
  });

  @override
  Widget build(BuildContext context) {
    final action = '${log['action'] ?? 'INCONNU'}';
    final status = '${log['statut'] ?? 'UNKNOWN'}';
    final date = formatDate('${log['timestamp'] ?? log['dateHeure'] ?? ''}');
    final color = statusColor(status);
    final entityType = resolveEntityType(log);
    final badgeLabel = entityBadgeLabel(log);
    final typeStyle = entityTypeStyle(entityType);

    return SurfaceCard(
      margin: const EdgeInsets.only(bottom: 12),
      padding: EdgeInsets.zero,
      child: ListTile(
        onTap: onTap,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        leading: Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(actionIcon(action), color: color, size: 20),
        ),
        title: Text(
          actionLabel(action),
          style: const TextStyle(fontWeight: FontWeight.w800),
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 4,
            children: [
              Text(date, style: const TextStyle(fontSize: 12)),
              if (log['utilisateurNom'] != null)
                Text(
                  '• ${log['utilisateurNom']}',
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: Colors.blueGrey,
                  ),
                ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: typeStyle.bg,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(typeStyle.icon, size: 12, color: typeStyle.fg),
                    const SizedBox(width: 4),
                    Text(
                      badgeLabel,
                      style: TextStyle(
                        color: typeStyle.fg,
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        trailing: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(999),
          ),
          child: Text(
            statusLabel(status),
            style: TextStyle(
              color: color,
              fontSize: 10,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ),
    );
  }
}

class _LogDetail extends StatelessWidget {
  final String label;
  final String value;

  const _LogDetail({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 12,
              color: Colors.grey,
            ),
          ),
          const SizedBox(height: 4),
          Text(value, style: const TextStyle(fontSize: 14)),
        ],
      ),
    );
  }
}

class _EmptyAuditState extends StatelessWidget {
  const _EmptyAuditState();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.history_toggle_off_rounded,
              size: 56,
              color: Colors.blueGrey.shade200,
            ),
            const SizedBox(height: 12),
            const Text(
              'Aucun événement trouvé',
              style: TextStyle(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 6),
            Text(
              'Ajustez les filtres ou rechargez le journal.',
              style: TextStyle(color: Colors.blueGrey.shade500, fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }
}
