import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';
import 'package:cryptography/cryptography.dart';
import 'package:flutter/material.dart';
import '../coffre_screen_protector.dart';
import '../services/custom_nature_store.dart';
import '../widgets/security_policy_scope.dart';
import 'package:provider/provider.dart';
import 'package:file_picker/file_picker.dart';
import '../providers/auth_provider.dart';
import '../providers/user_provider.dart';
import '../services/api_service.dart';
import '../services/auto_lock_service.dart';
import '../services/encryption_service.dart';
import '../services/key_manager_service.dart';
import '../services/file_saver.dart';
import '../models/document.dart';
import '../models/dossier.dart';
import '../models/nature_document.dart';
import '../theme/app_theme.dart';
import '../widgets/explorer_item.dart';

import 'journal_screen.dart';
import 'members_screen.dart';
import 'secure_document_viewer_screen.dart';
import 'settings_screen.dart';

enum _DocSort { nom, nature, lettre }

enum _DocViewMode { liste, cartes }

enum _DocTypeFilter { tous, pdf, images, office, autres }

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen>
    with WidgetsBindingObserver {
  final ApiService _apiService = ApiService();
  final EncryptionService _encryptionService = EncryptionService();
  final ScrollController _scrollController = ScrollController();
  List<Dossier> _dossiers = [];
  List<Document> _documents = [];
  Map<String, dynamic>? _stats;
  bool _isLoading = true;
  String? _loadError;
  String? _currentDossierId;
  final List<String?> _pathStack = [null];
  String _searchQuery = '';
  _DocSort _docSort = _DocSort.nom;
  _DocViewMode _docViewMode = _DocViewMode.liste;
  _DocTypeFilter _docTypeFilter = _DocTypeFilter.tous;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);

    // Démarrer le timer de verrouillage automatique
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final autoLock = Provider.of<AutoLockService>(context, listen: false);
      autoLock.resetTimer();
      _initializeAndLoad();
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);
    final autoLock = Provider.of<AutoLockService>(context, listen: false);

    // Verrouiller quand l'app passe en arrière-plan
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive) {
      autoLock.lockNow();
    }

    // Réappliquer la protection d'écran et réinitialiser le timer quand l'app revient
    if (state == AppLifecycleState.resumed) {
      coffreApplyScreenProtection(enable: true);
      autoLock.resetTimer();
    }
  }

  bool _needsFinalizationFromError(Object e) {
    final m = e.toString().toLowerCase();
    return m.contains('finalis') ||
        m.contains('coffre applicatif') ||
        m.contains('aucun coff') ||
        m.contains('regenerer vos cles') ||
        (m.contains('cles') && m.contains('incompatibles'));
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _initializeAndLoad() async {
    try {
      final userProvider = Provider.of<UserProvider>(context, listen: false);

      // Charger les données utilisateur (avec retry)
      await _loadUserWithRetry(userProvider);

      // Vérifier si le chargement a réussi
      if (!mounted) return;
      if (userProvider.userProfile == null) {
        setState(() {
          _isLoading = false;
          _loadError = 'Utilisateur non trouvé. Veuillez vous reconnecter.';
        });
        return;
      }

      await _checkKeysAndLoad();
    } catch (e) {
      if (!mounted) return;

      if (_needsFinalizationFromError(e)) {
        // If error indicates keys not finalized, use the new flow
        await _checkKeysAndLoad();
        return;
      }

      // Afficher l'erreur de manière lisible
      String errorMessage = _formatErrorMessage(e.toString());

      setState(() {
        _isLoading = false;
        _loadError = errorMessage;
      });
    }
  }

  /// Charge les données utilisateur avec retry automatique
  Future<void> _loadUserWithRetry(UserProvider userProvider) async {
    const maxRetries = 2;
    Exception? lastError;

    for (int attempt = 1; attempt <= maxRetries; attempt++) {
      try {
        debugPrint('[DEBUG] Loading user data (attempt $attempt/$maxRetries)');
        await userProvider.loadUser();
        debugPrint('[DEBUG] User data loaded successfully');
        return; // Succès
      } catch (e) {
        lastError = e is Exception ? e : Exception(e.toString());
        debugPrint('[WARN] User load attempt $attempt failed: $e');

        if (attempt < maxRetries) {
          // Attendre avant de réessayer
          await Future.delayed(Duration(milliseconds: 500 * attempt));
        }
      }
    }

    // Tous les essais ont échoué
    throw lastError ?? Exception('Échec du chargement des données utilisateur');
  }

  /// Formate les messages d'erreur pour l'utilisateur
  String _formatErrorMessage(String errorMsg) {
    // Nettoyer le message
    if (errorMsg.contains('Exception:')) {
      errorMsg = errorMsg.split('Exception:').last.trim();
    }

    // Messages spécifiques
    if (errorMsg.contains('401') ||
        errorMsg.contains('Unauthorized') ||
        errorMsg.toLowerCase().contains('utilisateur non connect')) {
      // Automatically logout and redirect to login
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          final auth = Provider.of<AuthProvider>(context, listen: false);
          final autoLock = Provider.of<AutoLockService>(context, listen: false);
          auth.logout();
          autoLock.unlock();
        }
      });
      return 'Session expirée. Redirection vers la page de connexion...';
    } else if (errorMsg.contains('403') || errorMsg.contains('Forbidden')) {
      return 'Accès non autorisé. Contactez un administrateur.';
    } else if (errorMsg.toLowerCase().contains('user') &&
        (errorMsg.toLowerCase().contains('not found') ||
            errorMsg.toLowerCase().contains('trouve'))) {
      return 'Utilisateur non trouvé. Veuillez vous reconnecter.';
    } else if (errorMsg.contains('Socket') || errorMsg.contains('network')) {
      return 'Problème de réseau. Vérifiez votre connexion internet.';
    } else if (errorMsg.contains('timeout') || errorMsg.contains('délai')) {
      return 'Le serveur met trop de temps à répondre. Réessayez.';
    } else if (errorMsg.contains('500') || errorMsg.contains('Interne')) {
      return 'Erreur serveur. Veuillez réessayer plus tard.';
    }

    // Message par défaut (nettoyé)
    return 'Une erreur est survenue: $errorMsg';
  }

  Future<void> _checkKeysAndLoad() async {
    try {
      final userProvider = Provider.of<UserProvider>(context, listen: false);

      // Utiliser les données déjà chargées au lieu de rappeler getMe()
      final userData = userProvider.userProfile;
      if (userData == null) {
        throw Exception('Données utilisateur non disponibles');
      }

      final keysFinalized = userData['keysFinalized'] as bool? ?? false;

      if (!mounted) return;
      final keyManager = Provider.of<KeyManagerService>(context, listen: false);

      if (!keysFinalized) {
        // Compte NON finalisé: proposer la finalisation
        await _showFinalizationDialog();
      } else if (keyManager.encryptionKeyPair == null) {
        // Compte finalisé mais clés non chargées en mémoire: proposer le déverrouillage
        await _showUnlockDialog();
      }

      // Charger le contenu
      await _loadContent();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _loadError = _formatErrorMessage(e.toString());
      });
    }
  }

  Future<void> _showFinalizationDialog() async {
    final keyManager = Provider.of<KeyManagerService>(context, listen: false);
    final passwordController = TextEditingController();
    final confirmController = TextEditingController();
    bool isSettingUp = false;
    StateSetter? setDialogState;

    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setState) {
            setDialogState = setState;
            return AlertDialog(
              title: const Text('Finaliser votre compte'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    'C\'est votre premiere connexion. Veuillez definir votre mot de passe maitre.',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: passwordController,
                    decoration: const InputDecoration(
                      labelText: 'Mot de passe maitre',
                      border: OutlineInputBorder(),
                    ),
                    obscureText: true,
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: confirmController,
                    decoration: const InputDecoration(
                      labelText: 'Confirmer le mot de passe',
                      border: OutlineInputBorder(),
                    ),
                    obscureText: true,
                  ),
                  const SizedBox(height: 20),
                  if (isSettingUp)
                    const Column(
                      children: [
                        CircularProgressIndicator(),
                        SizedBox(height: 10),
                        Text('Generation des cles en cours...'),
                      ],
                    ),
                ],
              ),
              actions: [
                ElevatedButton(
                  onPressed: isSettingUp
                      ? null
                      : () async {
                          if (passwordController.text.isEmpty ||
                              passwordController.text !=
                                  confirmController.text) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text(
                                  'Les mots de passe ne correspondent pas',
                                ),
                              ),
                            );
                            return;
                          }
                          final nav = Navigator.of(dialogContext);
                          setDialogState!(() => isSettingUp = true);
                          try {
                            final recoveryKey = await keyManager.setupNewKeys(
                              passwordController.text,
                            );
                            nav.pop();
                            final keysLoaded =
                                keyManager.encryptionKeyPair != null;
                            if (!keysLoaded) {
                              throw Exception(
                                'Les cles n ont pas ete chargees en memoire apres la finalisation.',
                              );
                            }
                            if (!mounted) return;
                            await showDialog(
                              context: this.context,
                              barrierDismissible: false,
                              builder: (context) => AlertDialog(
                                title: const Text(
                                  'Sauvegardez votre cle de secours',
                                ),
                                content: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Text(
                                      'Voici votre CLE DE SECOURS. Elle est indispensable si vous oubliez votre mot de passe maitre.',
                                      style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                    const SizedBox(height: 16),
                                    SelectableText(
                                      recoveryKey,
                                      style: const TextStyle(
                                        fontFamily: 'monospace',
                                        fontSize: 18,
                                        color: Colors.blue,
                                      ),
                                    ),
                                  ],
                                ),
                                actions: [
                                  ElevatedButton(
                                    onPressed: () => Navigator.pop(context),
                                    child: const Text('J\'ai sauvegarde'),
                                  ),
                                ],
                              ),
                            );
                            if (!mounted) return;
                            await _loadContent();
                          } catch (e) {
                            if (mounted) {
                              setDialogState!(() => isSettingUp = false);
                              ScaffoldMessenger.of(this.context).showSnackBar(
                                SnackBar(content: Text('Erreur: $e')),
                              );
                            }
                          }
                        },
                  child: const Text('Generer mes cles'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Future<void> _showUnlockDialog() async {
    final controller = TextEditingController();
    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        title: const Text('Deverrouiller le coffre'),
        content: TextField(
          controller: controller,
          decoration: const InputDecoration(labelText: 'Mot de passe maître'),
          obscureText: true,
        ),
        actions: [
          TextButton(
            onPressed: () {
              // Fermer le dialog et retourner à la page de login
              Navigator.of(context).pop();
              Navigator.of(context).pushNamedAndRemoveUntil('/', (_) => false);
            },
            child: const Text(
              'Se reconnecter',
              style: TextStyle(color: Colors.grey),
            ),
          ),
          ElevatedButton(
            onPressed: () async {
              if (controller.text.isNotEmpty) {
                try {
                  final keyManager = Provider.of<KeyManagerService>(
                    context,
                    listen: false,
                  );
                  await keyManager.initializeKeys(controller.text);
                  if (!context.mounted) return;
                  Navigator.pop(context);
                  await _loadContent();
                } catch (e) {
                  if (!context.mounted) return;
                  final msg = e.toString();
                  if (msg.contains('Mot de passe maitre incorrect')) {
                    final keyManager = Provider.of<KeyManagerService>(
                      context,
                      listen: false,
                    );
                    final ok = await _showRecoveryRewrapDialog(keyManager);
                    if (!context.mounted) return;
                    if (ok == true) {
                      Navigator.pop(context);
                      await _loadContent();
                      return;
                    }
                  }
                  ScaffoldMessenger.of(
                    context,
                  ).showSnackBar(SnackBar(content: Text('Erreur: $e')));
                }
              }
            },
            child: const Text('Déverrouiller'),
          ),
        ],
      ),
    );
  }

  Future<bool?> _showRecoveryRewrapDialog(KeyManagerService keyManager) async {
    final recoveryController = TextEditingController();
    final newPasswordController = TextEditingController();
    final confirmController = TextEditingController();
    bool busy = false;
    final rootContext = context;

    Future<bool?> res = showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Récupération'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Votre mot de passe maître ne correspond pas. '
                'Entrez la clé de secours pour définir un nouveau mot de passe maître.',
              ),
              const SizedBox(height: 12),
              TextField(
                controller: recoveryController,
                decoration: const InputDecoration(labelText: 'Clé de secours'),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: newPasswordController,
                decoration: const InputDecoration(
                  labelText: 'Nouveau mot de passe maître',
                ),
                obscureText: true,
              ),
              const SizedBox(height: 8),
              TextField(
                controller: confirmController,
                decoration: const InputDecoration(
                  labelText: 'Confirmer le mot de passe',
                ),
                obscureText: true,
              ),
            ],
          ),
          actions: [
            ElevatedButton(
              onPressed: busy
                  ? null
                  : () async {
                      if (recoveryController.text.trim().isEmpty) return;
                      if (newPasswordController.text.length < 10) return;
                      if (newPasswordController.text !=
                          confirmController.text) {
                        return;
                      }
                      setDialogState(() => busy = true);
                      try {
                        await keyManager.rewrapMasterPasswordWithRecovery(
                          recoveryKey: recoveryController.text,
                          newPassword: newPasswordController.text,
                        );
                        if (!context.mounted) return;
                        Navigator.pop(context, true);
                      } catch (e) {
                        if (!context.mounted) return;
                        setDialogState(() => busy = false);
                        if (!rootContext.mounted) return;
                        ScaffoldMessenger.of(
                          rootContext,
                        ).showSnackBar(SnackBar(content: Text('Erreur: $e')));
                      }
                    },
              child: busy
                  ? const CircularProgressIndicator(color: Colors.white)
                  : const Text('Valider'),
            ),
          ],
        ),
      ),
    );

    final result = await res;
    recoveryController.dispose();
    newPasswordController.dispose();
    confirmController.dispose();
    return result;
  }

  Future<void> _loadContent() async {
    if (!mounted) {
      return;
    }

    setState(() {
      _isLoading = true;
      _loadError = null;
    });

    try {
      final userProvider = Provider.of<UserProvider>(context, listen: false);
      final orgId = userProvider.currentOrganisationId;
      final userId = userProvider.userProfile?['id'];
      final mineOnlyInOrg = userProvider.orgMemberScopedView;

      if (userId == null) {
        throw Exception('Utilisateur non connecté');
      }

      List<Dossier> dossiers;
      List<Document> documents;
      Map<String, dynamic> stats;

      // Charger les données avec timeout
      if (orgId == null) {
        dossiers = await _apiService.getDossiers(parentId: _currentDossierId);
        documents = await _apiService.getDocuments(
          dossierId: _currentDossierId,
        );
        stats = await _apiService.getDashboardStats(utilisateurId: userId);
      } else {
        dossiers = await _apiService.getDossiersByOrganisation(
          orgId,
          parentId: _currentDossierId,
          mineOnly: mineOnlyInOrg,
        );
        documents = await _apiService.getDocumentsByOrganisation(
          orgId,
          dossierId: _currentDossierId,
          mineOnly: mineOnlyInOrg,
        );
        stats = await _apiService.getDashboardStats(
          organisationId: orgId,
          utilisateurId: userId,
          mineOnly: mineOnlyInOrg,
        );
      }

      if (!mounted) return;

      setState(() {
        _dossiers = dossiers;
        _documents = documents;
        _stats = stats;
        _isLoading = false;
        _loadError = null;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _isLoading = false;
        _loadError = _formatErrorMessage(e.toString());
      });
    }
  }

  void _navigateToDossier(String? id) {
    setState(() {
      _currentDossierId = id;
      _pathStack.add(id);
    });
    _loadContent();
  }

  void _goBack() {
    if (_pathStack.length > 1) {
      _pathStack.removeLast();
      setState(() {
        _currentDossierId = _pathStack.last;
      });
      _loadContent();
    }
  }

  Future<void> _showUploadDocumentSheet() async {
    final customLabels = await CustomNatureStore.load();
    if (!mounted) return;
    final customNatureLabels = List<String>.from(customLabels);
    customNatureLabels.sort(
      (a, b) => a.toLowerCase().compareTo(b.toLowerCase()),
    );
    String selectedNature = 'AUTRE';
    String? selectedCustomNatureLabel;
    final autreController = TextEditingController();
    final userProvider = Provider.of<UserProvider>(context, listen: false);
    final orgId = userProvider.currentOrganisationId;
    final isOrg = orgId != null && orgId.isNotEmpty;
    String visibility = 'PRIVATE';
    final selectedRoles = <String>{};
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return Padding(
          padding: EdgeInsets.only(
            left: 24,
            right: 24,
            top: 8,
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
          ),
          child: StatefulBuilder(
            builder: (context, setModalState) {
              return Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Nouveau document',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w900,
                      color: const Color(0xFF081A2F),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Indiquez la nature du document (classement et politique de sécurité).',
                    style: TextStyle(color: Colors.blueGrey[600], fontSize: 13),
                  ),
                  const SizedBox(height: 20),
                  Builder(
                    builder: (context) {
                      final dropdownItems = [
                        ...NatureDocumentOption.all.map(
                          (o) => DropdownMenuItem(
                            value: o.apiValue,
                            child: Text(
                              o.apiValue == 'AUTRE'
                                  ? 'Autre (saisie)'
                                  : o.label,
                            ),
                          ),
                        ),
                        ...customNatureLabels.map(
                          (label) => DropdownMenuItem(
                            value: 'AUTRE::$label',
                            child: Text('Autre - $label'),
                          ),
                        ),
                      ];
                      return DropdownButtonFormField<String>(
                        key: ValueKey<String>(selectedNature),
                        initialValue: selectedNature,
                        decoration: const InputDecoration(
                          labelText: 'Nature du document',
                        ),
                        items: dropdownItems,
                        onChanged: (v) {
                          if (v == null) return;
                          setModalState(() {
                            selectedNature = v;
                            if (v.startsWith('AUTRE::')) {
                              selectedCustomNatureLabel = v.substring(7);
                              autreController.text = selectedCustomNatureLabel!;
                            } else if (v == 'AUTRE') {
                              selectedCustomNatureLabel = null;
                            } else {
                              selectedCustomNatureLabel = null;
                              autreController.clear();
                            }
                          });
                        },
                      );
                    },
                  ),
                  const SizedBox(height: 8),
                  Builder(
                    builder: (context) {
                      final selectedApiNature =
                          selectedNature.startsWith('AUTRE::')
                          ? 'AUTRE'
                          : selectedNature;
                      final selectedOption = NatureDocumentOption.all
                          .where((o) => o.apiValue == selectedApiNature)
                          .toList();
                      final helper = selectedNature.startsWith('AUTRE::')
                          ? 'Nature personnalisée enregistrée.'
                          : (selectedOption.isEmpty
                                ? null
                                : selectedOption.first.description);
                      if (helper == null) return const SizedBox.shrink();
                      return Text(
                        helper,
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.blueGrey[500],
                        ),
                      );
                    },
                  ),
                  if (selectedNature == 'AUTRE' ||
                      selectedNature.startsWith('AUTRE::')) ...[
                    const SizedBox(height: 16),
                    TextField(
                      controller: autreController,
                      decoration: const InputDecoration(
                        labelText: 'Précisez la nature (obligatoire)',
                        hintText: 'Ex. Attestation employeur',
                      ),
                    ),
                    if (customNatureLabels.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: customNatureLabels
                            .map(
                              (l) => InputChip(
                                label: Text(l),
                                onPressed: () {
                                  setModalState(() {
                                    selectedNature = 'AUTRE::$l';
                                    selectedCustomNatureLabel = l;
                                    autreController.text = l;
                                  });
                                },
                                onDeleted: () async {
                                  final confirm = await showDialog<bool>(
                                    context: context,
                                    builder: (dialogContext) => AlertDialog(
                                      title: const Text(
                                        'Supprimer la nature ?',
                                      ),
                                      content: Text(
                                        'Voulez-vous supprimer "$l" de la liste des natures personnalisées ?',
                                      ),
                                      actions: [
                                        TextButton(
                                          onPressed: () => Navigator.pop(
                                            dialogContext,
                                            false,
                                          ),
                                          child: const Text('Annuler'),
                                        ),
                                        FilledButton(
                                          onPressed: () => Navigator.pop(
                                            dialogContext,
                                            true,
                                          ),
                                          child: const Text('Supprimer'),
                                        ),
                                      ],
                                    ),
                                  );
                                  if (confirm != true) return;
                                  await CustomNatureStore.remove(l);
                                  if (!context.mounted) return;
                                  setModalState(() {
                                    customNatureLabels.remove(l);
                                    if (selectedCustomNatureLabel == l ||
                                        selectedNature == 'AUTRE::$l') {
                                      selectedCustomNatureLabel = null;
                                      selectedNature = 'AUTRE';
                                      autreController.clear();
                                    }
                                  });
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text('Nature "$l" supprimée.'),
                                    ),
                                  );
                                },
                              ),
                            )
                            .toList(),
                      ),
                    ],
                    const SizedBox(height: 10),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton.icon(
                        onPressed: () async {
                          final label = autreController.text.trim();
                          if (label.isEmpty) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text(
                                  'Saisissez un libellé avant de l’ajouter.',
                                ),
                              ),
                            );
                            return;
                          }
                          await CustomNatureStore.add(label);
                          if (!context.mounted) return;
                          setModalState(() {
                            final exists = customNatureLabels.any(
                              (e) => e.toLowerCase() == label.toLowerCase(),
                            );
                            if (!exists) customNatureLabels.add(label);
                            customNatureLabels.sort(
                              (a, b) =>
                                  a.toLowerCase().compareTo(b.toLowerCase()),
                            );
                            selectedNature = 'AUTRE::$label';
                            selectedCustomNatureLabel = label;
                          });
                        },
                        icon: const Icon(Icons.add_rounded),
                        label: const Text('Ajouter à la liste des natures'),
                      ),
                    ),
                  ],
                  if (isOrg) ...[
                    const SizedBox(height: 18),
                    DropdownButtonFormField<String>(
                      initialValue: visibility,
                      decoration: const InputDecoration(
                        labelText: 'Visibilité',
                      ),
                      items: const [
                        DropdownMenuItem(
                          value: 'PRIVATE',
                          child: Text('Privé (moi seul)'),
                        ),
                        DropdownMenuItem(
                          value: 'ORG_ALL_MEMBERS',
                          child: Text('Tous les membres de l’organisation'),
                        ),
                        DropdownMenuItem(
                          value: 'ORG_ADMINS_ONLY',
                          child: Text('Seuls les administrateurs'),
                        ),
                        DropdownMenuItem(
                          value: 'ORG_ROLES',
                          child: Text('Sélectionner des rôles spécifiques'),
                        ),
                      ],
                      onChanged: (v) {
                        if (v == null) return;
                        setModalState(() => visibility = v);
                      },
                    ),
                    if (visibility == 'ORG_ROLES') ...[
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        children: [
                          _RoleChip(
                            label: 'Administrateurs',
                            selected: selectedRoles.contains('ORG_ADMIN'),
                            onTap: () => setModalState(() {
                              if (!selectedRoles.add('ORG_ADMIN')) {
                                selectedRoles.remove('ORG_ADMIN');
                              }
                            }),
                          ),
                          _RoleChip(
                            label: 'Gestionnaires',
                            selected: selectedRoles.contains('ORG_MANAGER'),
                            onTap: () => setModalState(() {
                              if (!selectedRoles.add('ORG_MANAGER')) {
                                selectedRoles.remove('ORG_MANAGER');
                              }
                            }),
                          ),
                          _RoleChip(
                            label: 'Consultants',
                            selected: selectedRoles.contains('ORG_CONSULTANT'),
                            onTap: () => setModalState(() {
                              if (!selectedRoles.add('ORG_CONSULTANT')) {
                                selectedRoles.remove('ORG_CONSULTANT');
                              }
                            }),
                          ),
                        ],
                      ),
                    ],
                  ],
                  const SizedBox(height: 24),
                  FilledButton.icon(
                    onPressed: () async {
                      final selectedApiNature =
                          selectedNature.startsWith('AUTRE::')
                          ? 'AUTRE'
                          : selectedNature;
                      String? lib;
                      if (selectedApiNature == 'AUTRE') {
                        lib =
                            selectedCustomNatureLabel ??
                            autreController.text.trim();
                        if (lib.isEmpty) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text(
                                'Renseignez le nom de la nature pour « Autre ».',
                              ),
                            ),
                          );
                          return;
                        }
                        await CustomNatureStore.add(lib);
                      }
                      if (!ctx.mounted) return;
                      Navigator.pop(ctx);
                      await _pickAndUploadWithNature(
                        selectedApiNature,
                        natureLibelle: lib,
                        visibility: isOrg ? visibility : null,
                        visibilityRoles: selectedRoles.toList(),
                      );
                    },
                    icon: const Icon(Icons.folder_open_rounded),
                    label: const Text('Choisir un fichier et chiffrer'),
                  ),
                ],
              );
            },
          ),
        );
      },
    );
  }

  Future<void> _pickAndUploadWithNature(
    String natureApi, {
    String? natureLibelle,
    String? visibility,
    List<String>? visibilityRoles,
  }) async {
    final result = await FilePicker.pickFiles(withData: true);
    if (result == null || result.files.single.bytes == null) return;
    if (!mounted) return;

    final userProvider = Provider.of<UserProvider>(context, listen: false);
    final orgId = userProvider.currentOrganisationId;

    try {
      // Vérifier les clés via le backend (source de vérité)
      final userData = await _apiService.getMe();
      final keysFinalized = userData['keysFinalized'] as bool? ?? false;
      if (!keysFinalized) {
        throw Exception(
          'Clés de chiffrement non finalisées. Veuillez finaliser votre compte.',
        );
      }

      // Vérifier que les clés sont chargées en mémoire
      if (!mounted) return;
      final keyManager = Provider.of<KeyManagerService>(context, listen: false);
      if (keyManager.encryptionKeyPair == null) {
        throw Exception(
          'Clés de chiffrement non chargées. Veuillez déverrouiller votre coffre '
          'en entrant votre mot de passe maître.',
        );
      }

      final publicKeyBase64 = userData['publicEncryptionKeyBase64'] as String?;
      if (publicKeyBase64 == null || publicKeyBase64.isEmpty) {
        throw Exception('Clé publique manquante');
      }

      final publicKeyBytes = base64Decode(publicKeyBase64);
      if (publicKeyBytes.length != 32) {
        throw Exception(
          'Clé de chiffrement invalide (${publicKeyBytes.length} octets).',
        );
      }

      final fileBytes = Uint8List.fromList(result.files.single.bytes!);
      final dek = await _encryptionService.generateDEK();

      final encryptedFile = await _encryptionService.encryptData(
        fileBytes,
        dek,
      );

      final wrappedDEK = await _encryptionService.wrapDEK(dek, publicKeyBytes);

      String? initialAccessesJson;
      String? visibilityRolesCsv;
      if (orgId != null && orgId.isNotEmpty && visibility != null) {
        final members = await _apiService.getOrganisationMembers(orgId);
        final recipients = <Map<String, dynamic>>[];
        final selected = (visibilityRoles ?? const <String>[]).toSet();
        visibilityRolesCsv = selected.isEmpty ? null : selected.join(',');

        bool shouldIncludeRole(String role) {
          final r = role.toString();
          final isAdmin = r == 'ORG_SUPER_ADMIN' || r == 'ORG_ADMIN';
          if (visibility == 'ORG_ALL_MEMBERS') return true;
          if (visibility == 'ORG_ADMINS_ONLY') return isAdmin;
          if (visibility == 'ORG_ROLES') return isAdmin || selected.contains(r);
          return isAdmin;
        }

        for (final m in members) {
          if (m is! Map) continue;
          final id = m['id']?.toString();
          final role = m['role']?.toString() ?? '';
          final pk = m['publicEncryptionKeyBase64']?.toString();
          if (id == null || id.isEmpty) continue;
          if (id == userProvider.userProfile?['id']?.toString()) continue;
          if (pk == null || pk.isEmpty) continue;
          if (!shouldIncludeRole(role)) continue;
          final pkBytes = base64Decode(pk);
          if (pkBytes.length != 32) {
            throw Exception(
              'Clé de chiffrement invalide pour un membre (${pkBytes.length} octets). '
              'Ce membre doit finaliser son compte.',
            );
          }
          final wrap = await _encryptionService.wrapDEK(dek, pkBytes);
          recipients.add({
            'recipientId': id,
            'permission': 'READ',
            'encryptedDEKForUserBase64': base64Encode(wrap['encryptedDEK']),
            'ivDEKBase64': base64Encode(wrap['nonce']),
            'macDEKBase64': base64Encode(wrap['mac']),
            'senderPublicKeyBase64': base64Encode(wrap['senderPublicKey']),
          });
        }
        if (recipients.isNotEmpty) {
          initialAccessesJson = jsonEncode(recipients);
        }
      }

      await _apiService.uploadDocument(
        fileBytes: encryptedFile['cipherText'],
        fileName: result.files.single.name,
        nature: natureApi,
        natureLibelle: natureApi == 'AUTRE' ? natureLibelle : null,
        encryptedDEK: base64Encode(wrappedDEK['encryptedDEK']),
        ivDEK: base64Encode(wrappedDEK['nonce']),
        ivFile: base64Encode(encryptedFile['nonce']),
        macDEK: base64Encode(wrappedDEK['mac']),
        macFile: base64Encode(encryptedFile['mac']),
        senderPublicKey: base64Encode(wrappedDEK['senderPublicKey']),
        signature: _encryptionService.generateSignature(fileBytes),
        dossierId: _currentDossierId,
        organisationId: orgId,
        visibility: visibility,
        visibilityRoles: visibilityRolesCsv,
        initialAccessesJson: initialAccessesJson,
      );

      // Show success message
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('Document uploadé avec succès'),
            backgroundColor: const Color(0xFF1E8E5A),
            behavior: SnackBarBehavior.floating,
          ),
        );

        // Reload content with a small delay to ensure backend has processed
        await Future.delayed(const Duration(milliseconds: 500));
        if (mounted) {
          await _loadContent();
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erreur upload: $e'),
            backgroundColor: Colors.red,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  Future<void> _showCreateDossierDialog() async {
    final controller = TextEditingController();
    await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Nouveau dossier'),
        content: TextField(
          controller: controller,
          decoration: const InputDecoration(labelText: 'Nom'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Annuler'),
          ),
          ElevatedButton(
            onPressed: () async {
              if (controller.text.isEmpty) return;
              final userProvider = Provider.of<UserProvider>(
                context,
                listen: false,
              );
              final nav = Navigator.of(context);
              final orgId = userProvider.currentOrganisationId;

              await _apiService.createDossier(
                controller.text,
                parentId: _currentDossierId,
                organisationId: orgId,
              );
              if (!mounted) return;
              nav.pop();
              _loadContent();
            },
            child: const Text('Créer'),
          ),
        ],
      ),
    );
  }

  bool _allowExportToDevice(UserProvider user, Document doc) {
    if (!doc.canDownload) {
      return false;
    }
    if (user.isCurrentContextOrganisation && user.isOrgConsultantOnly) {
      return false;
    }
    return true;
  }

  // Méthode supprimée - maintenant gérée par le watermark dynamique avec userEmail et organisationName

  Future<Uint8List?> _decryptDocumentBytes(
    Document doc, {
    bool forExport = false,
  }) async {
    try {
      final keyManager = Provider.of<KeyManagerService>(context, listen: false);
      final encryptedBytes = forExport
          ? await _apiService.downloadDocumentForExport(doc.id)
          : await _apiService.downloadDocument(doc.id);

      final dek = await _encryptionService.unwrapDEK(
        encryptedDEK: base64Decode(doc.encryptedDEK),
        nonce: base64Decode(doc.ivDEK),
        mac: base64Decode(doc.macDEK),
        senderPublicKeyBytes: base64Decode(doc.senderPublicKey),
        myKeyPair: keyManager.encryptionKeyPair!,
      );

      return _encryptionService.decryptData(
        encryptedBytes,
        dek,
        base64Decode(doc.ivFile),
        base64Decode(doc.macFile),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Erreur: $e')));
      }
      return null;
    }
  }

  Future<void> _openDocumentViewer(Document doc) async {
    final bytes = await _decryptDocumentBytes(doc);
    if (!mounted || bytes == null) {
      return;
    }
    final user = Provider.of<UserProvider>(context, listen: false);
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => SecureDocumentViewerScreen(
          bytes: bytes,
          fileName: doc.nom,
          mimeType: doc.mimeType,
          watermarkLabel: doc.nom,
          userEmail: user.userProfile?['email'] as String?,
          organisationName: user.isCurrentContextOrganisation
              ? user.currentOrganisationNom
              : null,
          allowExportToDevice: _allowExportToDevice(user, doc),
        ),
      ),
    );
  }

  Future<void> _exportDocumentToDevice(Document doc) async {
    final user = Provider.of<UserProvider>(context, listen: false);
    if (!_allowExportToDevice(user, doc)) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Export desactive pour ce document ou ce role dans l\'organisation.',
            ),
          ),
        );
      }
      return;
    }
    final bytes = await _decryptDocumentBytes(doc, forExport: true);
    if (!mounted || bytes == null) {
      return;
    }
    await FileSaver.saveAndOpen(bytes, doc.nom);
  }

  void _showDocumentOptions(Document doc) {
    final user = Provider.of<UserProvider>(context, listen: false);
    final canExport = _allowExportToDevice(user, doc);
    final isOrg = user.currentOrganisationId != null;
    final isOwner =
        doc.ownerId.toString() == user.userProfile?['id']?.toString();
    final canManageAccess = isOrg && (user.canManageOrgMembers || isOwner);
    showModalBottomSheet(
      context: context,
      builder: (context) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            leading: const Icon(Icons.visibility_rounded),
            title: const Text('Consulter'),
            onTap: () {
              Navigator.pop(context);
              _openDocumentViewer(doc);
            },
          ),
          if (canExport)
            ListTile(
              leading: const Icon(Icons.download_rounded),
              title: const Text('Enregistrer sur l\'appareil'),
              onTap: () {
                Navigator.pop(context);
                _exportDocumentToDevice(doc);
              },
            ),
          ListTile(
            leading: const Icon(Icons.share_rounded),
            title: const Text('Partager'),
            onTap: () {
              Navigator.pop(context);
              _showShareOptions(doc);
            },
          ),
          if (canManageAccess)
            ListTile(
              leading: const Icon(Icons.manage_accounts_rounded),
              title: const Text('Gérer les accès'),
              onTap: () {
                Navigator.pop(context);
                _showManageDocumentAccessDialog(doc);
              },
            ),
          ListTile(
            leading: const Icon(Icons.edit_rounded),
            title: const Text('Renommer'),
            onTap: () {
              Navigator.pop(context);
              _showRenameDocumentDialog(doc);
            },
          ),
          ListTile(
            leading: const Icon(Icons.delete_rounded, color: Colors.red),
            title: const Text('Supprimer', style: TextStyle(color: Colors.red)),
            onTap: () async {
              Navigator.pop(context);
              await _apiService.deleteDocument(doc.id);
              _loadContent();
            },
          ),
        ],
      ),
    );
  }

  String _permissionLabel(String p) {
    switch (p) {
      case 'READ':
        return 'Lecture';
      case 'WRITE':
        return 'Modification';
      case 'DELETE':
        return 'Suppression';
      case 'SHARE':
        return 'Partage';
      case 'DOWNLOAD':
        return 'Téléchargement';
      default:
        return p;
    }
  }

  void _showManageDocumentAccessDialog(Document doc) {
    showDialog(
      context: context,
      builder: (ctx) {
        var initialized = false;
        var isLoading = true;
        String? error;
        var accesses = <Map<String, dynamic>>[];

        return StatefulBuilder(
          builder: (context, setSt) {
            if (!initialized) {
              initialized = true;
              _apiService
                  .listDocumentAccess(documentId: doc.id)
                  .then(
                    (v) => setSt(() {
                      isLoading = false;
                      accesses = v
                          .whereType<Map>()
                          .map((e) => Map<String, dynamic>.from(e))
                          .toList();
                    }),
                  )
                  .catchError(
                    (e) => setSt(() {
                      isLoading = false;
                      error = e.toString();
                    }),
                  );
            }

            if (isLoading) {
              return const AlertDialog(
                content: SizedBox(
                  height: 120,
                  child: Center(child: CircularProgressIndicator()),
                ),
              );
            }

            if (error != null) {
              return AlertDialog(
                title: const Text('Accès du document'),
                content: Text('Impossible de charger les accès: $error'),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(ctx),
                    child: const Text('Fermer'),
                  ),
                ],
              );
            }

            return AlertDialog(
              title: Text('Accès — ${doc.nom}'),
              content: SizedBox(
                width: 520,
                height: 320,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Personnes ayant accès à ce document :',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: Colors.grey,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Expanded(
                      child: accesses.isEmpty
                          ? const Center(child: Text('Aucun accès partagé.'))
                          : ListView.builder(
                              itemCount: accesses.length,
                              itemBuilder: (context, i) {
                                final a = accesses[i];
                                final uid = '${a['utilisateurId'] ?? ''}';
                                final email = '${a['email'] ?? uid}';
                                final perm =
                                    '${a['niveauPermission'] ?? a['permission'] ?? 'READ'}';
                                return ListTile(
                                  contentPadding: EdgeInsets.zero,
                                  leading: const Icon(Icons.person_rounded),
                                  title: Text(email),
                                  subtitle: Text(
                                    'Accès : ${_permissionLabel(perm)}',
                                  ),
                                  trailing: IconButton(
                                    icon: const Icon(
                                      Icons.person_remove_rounded,
                                    ),
                                    onPressed: () async {
                                      try {
                                        await _apiService.revokeDocumentAccess(
                                          documentId: doc.id,
                                          recipientId: uid,
                                        );
                                        if (!context.mounted) return;
                                        setSt(() {
                                          accesses.removeAt(i);
                                        });
                                        ScaffoldMessenger.of(
                                          context,
                                        ).showSnackBar(
                                          const SnackBar(
                                            content: Text('Accès révoqué'),
                                            behavior: SnackBarBehavior.floating,
                                          ),
                                        );
                                      } catch (e) {
                                        if (!context.mounted) return;
                                        ScaffoldMessenger.of(
                                          context,
                                        ).showSnackBar(
                                          SnackBar(
                                            content: Text('Erreur: $e'),
                                            backgroundColor: Colors.red,
                                            behavior: SnackBarBehavior.floating,
                                          ),
                                        );
                                      }
                                    },
                                  ),
                                );
                              },
                            ),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('Fermer'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  void _showShareOptions(Document doc) {
    showModalBottomSheet(
      context: context,
      builder: (context) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            leading: const Icon(Icons.person_add_rounded),
            title: const Text('Partager avec un utilisateur'),
            onTap: () {
              Navigator.pop(context);
              _showShareDialog(doc);
            },
          ),
          ListTile(
            leading: const Icon(Icons.link_rounded),
            title: const Text('Lien de partage public'),
            onTap: () {
              Navigator.pop(context);
              _createSharingLink(doc);
            },
          ),
        ],
      ),
    );
  }

  Future<void> _showShareDialog(Document doc) async {
    final controller = TextEditingController();
    await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Partager'),
        content: TextField(
          controller: controller,
          decoration: const InputDecoration(labelText: 'Email destinataire'),
        ),
        actions: [
          ElevatedButton(
            onPressed: () async {
              final keyManager = Provider.of<KeyManagerService>(
                context,
                listen: false,
              );
              final messenger = ScaffoldMessenger.of(context);
              final nav = Navigator.of(context);

              try {
                final user = await _apiService.findUserByEmail(controller.text);
                final recipientId = user['id'];
                final recipientPubKeyBase64 = user['publicEncryptionKeyBase64'];

                final dek = await _encryptionService.unwrapDEK(
                  encryptedDEK: base64Decode(doc.encryptedDEK),
                  nonce: base64Decode(doc.ivDEK),
                  mac: base64Decode(doc.macDEK),
                  senderPublicKeyBytes: base64Decode(doc.senderPublicKey),
                  myKeyPair: keyManager.encryptionKeyPair!,
                );

                final rewrapped = await _encryptionService.wrapDEK(
                  dek,
                  base64Decode(recipientPubKeyBase64),
                );

                await _apiService.shareWithUser(
                  documentId: doc.id,
                  recipientId: recipientId,
                  encryptedDEKForUserBase64: base64Encode(
                    rewrapped['encryptedDEK'],
                  ),
                  ivDEKBase64: base64Encode(rewrapped['nonce']),
                  macDEKBase64: base64Encode(rewrapped['mac']),
                  senderPublicKeyBase64: base64Encode(
                    rewrapped['senderPublicKey'],
                  ),
                  permission: 'READ',
                );
                nav.pop();
              } catch (e) {
                messenger.showSnackBar(SnackBar(content: Text('Erreur: $e')));
              }
            },
            child: const Text('Partager'),
          ),
        ],
      ),
    );
  }

  Future<void> _createSharingLink(Document doc) async {
    final messenger = ScaffoldMessenger.of(context);
    final keyManager = Provider.of<KeyManagerService>(context, listen: false);

    // Ask for download permission preference
    bool allowDownload = true;
    final downloadPermission = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Options de partage'),
        content: StatefulBuilder(
          builder: (context, setState) => Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Configurez les permissions pour ce lien de partage',
                style: TextStyle(fontSize: 14),
              ),
              const SizedBox(height: 16),
              SwitchListTile(
                title: const Text('Autoriser le telechargement'),
                subtitle: const Text(
                  'Si desactive, le destinataire pourra uniquement consulter le document',
                ),
                value: allowDownload,
                onChanged: (value) => setState(() => allowDownload = value),
                secondary: Icon(
                  allowDownload
                      ? Icons.download_rounded
                      : Icons.visibility_rounded,
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Creer le lien'),
          ),
        ],
      ),
    );

    // If user cancelled, return
    if (downloadPermission != true) {
      return;
    }

    try {
      final token = base64UrlEncode(
        List.generate(32, (_) => Random.secure().nextInt(256)),
      );
      final dek = await _encryptionService.unwrapDEK(
        encryptedDEK: base64Decode(doc.encryptedDEK),
        nonce: base64Decode(doc.ivDEK),
        mac: base64Decode(doc.macDEK),
        senderPublicKeyBytes: base64Decode(doc.senderPublicKey),
        myKeyPair: keyManager.encryptionKeyPair!,
      );

      final dekBytes = await _encryptionService.exportKey(dek);
      final linkKeyBytes = Uint8List.fromList(
        List.generate(32, (_) => Random.secure().nextInt(256)),
      );
      final wrappedForLink = await _encryptionService.encryptBytesWithKey(
        Uint8List.fromList(dekBytes),
        SecretKey(linkKeyBytes),
      );
      final wrappedDekForLinkBase64 = base64Encode([
        ...((wrappedForLink['nonce'] as List<int>)),
        ...((wrappedForLink['cipherText'] as List<int>)),
        ...((wrappedForLink['mac'] as List<int>)),
      ]);

      // Create sharing link with download permission
      await _apiService.createSharingLink(
        documentId: doc.id,
        token: token,
        encryptedDEKForLinkBase64: wrappedDekForLinkBase64,
        allowDownload: allowDownload,
      );

      if (mounted) {
        final shareUrl =
            '${Uri.base.origin}${Uri.base.path}#/share?token=${Uri.encodeComponent(token)}&key=${Uri.encodeComponent(base64UrlEncode(linkKeyBytes).replaceAll('=', ''))}';
        showDialog(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Lien de partage'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SelectableText(shareUrl),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Icon(
                      allowDownload
                          ? Icons.download_rounded
                          : Icons.visibility_rounded,
                      size: 20,
                      color: allowDownload ? Colors.green : Colors.orange,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        allowDownload
                            ? 'Telechargement autorise'
                            : 'Telechargement desactive (consultation uniquement)',
                        style: TextStyle(
                          fontSize: 13,
                          color: allowDownload ? Colors.green : Colors.orange,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Fermer'),
              ),
            ],
          ),
        );
      }
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('Erreur: $e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isCompact = MediaQuery.of(context).size.width < 760;
    final userProvider = Provider.of<UserProvider>(context);
    final isOrg = userProvider.currentOrganisationId != null;
    final canManageTeam = isOrg && userProvider.canManageOrgMembers;
    final consultantReadOnly = userProvider.isOrgConsultantOnly;
    final memberScoped = userProvider.orgMemberScopedView;

    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: AppBar(
        toolbarHeight: isCompact ? 60 : 68,
        titleSpacing: isCompact ? 0 : 8,
        title: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Icon(
                Icons.shield_rounded,
                color: Colors.white,
                size: 19,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  isCompact ? 'Coffre' : 'Coffre-fort numerique',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 0,
                  ),
                ),
                Text(
                  isOrg
                      ? (memberScoped
                            ? 'Organisation — mes éléments'
                            : (consultantReadOnly
                                  ? 'Organisation — lecture'
                                  : 'Espace organisation'))
                      : 'Personnel',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11,
                    color: Colors.white.withValues(alpha: 0.78),
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const JournalScreen()),
            ),
            icon: const Icon(Icons.history_rounded),
          ),
          if (canManageTeam)
            IconButton(
              tooltip: 'Collaborateurs et rôles',
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => MembersScreen(
                    organisationId: userProvider.currentOrganisationId!,
                    organisationNom: userProvider.currentOrganisationNom,
                  ),
                ),
              ),
              icon: const Icon(Icons.group_rounded),
            ),
          IconButton(
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const SettingsScreen()),
            ),
            icon: const Icon(Icons.settings_outlined),
          ),
          const SizedBox(width: 8),
        ],
      ),
      drawer: _buildDrawer(userProvider, scheme),
      body: SecurityPolicyScope(
        child: Stack(
          fit: StackFit.expand,
          children: [
            Positioned.fill(
              child: _isLoading
                  ? const Center(child: CircularProgressIndicator())
                  : _loadError != null
                  ? _buildErrorView(theme)
                  : CustomScrollView(
                      controller: _scrollController,
                      slivers: [
                        _buildContextBanner(userProvider, theme),
                        _buildKPISection(theme, isCompact: isCompact),
                        _buildNavigationSection(
                          consultantReadOnly,
                          isCompact: isCompact,
                        ),
                        SliverPadding(
                          padding: EdgeInsets.symmetric(
                            horizontal: isCompact ? 12 : 20,
                          ),
                          sliver: _buildContentSliver(
                            theme,
                            scheme,
                            isCompact: isCompact,
                          ),
                        ),
                        const SliverToBoxAdapter(child: SizedBox(height: 100)),
                      ],
                    ),
            ),
            // Filigrane retiré du dashboard - uniquement sur SecureDocumentViewerScreen
          ],
        ),
      ),
    );
  }

  List<Document> _sortedDocuments(List<Document> input) {
    final copy = List<Document>.from(input);
    switch (_docSort) {
      case _DocSort.nom:
        copy.sort((a, b) => a.nom.toLowerCase().compareTo(b.nom.toLowerCase()));
      case _DocSort.nature:
        copy.sort((a, b) {
          final na = '${a.nature}${a.natureLibelle ?? ''}'.toLowerCase();
          final nb = '${b.nature}${b.natureLibelle ?? ''}'.toLowerCase();
          return na.compareTo(nb);
        });
      case _DocSort.lettre:
        copy.sort((a, b) {
          final ca = a.nom.isNotEmpty ? a.nom[0].toLowerCase() : '';
          final cb = b.nom.isNotEmpty ? b.nom[0].toLowerCase() : '';
          return ca.compareTo(cb);
        });
    }
    return copy;
  }

  String _groupLabelForDocument(Document doc) {
    switch (_docSort) {
      case _DocSort.nom:
        return 'Nom';
      case _DocSort.nature:
        return NatureDocumentOption.labelForApi(doc.nature, doc.natureLibelle);
      case _DocSort.lettre:
        final first = doc.nom.isNotEmpty ? doc.nom[0].toUpperCase() : '#';
        return RegExp(r'[A-Z0-9]').hasMatch(first) ? first : '#';
    }
  }

  Map<String, List<Document>> _groupedDocuments(List<Document> input) {
    final grouped = <String, List<Document>>{};
    for (final doc in input) {
      final key = _groupLabelForDocument(doc);
      grouped.putIfAbsent(key, () => <Document>[]).add(doc);
    }
    return grouped;
  }

  Widget _buildDrawer(UserProvider userProvider, ColorScheme scheme) {
    final isOrg = userProvider.currentOrganisationId != null;
    final canManageTeam = isOrg && userProvider.canManageOrgMembers;
    return Drawer(
      child: Column(
        children: [
          UserAccountsDrawerHeader(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: [Color(0xFF0F4C81), Color(0xFF14426E)],
              ),
            ),
            currentAccountPicture: CircleAvatar(
              backgroundColor: Colors.white,
              child: Text(
                userProvider.userProfile?['nomComplet']?[0]?.toUpperCase() ??
                    '?',
                style: const TextStyle(
                  fontSize: 32,
                  color: Color(0xFF0F4C81),
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
            accountName: Text(
              userProvider.userProfile?['nomComplet'] ?? 'Utilisateur',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            accountEmail: Text(userProvider.userProfile?['email'] ?? ''),
          ),
          ListTile(
            leading: Icon(
              Icons.person_rounded,
              color:
                  (userProvider.currentOrganisationId == null ||
                      userProvider.orgMemberScopedView)
                  ? scheme.primary
                  : null,
            ),
            title: Text(
              userProvider.isIndividualAccount
                  ? 'Mon Coffre Personnel'
                  : 'Mon espace membre',
            ),
            selected:
                userProvider.currentOrganisationId == null ||
                userProvider.orgMemberScopedView,
            onTap: () {
              Navigator.pop(context);
              if (userProvider.currentOrganisationId != null) {
                userProvider.setOrgMemberScopedView(true);
              } else {
                userProvider.switchOrganisation(null, "Mon Coffre");
              }
              _navigateToDossier(null);
            },
          ),
          if (userProvider.organisations.isNotEmpty) ...[
            const Divider(),
            ...userProvider.organisations.map(
              (org) => ListTile(
                leading: Icon(
                  Icons.business_rounded,
                  color: userProvider.currentOrganisationId == org['id']
                      ? scheme.primary
                      : null,
                ),
                title: Text(org['nom']),
                selected: userProvider.currentOrganisationId == org['id'],
                onTap: () {
                  Navigator.pop(context);
                  userProvider.switchOrganisation(org['id'], org['nom']);
                  _navigateToDossier(null);
                },
              ),
            ),
          ],
          const Divider(),
          ListTile(
            leading: const Icon(Icons.history_rounded),
            title: const Text('Journal d’audit'),
            onTap: () {
              Navigator.pop(context);
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const JournalScreen()),
              );
            },
          ),
          ListTile(
            leading: const Icon(Icons.settings_rounded),
            title: const Text('Paramètres'),
            onTap: () {
              Navigator.pop(context);
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const SettingsScreen()),
              );
            },
          ),
          if (canManageTeam)
            ListTile(
              leading: const Icon(Icons.group_rounded),
              title: const Text('Gestion des membres'),
              onTap: () {
                Navigator.pop(context);
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => MembersScreen(
                      organisationId: userProvider.currentOrganisationId!,
                      organisationNom: userProvider.currentOrganisationNom,
                    ),
                  ),
                );
              },
            ),
          const Spacer(),
          ListTile(
            leading: const Icon(Icons.logout_rounded, color: Colors.red),
            title: const Text(
              'Déconnexion',
              style: TextStyle(color: Colors.red),
            ),
            onTap: () async {
              final nav = Navigator.of(context);
              Provider.of<KeyManagerService>(
                context,
                listen: false,
              ).clearKeys();
              Provider.of<UserProvider>(context, listen: false).clear();
              await Provider.of<AuthProvider>(context, listen: false).logout();
              if (!context.mounted) return;
              nav.pushNamedAndRemoveUntil('/', (_) => false);
            },
          ),
        ],
      ),
    );
  }

  Widget _buildErrorView(ThemeData theme) {
    // Vérifier si c'est une erreur d'authentification
    final isAuthError =
        _loadError != null &&
        (_loadError!.contains('reconnecter') ||
            _loadError!.contains('Session expirée') ||
            _loadError!.contains('Utilisateur non trouvé') ||
            _loadError!.contains('Accès non autorisé'));

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              isAuthError ? Icons.lock_outline : Icons.error_outline_rounded,
              size: 64,
              color: isAuthError ? Colors.orange : Colors.red,
            ),
            const SizedBox(height: 16),
            Text(
              isAuthError
                  ? 'Problème d\'authentification'
                  : 'Erreur de chargement',
              style: theme.textTheme.titleLarge,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              '$_loadError',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium,
            ),
            const SizedBox(height: 24),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (isAuthError)
                  ElevatedButton.icon(
                    onPressed: () {
                      final nav = Navigator.of(context);
                      nav.pushNamedAndRemoveUntil('/', (_) => false);
                    },
                    icon: const Icon(Icons.login),
                    label: const Text('Se reconnecter'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: theme.colorScheme.primary,
                      foregroundColor: theme.colorScheme.onPrimary,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 24,
                        vertical: 12,
                      ),
                    ),
                  ),
                if (isAuthError) const SizedBox(width: 16),
                OutlinedButton.icon(
                  onPressed: _loadContent,
                  icon: const Icon(Icons.refresh),
                  label: const Text('Réessayer'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildContextBanner(UserProvider userProvider, ThemeData theme) {
    final isOrg = userProvider.currentOrganisationId != null;
    final ind = userProvider.isIndividualAccount;
    final memberScoped = userProvider.orgMemberScopedView;
    final role = userProvider.roleInCurrentOrganisation;
    final hasGlobalOrgAccess =
        role == 'ORG_SUPER_ADMIN' ||
        role == 'ORG_ADMIN' ||
        role == 'ORG_MANAGER';
    late final String msg;
    if (!isOrg) {
      msg = ind
          ? 'Coffre personnel : chiffrement bout en bout. Aucune gestion d’équipe (réservée aux organisations).'
          : 'Coffre personnel indépendant : totalement séparé des espaces organisation.';
    } else if (memberScoped) {
      msg =
          'Espace membre : vue ciblée sur vos éléments et votre activité dans cette organisation.';
    } else if (userProvider.isOrgConsultantOnly) {
      msg =
          'Lecture seule : vous ne pouvez pas déposer de documents ni créer de dossiers (cf. rôle consultant).';
    } else if (userProvider.canManageOrgMembers) {
      msg =
          'Administration : gestion des collaborateurs, rôles et journal. Données isolées de toute autre organisation.';
    } else {
      msg =
          'Espace organisation : dépôt et partage selon vos droits. La gestion d’équipe est réservée aux administrateurs.';
    }
    final accessBadgeLabel = !isOrg
        ? 'Accès personnel'
        : ((hasGlobalOrgAccess && !memberScoped)
              ? 'Accès global'
              : 'Accès restreint');
    final accessBadgeColor = !isOrg
        ? const Color(0xFF334155)
        : ((hasGlobalOrgAccess && !memberScoped)
              ? const Color(0xFF1E8E5A)
              : const Color(0xFF8A6A00));
    return SliverToBoxAdapter(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          MediaQuery.of(context).size.width < 760 ? 14 : 24,
          14,
          MediaQuery.of(context).size.width < 760 ? 14 : 24,
          0,
        ),
        child: Material(
          color: Colors.white,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8),
            side: const BorderSide(color: AppColors.border),
          ),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  isOrg ? Icons.business_center_rounded : Icons.person_rounded,
                  color: const Color(0xFF0052CC),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        msg,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: AppColors.textMuted,
                          height: 1.35,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: accessBadgeColor.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          accessBadgeLabel,
                          style: TextStyle(
                            color: accessBadgeColor,
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                if (isOrg) ...[
                  const SizedBox(width: 8),
                  Tooltip(
                    message: hasGlobalOrgAccess && !memberScoped
                        ? 'Vous pouvez consulter l’ensemble des documents de l’organisation.'
                        : (memberScoped
                              ? 'Mode espace membre activé : vue limitée à vos éléments.'
                              : 'Vous consultez uniquement vos documents et les partages explicites.'),
                    child: Icon(
                      Icons.info_outline_rounded,
                      size: 18,
                      color: Colors.blueGrey[400],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildKPISection(ThemeData theme, {required bool isCompact}) {
    return SliverToBoxAdapter(
      child: Container(
        padding: EdgeInsets.fromLTRB(
          isCompact ? 14 : 24,
          20,
          isCompact ? 14 : 24,
          8,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Tableau de bord',
              style: theme.textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.w900,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 14),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  _KPICard(
                    label: 'Documents',
                    value: '${_stats?['totalDocuments'] ?? 0}',
                    icon: Icons.description_rounded,
                    color: AppColors.primary,
                    compact: isCompact,
                  ),
                  const SizedBox(width: 16),
                  _KPICard(
                    label: 'Activités',
                    value: '${_stats?['totalActivities'] ?? 0}',
                    icon: Icons.insights_rounded,
                    color: AppColors.secondary,
                    compact: isCompact,
                  ),
                  const SizedBox(width: 16),
                  _KPICard(
                    label: 'Stockage',
                    value: '${_stats?['storageUsed'] ?? '0 MB'}',
                    icon: Icons.storage_rounded,
                    color: AppColors.accent,
                    compact: isCompact,
                  ),
                  const SizedBox(width: 16),
                  _KPICard(
                    label: 'Sécurité',
                    value: '${_stats?['securityLevel'] ?? 'MAX'}',
                    icon: Icons.verified_user_rounded,
                    color: const Color(0xFF6A5ACD),
                    compact: isCompact,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildNavigationSection(
    bool consultantReadOnly, {
    required bool isCompact,
  }) {
    return SliverToBoxAdapter(
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: isCompact ? 14 : 24,
          vertical: 12,
        ),
        child: Column(
          children: [
            Row(
              children: [
                if (_currentDossierId != null)
                  IconButton(
                    icon: const Icon(Icons.arrow_back_ios_new_rounded),
                    onPressed: _goBack,
                    iconSize: 20,
                  ),
                Expanded(
                  child: Container(
                    height: 48,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: TextField(
                      onChanged: (v) => setState(() => _searchQuery = v),
                      decoration: const InputDecoration(
                        hintText: 'Rechercher...',
                        prefixIcon: Icon(Icons.search_rounded),
                        border: InputBorder.none,
                        contentPadding: EdgeInsets.symmetric(vertical: 14),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  _TypeChip(
                    label: 'Tout',
                    icon: Icons.all_inbox_rounded,
                    selected: _docTypeFilter == _DocTypeFilter.tous,
                    onTap: () =>
                        setState(() => _docTypeFilter = _DocTypeFilter.tous),
                  ),
                  _TypeChip(
                    label: 'PDF',
                    icon: Icons.picture_as_pdf_rounded,
                    selected: _docTypeFilter == _DocTypeFilter.pdf,
                    color: Colors.red.shade700,
                    onTap: () =>
                        setState(() => _docTypeFilter = _DocTypeFilter.pdf),
                  ),
                  _TypeChip(
                    label: 'Images',
                    icon: Icons.image_rounded,
                    selected: _docTypeFilter == _DocTypeFilter.images,
                    color: Colors.blue.shade700,
                    onTap: () =>
                        setState(() => _docTypeFilter = _DocTypeFilter.images),
                  ),
                  _TypeChip(
                    label: 'Office',
                    icon: Icons.dashboard_customize_rounded,
                    selected: _docTypeFilter == _DocTypeFilter.office,
                    color: const Color(0xFF1F4EAA),
                    onTap: () =>
                        setState(() => _docTypeFilter = _DocTypeFilter.office),
                  ),
                  _TypeChip(
                    label: 'Autres',
                    icon: Icons.insert_drive_file_rounded,
                    selected: _docTypeFilter == _DocTypeFilter.autres,
                    onTap: () =>
                        setState(() => _docTypeFilter = _DocTypeFilter.autres),
                  ),
                ],
              ),
            ),
            if (!consultantReadOnly) ...[
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: _ActionButton(
                      onPressed: _showCreateDossierDialog,
                      icon: Icons.create_new_folder_rounded,
                      label: isCompact ? 'Dossier' : 'Nouveau dossier',
                      color: Colors.white,
                      textColor: const Color(0xFF081A2F),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _ActionButton(
                      onPressed: _showUploadDocumentSheet,
                      icon: Icons.upload_file_rounded,
                      label: isCompact ? 'Ajouter' : 'Ajouter document',
                      color: const Color(0xFF0052CC),
                      textColor: Colors.white,
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildContentSliver(
    ThemeData theme,
    ColorScheme scheme, {
    required bool isCompact,
  }) {
    final filteredDossiers = _dossiers
        .where((d) => d.nom.toLowerCase().contains(_searchQuery.toLowerCase()))
        .toList();
    final filteredDocuments = _sortedDocuments(
      _documents
          .where(
            (d) =>
                d.nom.toLowerCase().contains(_searchQuery.toLowerCase()) &&
                _matchesTypeFilter(d),
          )
          .toList(),
    );

    if (filteredDossiers.isEmpty && filteredDocuments.isEmpty) {
      return const SliverToBoxAdapter(
        child: Center(
          child: Padding(
            padding: EdgeInsets.all(40),
            child: Text('Aucun élément trouvé'),
          ),
        ),
      );
    }

    return SliverList(
      delegate: SliverChildListDelegate([
        if (filteredDossiers.isNotEmpty) ...[
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 8),
            child: Text(
              'DOSSIERS',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 12,
                color: Colors.blueGrey,
              ),
            ),
          ),
          ...filteredDossiers.map(
            (d) => ExplorerItem(
              label: d.nom,
              isDossier: true,
              onTap: () => _navigateToDossier(d.id),
              onDelete: () => _showDossierOptions(d),
            ),
          ),
        ],
        if (filteredDocuments.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.only(top: 24, bottom: 8),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                const Text(
                  'DOCUMENTS',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 12,
                    color: Colors.blueGrey,
                  ),
                ),
                SegmentedButton<_DocSort>(
                  segments: const [
                    ButtonSegment(
                      value: _DocSort.nom,
                      label: Text('Nom', style: TextStyle(fontSize: 11)),
                    ),
                    ButtonSegment(
                      value: _DocSort.nature,
                      label: Text('Nature', style: TextStyle(fontSize: 11)),
                    ),
                    ButtonSegment(
                      value: _DocSort.lettre,
                      label: Text('A–Z', style: TextStyle(fontSize: 11)),
                    ),
                  ],
                  selected: {_docSort},
                  onSelectionChanged: (s) {
                    setState(() => _docSort = s.first);
                  },
                ),
                SegmentedButton<_DocViewMode>(
                  segments: const [
                    ButtonSegment(
                      value: _DocViewMode.liste,
                      icon: Icon(Icons.view_list_rounded, size: 18),
                    ),
                    ButtonSegment(
                      value: _DocViewMode.cartes,
                      icon: Icon(Icons.grid_view_rounded, size: 18),
                    ),
                  ],
                  selected: {_docViewMode},
                  onSelectionChanged: (s) {
                    setState(() => _docViewMode = s.first);
                  },
                ),
              ],
            ),
          ),
          ..._groupedDocuments(filteredDocuments).entries.expand((entry) {
            final groupTitle = entry.key;
            final docs = entry.value;
            return [
              Padding(
                padding: const EdgeInsets.only(top: 6, bottom: 8),
                child: Text(
                  groupTitle,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w900,
                    color: Colors.blueGrey,
                    letterSpacing: 0.8,
                  ),
                ),
              ),
              if (_docViewMode == _DocViewMode.liste)
                ...docs.map(
                  (doc) => ExplorerItem(
                    label: doc.nom,
                    isDossier: false,
                    mimeType: doc.mimeType,
                    nature: doc.nature,
                    natureLibelle: doc.natureLibelle,
                    onTap: () => _openDocumentViewer(doc),
                    onShare: () => _showShareOptions(doc),
                    onDelete: () => _showDocumentOptions(doc),
                  ),
                )
              else
                GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: isCompact ? 1 : 2,
                    mainAxisSpacing: 10,
                    crossAxisSpacing: 10,
                    childAspectRatio: isCompact ? 1.65 : 1.45,
                  ),
                  itemCount: docs.length,
                  itemBuilder: (context, i) {
                    final doc = docs[i];
                    final nature = NatureDocumentOption.labelForApi(
                      doc.nature,
                      doc.natureLibelle,
                    );
                    final kind = viewableKindFor(doc.nom, doc.mimeType);
                    final icon = switch (kind) {
                      ViewableDocumentKind.pdf => Icons.picture_as_pdf_rounded,
                      ViewableDocumentKind.image => Icons.image_rounded,
                      ViewableDocumentKind.docx => Icons.description_rounded,
                      ViewableDocumentKind.xlsx => Icons.grid_on_rounded,
                      ViewableDocumentKind.pptx => Icons.slideshow_rounded,
                      _ => Icons.description_rounded,
                    };
                    final color = switch (kind) {
                      ViewableDocumentKind.pdf => Colors.red.shade700,
                      ViewableDocumentKind.image => Colors.blue.shade700,
                      ViewableDocumentKind.docx => const Color(0xFF1F4EAA),
                      ViewableDocumentKind.xlsx => const Color(0xFF1E8E5A),
                      ViewableDocumentKind.pptx => const Color(0xFFD35400),
                      _ => const Color(0xFF0052CC),
                    };
                    return InkWell(
                      borderRadius: BorderRadius.circular(8),
                      onTap: () => _openDocumentViewer(doc),
                      onLongPress: () => _showDocumentOptions(doc),
                      child: Ink(
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Container(
                                    width: 42,
                                    height: 42,
                                    decoration: BoxDecoration(
                                      color: color.withValues(alpha: 0.12),
                                      borderRadius: BorderRadius.circular(8),
                                      border: Border.all(
                                        color: color.withValues(alpha: 0.22),
                                      ),
                                    ),
                                    child: Icon(icon, color: color),
                                  ),
                                  const Spacer(),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 6,
                                    ),
                                    decoration: BoxDecoration(
                                      color: color.withValues(alpha: 0.10),
                                      borderRadius: BorderRadius.circular(6),
                                      border: Border.all(
                                        color: color.withValues(alpha: 0.22),
                                      ),
                                    ),
                                    child: Text(
                                      switch (kind) {
                                        ViewableDocumentKind.pdf => 'PDF',
                                        ViewableDocumentKind.image => 'IMG',
                                        ViewableDocumentKind.docx => 'DOCX',
                                        ViewableDocumentKind.xlsx => 'XLSX',
                                        ViewableDocumentKind.pptx => 'PPTX',
                                        _ => 'DOC',
                                      },
                                      style: TextStyle(
                                        fontSize: 11,
                                        letterSpacing: 0.6,
                                        fontWeight: FontWeight.w900,
                                        color: color,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Text(
                                doc.nom,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xFF081A2F),
                                ),
                              ),
                              const Spacer(),
                              Text(
                                nature,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 11,
                                  color: Colors.blueGrey[500],
                                ),
                              ),
                              // Badge de visibilité pour les documents en organisation
                              if (doc.organisationId.isNotEmpty) ...[
                                const SizedBox(height: 6),
                                Row(
                                  children: [
                                    Icon(
                                      _getVisibilityIcon(doc),
                                      size: 12,
                                      color: _getVisibilityColor(doc),
                                    ),
                                    const SizedBox(width: 4),
                                    Text(
                                      _getVisibilityLabel(doc),
                                      style: TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.w600,
                                        color: _getVisibilityColor(doc),
                                      ),
                                    ),
                                    // Badge de niveau de permission
                                    if (doc.permissionLevel != null) ...[
                                      const SizedBox(width: 6),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 4,
                                          vertical: 1,
                                        ),
                                        decoration: BoxDecoration(
                                          color: _getPermissionColor(
                                            doc.permissionLevel!,
                                          ).withValues(alpha: 0.15),
                                          borderRadius: BorderRadius.circular(
                                            4,
                                          ),
                                          border: Border.all(
                                            color: _getPermissionColor(
                                              doc.permissionLevel!,
                                            ),
                                            width: 0.5,
                                          ),
                                        ),
                                        child: Text(
                                          _getPermissionLabel(
                                            doc.permissionLevel!,
                                          ),
                                          style: TextStyle(
                                            fontSize: 9,
                                            fontWeight: FontWeight.w700,
                                            color: _getPermissionColor(
                                              doc.permissionLevel!,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                    // Indicateur de restrictions
                                    if (!doc.canView) ...[
                                      const SizedBox(width: 6),
                                      const Icon(
                                        Icons.visibility_off,
                                        size: 12,
                                        color: Colors.orange,
                                      ),
                                    ],
                                    if (!doc.canDownload) ...[
                                      const SizedBox(width: 6),
                                      Icon(
                                        Icons.block,
                                        size: 12,
                                        color: Colors.orange,
                                      ),
                                    ],
                                  ],
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
            ];
          }),
        ],
      ]),
    );
  }

  bool _matchesTypeFilter(Document d) {
    if (_docTypeFilter == _DocTypeFilter.tous) return true;
    final kind = viewableKindFor(d.nom, d.mimeType);
    switch (_docTypeFilter) {
      case _DocTypeFilter.pdf:
        return kind == ViewableDocumentKind.pdf;
      case _DocTypeFilter.images:
        return kind == ViewableDocumentKind.image;
      case _DocTypeFilter.office:
        return kind == ViewableDocumentKind.docx ||
            kind == ViewableDocumentKind.xlsx ||
            kind == ViewableDocumentKind.pptx;
      case _DocTypeFilter.autres:
        return kind == ViewableDocumentKind.unsupported;
      case _DocTypeFilter.tous:
        return true;
    }
  }

  // Helpers pour les badges de visibilité
  IconData _getVisibilityIcon(Document doc) {
    // Par défaut, document privé
    return Icons.lock_outline;
  }

  Color _getVisibilityColor(Document doc) {
    return Colors.blueGrey[600]!;
  }

  String _getVisibilityLabel(Document doc) {
    return 'Privé';
  }

  // Helpers pour les badges de permissions
  Color _getPermissionColor(String permission) {
    switch (permission.toUpperCase()) {
      case 'VIEW':
        return Colors.grey[600]!;
      case 'READ':
        return Colors.blue[600]!;
      case 'WRITE':
        return Colors.orange[600]!;
      case 'DELETE':
        return Colors.red[600]!;
      case 'SHARE':
        return Colors.purple[600]!;
      case 'DOWNLOAD':
        return Colors.green[600]!;
      default:
        return Colors.grey[600]!;
    }
  }

  String _getPermissionLabel(String permission) {
    switch (permission.toUpperCase()) {
      case 'VIEW':
        return 'Vue seule';
      case 'READ':
        return 'Lecture';
      case 'WRITE':
        return 'Écriture';
      case 'DELETE':
        return 'Suppression';
      case 'SHARE':
        return 'Partage';
      case 'DOWNLOAD':
        return 'Téléchargement';
      default:
        return permission;
    }
  }

  void _showDossierOptions(Dossier d) {
    showModalBottomSheet(
      context: context,
      builder: (context) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            leading: const Icon(Icons.open_in_new_rounded),
            title: const Text('Ouvrir'),
            onTap: () {
              Navigator.pop(context);
              _navigateToDossier(d.id);
            },
          ),
          ListTile(
            leading: const Icon(Icons.share_rounded),
            title: const Text('Partager le dossier'),
            onTap: () {
              Navigator.pop(context);
              _showShareDossierDialog(d);
            },
          ),
          ListTile(
            leading: const Icon(Icons.manage_accounts_rounded),
            title: const Text('Gérer les accès'),
            onTap: () {
              Navigator.pop(context);
              _showManageDossierAccessDialog(d);
            },
          ),
          ListTile(
            leading: const Icon(Icons.edit_rounded),
            title: const Text('Renommer'),
            onTap: () {
              Navigator.pop(context);
              _showRenameDossierDialog(d);
            },
          ),
          ListTile(
            leading: const Icon(Icons.drive_file_move_rounded),
            title: const Text('Deplacer'),
            onTap: () {
              Navigator.pop(context);
              _showMoveDossierDialog(d);
            },
          ),
          ListTile(
            leading: const Icon(Icons.delete_rounded, color: Colors.red),
            title: const Text('Supprimer', style: TextStyle(color: Colors.red)),
            onTap: () async {
              Navigator.pop(context);
              await _apiService.deleteDossier(d.id);
              _loadContent();
            },
          ),
        ],
      ),
    );
  }

  Future<void> _showRenameDossierDialog(Dossier d) async {
    final controller = TextEditingController(text: d.nom);
    await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Renommer le dossier'),
        content: TextField(
          controller: controller,
          decoration: const InputDecoration(labelText: 'Nouveau nom'),
          autofocus: true,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () async {
              final messenger = ScaffoldMessenger.of(context);
              final nav = Navigator.of(context);
              try {
                await _apiService.renameDossier(d.id, controller.text.trim());
                if (!mounted) return;
                nav.pop();
                _loadContent();
                messenger.showSnackBar(
                  const SnackBar(content: Text('Dossier renommé avec succès')),
                );
              } catch (e) {
                messenger.showSnackBar(SnackBar(content: Text('Erreur: $e')));
              }
            },
            child: const Text('Enregistrer'),
          ),
        ],
      ),
    );
  }

  Future<void> _showMoveDossierDialog(Dossier d) async {
    final messenger = ScaffoldMessenger.of(context);
    final userProvider = Provider.of<UserProvider>(context, listen: false);

    // Get all folders to show as potential targets
    List<Dossier> allFolders = [];
    try {
      final orgId = userProvider.currentOrganisationId;
      if (orgId != null) {
        allFolders = await _apiService.getDossiersByOrganisation(orgId);
      } else {
        allFolders = await _apiService.getDossiers();
      }
      // Filter out the current folder and its descendants to prevent cycles
      allFolders = allFolders.where((f) => f.id != d.id).toList();
    } catch (e) {
      if (!mounted) return;
      messenger.showSnackBar(SnackBar(content: Text('Erreur: $e')));
      return;
    }

    if (!mounted) return;

    String? selectedParentId; // null means move to root

    await showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          title: const Text('Deplacer le dossier'),
          content: SizedBox(
            width: double.maxFinite,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Deplacer "${d.nom}" vers :',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                const SizedBox(height: 16),
                // Option to move to root
                InkWell(
                  onTap: () => setState(() => selectedParentId = null),
                  borderRadius: BorderRadius.circular(8),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 8,
                    ),
                    child: Row(
                      children: [
                        Icon(
                          selectedParentId == null
                              ? Icons.radio_button_checked
                              : Icons.radio_button_unchecked,
                          color: selectedParentId == null
                              ? Theme.of(context).colorScheme.primary
                              : Colors.grey,
                        ),
                        const SizedBox(width: 12),
                        const Expanded(
                          child: Text('Racine (aucun dossier parent)'),
                        ),
                      ],
                    ),
                  ),
                ),
                const Divider(),
                // List of potential parent folders
                if (allFolders.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(16),
                    child: Text('Aucun autre dossier disponible'),
                  )
                else
                  Flexible(
                    child: ListView.builder(
                      shrinkWrap: true,
                      itemCount: allFolders.length,
                      itemBuilder: (context, index) {
                        final folder = allFolders[index];
                        final isSelected = selectedParentId == folder.id;
                        return InkWell(
                          onTap: () =>
                              setState(() => selectedParentId = folder.id),
                          borderRadius: BorderRadius.circular(8),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 8,
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  isSelected
                                      ? Icons.radio_button_checked
                                      : Icons.radio_button_unchecked,
                                  color: isSelected
                                      ? Theme.of(context).colorScheme.primary
                                      : Colors.grey,
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(folder.nom),
                                      Text(
                                        'ID: ${folder.id}',
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: Colors.grey[600],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Annuler'),
            ),
            FilledButton(
              onPressed: selectedParentId == d.parentId
                  ? null // Already in this location
                  : () async {
                      final nav = Navigator.of(context);
                      try {
                        await _apiService.moveDossier(d.id, selectedParentId);
                        if (!mounted) return;
                        nav.pop();
                        _loadContent();
                        messenger.showSnackBar(
                          SnackBar(
                            content: Text(
                              selectedParentId == null
                                  ? 'Dossier deplace a la racine'
                                  : 'Dossier deplace avec succes',
                            ),
                          ),
                        );
                      } catch (e) {
                        messenger.showSnackBar(
                          SnackBar(content: Text('Erreur: $e')),
                        );
                      }
                    },
              child: const Text('Deplacer'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showRenameDocumentDialog(Document doc) async {
    final controller = TextEditingController(text: doc.nom);
    await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Renommer le document'),
        content: TextField(
          controller: controller,
          decoration: const InputDecoration(labelText: 'Nouveau nom'),
          autofocus: true,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () async {
              final messenger = ScaffoldMessenger.of(context);
              final nav = Navigator.of(context);
              try {
                await _apiService.renameDocument(
                  doc.id,
                  controller.text.trim(),
                );
                if (!mounted) return;
                nav.pop();
                _loadContent();
                messenger.showSnackBar(
                  const SnackBar(content: Text('Document renommé avec succès')),
                );
              } catch (e) {
                messenger.showSnackBar(SnackBar(content: Text('Erreur: $e')));
              }
            },
            child: const Text('Enregistrer'),
          ),
        ],
      ),
    );
  }

  Future<void> _showShareDossierDialog(Dossier d) async {
    final controller = TextEditingController();
    await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Partager le dossier'),
        content: TextField(
          controller: controller,
          decoration: const InputDecoration(
            labelText: 'Email destinataire',
            hintText: 'exemple@organisation.com',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () async {
              final messenger = ScaffoldMessenger.of(context);
              final nav = Navigator.of(context);
              try {
                final user = await _apiService.findUserByEmail(
                  controller.text.trim(),
                );
                await _apiService.shareDossierWithUser(
                  dossierId: d.id,
                  recipientId: '${user['id']}',
                  permission: 'READ',
                  inheritance: true,
                );
                if (!mounted) return;
                nav.pop();
                messenger.showSnackBar(
                  const SnackBar(content: Text('Dossier partagé avec succès')),
                );
              } catch (e) {
                messenger.showSnackBar(SnackBar(content: Text('Erreur: $e')));
              }
            },
            child: const Text('Partager'),
          ),
        ],
      ),
    );
  }

  Future<void> _showManageDossierAccessDialog(Dossier d) async {
    List<dynamic> accesses = [];
    String? error;
    try {
      accesses = await _apiService.listDossierAccess(d.id);
    } catch (e) {
      error = '$e';
    }
    if (!mounted) return;
    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setSt) => AlertDialog(
          title: const Text('Accès au dossier'),
          content: SizedBox(
            width: 480,
            child: error != null
                ? Text('Chargement impossible: $error')
                : accesses.isEmpty
                ? const Text('Aucun accès explicite pour ce dossier.')
                : ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 320),
                    child: ListView.builder(
                      itemCount: accesses.length,
                      itemBuilder: (context, i) {
                        final a = accesses[i] as Map<String, dynamic>;
                        final user = a['utilisateur'] as Map<String, dynamic>?;
                        final uid = '${user?['id'] ?? ''}';
                        final email = '${user?['email'] ?? uid}';
                        final perm = '${a['niveauPermission'] ?? 'READ'}';
                        return ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text(email),
                          subtitle: Text('Permission: $perm'),
                          trailing: IconButton(
                            icon: const Icon(Icons.person_remove_rounded),
                            onPressed: () async {
                              try {
                                await _apiService.revokeDossierAccess(
                                  dossierId: d.id,
                                  recipientId: uid,
                                );
                                setSt(() {
                                  accesses.removeAt(i);
                                });
                              } catch (e) {
                                if (!context.mounted) return;
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(content: Text('Erreur: $e')),
                                );
                              }
                            },
                          ),
                        );
                      },
                    ),
                  ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Fermer'),
            ),
          ],
        ),
      ),
    );
  }
}

class _KPICard extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final Color color;
  final bool compact;

  const _KPICard({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: compact ? 132 : 160,
      padding: EdgeInsets.all(compact ? 12 : 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(icon, color: color, size: 24),
          ),
          const SizedBox(height: 14),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: compact ? 20 : 24,
              fontWeight: FontWeight.w900,
              color: AppColors.textPrimary,
              letterSpacing: 0,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: AppColors.textMuted,
            ),
          ),
        ],
      ),
    );
  }
}

