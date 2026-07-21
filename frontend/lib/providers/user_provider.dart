import 'package:flutter/material.dart';
import '../coffre_screen_protector.dart';
import '../services/api_service.dart';

class UserProvider with ChangeNotifier {
  final ApiService _apiService = ApiService();
  Map<String, dynamic>? _userProfile;
  List<dynamic> _organisations = [];
  String? _currentOrganisationId;
  String _currentOrganisationNom = "Mon Coffre";
  bool _orgMemberScopedView = false;
  bool _isLoading = false;

  Map<String, dynamic>? get userProfile => _userProfile;
  List<dynamic> get organisations => _organisations;
  String? get currentOrganisationId => _currentOrganisationId;

  String get currentOrganisationNom {
    if (_currentOrganisationId == null) {
      return isIndividualAccount ? "Mon Coffre Personnel" : "Mon espace membre";
    }
    return _currentOrganisationNom;
  }

  bool get isLoading => _isLoading;
  bool get orgMemberScopedView => _orgMemberScopedView;

  /// Compte créé en tant que particulier (cahier des charges : compte personnel).
  bool get isIndividualAccount {
    final t = _userProfile?['typeCompte']?.toString().toUpperCase();
    return t == null || t == 'INDIVIDUAL';
  }

  bool get isOrganizationCreatorAccount {
    final t = _userProfile?['typeCompte']?.toString().toUpperCase();
    return t == 'ORGANIZATION';
  }

  /// Contexte coffre actuel = espace organisation (pas le coffre personnel).
  bool get isCurrentContextOrganisation => _currentOrganisationId != null;

  Map<String, dynamic>? get securityPrefs {
    final p = _userProfile?['securityPrefs'];
    if (p is Map<String, dynamic>) return p;
    if (p is Map) {
      return p.map((k, v) => MapEntry(k.toString(), v));
    }
    return null;
  }

  /// Organisation : toujours politique stricte (anti-copie / capture côté app).
  /// Individuel : suit les préférences serveur (défaut strict).
  bool get effectiveStrictSecurity {
    if (isCurrentContextOrganisation) {
      return true;
    }
    if (!isIndividualAccount) {
      return true;
    }
    final p = securityPrefs;
    if (p == null) {
      return true;
    }
    final antiCopie = p['antiCopie'];
    final antiCapture = p['antiCapture'];
    if (antiCopie == false && antiCapture == false) {
      return false;
    }
    return true;
  }

  /// Protection écran mobile : org toujours ; individuel si antiCapture non désactivé.
  bool get shouldProtectScreen {
    if (isCurrentContextOrganisation) {
      return true;
    }
    final p = securityPrefs;
    if (p == null) {
      return true;
    }
    return p['antiCapture'] != false;
  }

  /// Rôle realm/app dans l'organisation sélectionnée (ex. ORG_ADMIN).
  String? get roleInCurrentOrganisation {
    final oid = _currentOrganisationId;
    if (oid == null) return null;
    for (final o in _organisations) {
      if (o['id']?.toString() == oid) {
        return o['role']?.toString();
      }
    }
    return null;
  }

  /// Super-admin ou admin : gestion des membres, invitations, rôles (cf. cahier des charges RBAC).
  bool get canManageOrgMembers {
    final r = roleInCurrentOrganisation;
    return r == 'ORG_SUPER_ADMIN' || r == 'ORG_ADMIN';
  }

  /// Admin, super-admin ou gestionnaire : audit par membre.
  bool get canViewMemberAudit {
    final r = roleInCurrentOrganisation;
    return r == 'ORG_SUPER_ADMIN' || r == 'ORG_ADMIN' || r == 'ORG_MANAGER';
  }

  /// Consultant : lecture privilégiée ; pas de gestion d'équipe ni d'upload selon politique stricte.
  bool get isOrgConsultantOnly {
    return roleInCurrentOrganisation == 'ORG_CONSULTANT';
  }

  bool get isOrgManager {
    final r = roleInCurrentOrganisation;
    return r == 'ORG_MANAGER';
  }

  Future<void> loadUser() async {
    _isLoading = true;
    notifyListeners();
    try {
      _userProfile = await _apiService.getMe();
      _organisations = _userProfile?['organisations'] ?? [];
      _isLoading = false;
      notifyListeners();
      await coffreApplyScreenProtection(enable: shouldProtectScreen);
    } catch (e) {
      _isLoading = false;
      notifyListeners();
      rethrow;
    }
  }

  Future<void> patchSecurityPrefs({
    bool? antiCapture,
    bool? antiCopie,
    bool? filigraneActif,
  }) async {
    final body = <String, dynamic>{};
    if (antiCapture != null) body['antiCapture'] = antiCapture;
    if (antiCopie != null) body['antiCopie'] = antiCopie;
    if (filigraneActif != null) body['filigraneActif'] = filigraneActif;
    if (body.isEmpty) return;
    await _apiService.patchUserSecurity(body);
    await loadUser();
  }

  Future<void> uploadAvatarBase64(String avatarBase64) async {
    await _apiService.putUserAvatar(avatarBase64);
    await loadUser();
  }

  Future<void> clearAvatar() async {
    await _apiService.deleteUserAvatar();
    await loadUser();
  }

  void switchOrganisation(String? organisationId, String organisationNom) {
    _currentOrganisationId = organisationId;
    _currentOrganisationNom = organisationNom;
    _orgMemberScopedView = false;
    notifyListeners();
    coffreApplyScreenProtection(enable: shouldProtectScreen);
  }

  void setOrgMemberScopedView(bool enabled) {
    _orgMemberScopedView = enabled;
    notifyListeners();
  }

  void clear() {
    _userProfile = null;
    _organisations = [];
    _currentOrganisationId = null;
    _currentOrganisationNom = "Mon Coffre";
    _orgMemberScopedView = false;
    notifyListeners();
  }
}