class _ActionButton extends StatelessWidget {
  final VoidCallback onPressed;
  final IconData icon;
  final String label;
  final Color color;
  final Color textColor;

  const _ActionButton({
    required this.onPressed,
    required this.icon,
    required this.label,
    required this.color,
    required this.textColor,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onPressed,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        height: 48,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(8),
          border: color == Colors.white
              ? Border.all(color: AppColors.border)
              : null,
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: textColor, size: 20),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: textColor,
                  fontWeight: FontWeight.w800,
                  fontSize: 14,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TypeChip extends StatelessWidget {
  const _TypeChip({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
    this.color,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final accent = color ?? const Color(0xFF0052CC);
    final bg = selected
        ? accent.withValues(alpha: 0.14)
        : Colors.white.withValues(alpha: 0.85);
    final border = selected
        ? accent.withValues(alpha: 0.35)
        : Colors.blueGrey.withValues(alpha: 0.14);

    return Padding(
      padding: const EdgeInsets.only(right: 10),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: border),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 16, color: selected ? accent : Colors.blueGrey),
              const SizedBox(width: 8),
              Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  color: selected ? accent : const Color(0xFF081A2F),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RoleChip extends StatelessWidget {
  const _RoleChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final accent = selected ? const Color(0xFF0052CC) : Colors.blueGrey;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(999),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: accent.withValues(alpha: selected ? 0.14 : 0.08),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: accent.withValues(alpha: 0.25)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              selected ? Icons.check_circle_rounded : Icons.circle_outlined,
              size: 16,
              color: accent,
            ),
            const SizedBox(width: 8),
            Text(
              label,
              style: TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 12,
                color: selected ? accent : const Color(0xFF081A2F),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
