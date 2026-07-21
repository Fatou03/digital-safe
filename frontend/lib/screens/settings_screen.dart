import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/auth_provider.dart';
import '../providers/user_provider.dart';
import '../services/api_service.dart';
import '../services/key_manager_service.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final ApiService _apiService = ApiService();
  final TextEditingController _currentPasswordController =
      TextEditingController();
  final TextEditingController _newPasswordController = TextEditingController();
  final TextEditingController _confirmPasswordController =
      TextEditingController();
  bool _isLoading = false;
  bool _avatarBusy = false;
  bool _securityBusy = false;
  String? _successMessage;
  String? _errorMessage;

  @override
  void dispose() {
    _currentPasswordController.dispose();
    _newPasswordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  Future<void> _changePassword(
    String currentPassword,
    String newPassword,
    String confirmPassword,
  ) async {
    if (currentPassword.isEmpty ||
        newPassword.isEmpty ||
        confirmPassword.isEmpty) {
      setState(() => _errorMessage = 'Tous les champs sont obligatoires.');
      return;
    }
    if (newPassword != confirmPassword) {
      setState(() => _errorMessage = 'Les mots de passe ne correspondent pas.');
      return;
    }
    if (newPassword.length < 10) {
      setState(
        () => _errorMessage =
            'Le nouveau mot de passe doit contenir au moins 10 caractères.',
      );
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
      _successMessage = null;
    });

    try {
      await _apiService.changePassword(currentPassword, newPassword);
      if (!mounted) {
        return;
      }
      setState(() {
        _successMessage = 'Mot de passe mis à jour avec succès.';
        _currentPasswordController.clear();
        _newPasswordController.clear();
        _confirmPasswordController.clear();
      });
    } catch (e) {
      if (!mounted) {
        return;
      }
      setState(() => _errorMessage = 'Modification impossible: $e');
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _logout() async {
    Provider.of<KeyManagerService>(context, listen: false).clearKeys();
    Provider.of<UserProvider>(context, listen: false).clear();
    await Provider.of<AuthProvider>(context, listen: false).logout();
    if (!mounted) {
      return;
    }
    Navigator.of(context).pushNamedAndRemoveUntil('/', (route) => false);
  }

  Widget _profileAvatarChip(String? nom, String? rawBase64) {
    if (rawBase64 != null && rawBase64.isNotEmpty) {
      try {
        late Uint8List bytes;
        if (rawBase64.startsWith('data:')) {
          final i = rawBase64.indexOf(',');
          bytes = base64Decode(rawBase64.substring(i + 1));
        } else {
          bytes = base64Decode(rawBase64);
        }
        return CircleAvatar(radius: 36, backgroundImage: MemoryImage(bytes));
      } catch (_) {}
    }
    final initial = (nom != null && nom.isNotEmpty)
        ? nom[0].toUpperCase()
        : 'U';
    return CircleAvatar(
      radius: 36,
      backgroundColor: Colors.white.withValues(alpha: 0.15),
      child: Text(
        initial,
        style: const TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.w900,
          fontSize: 28,
        ),
      ),
    );
  }

  Future<void> _pickAndUploadAvatar(UserProvider userProvider) async {
    final result = await FilePicker.pickFiles(
      type: FileType.image,
      withData: true,
    );
    if (result == null || result.files.isEmpty) return;
    final file = result.files.single;
    final bytes = file.bytes;
    if (bytes == null || bytes.isEmpty) return;
    if (bytes.length > 400 * 1024) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Image trop volumineuse (max. ~400 Ko).')),
      );
      return;
    }
    final mime = file.extension != null
        ? switch (file.extension!.toLowerCase()) {
            'png' => 'image/png',
            'gif' => 'image/gif',
            'webp' => 'image/webp',
            _ => 'image/jpeg',
          }
        : 'image/jpeg';
    final dataUrl = 'data:$mime;base64,${base64Encode(bytes)}';
    setState(() {
      _avatarBusy = true;
      _errorMessage = null;
    });
    try {
      await userProvider.uploadAvatarBase64(dataUrl);
      if (!mounted) return;
      setState(() {
        _successMessage = 'Photo de profil mise à jour.';
        _avatarBusy = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Envoi de la photo impossible: $e';
        _avatarBusy = false;
      });
    }
  }

  Future<void> _removeAvatar(UserProvider userProvider) async {
    setState(() {
      _avatarBusy = true;
      _errorMessage = null;
    });
    try {
      await userProvider.clearAvatar();
      if (!mounted) return;
      setState(() {
        _successMessage = 'Photo de profil supprimée.';
        _avatarBusy = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Suppression impossible: $e';
        _avatarBusy = false;
      });
    }
  }

  Future<bool> _confirmRelaxSecurity(String detail) async {
    final r = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Réduire la protection'),
        content: Text(
          'Attention : $detail Les données affichées pourront être copiées ou capturées plus facilement. '
          'Dans une organisation, la politique reste toujours stricte.\n\nContinuer ?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Continuer'),
          ),
        ],
      ),
    );
    return r ?? false;
  }

  Future<void> _setAntiCopie(UserProvider up, bool value) async {
    if (value == false) {
      final ok = await _confirmRelaxSecurity(
        'la désactivation du blocage copier/coller',
      );
      if (!ok) return;
    }
    setState(() => _securityBusy = true);
    try {
      await up.patchSecurityPrefs(antiCopie: value);
      if (!mounted) return;
      setState(() => _securityBusy = false);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _securityBusy = false;
        _errorMessage = 'Mise à jour impossible: $e';
      });
    }
  }

  Future<void> _setAntiCapture(UserProvider up, bool value) async {
    if (value == false) {
      final ok = await _confirmRelaxSecurity(
        'la désactivation de la limitation des captures d’écran',
      );
      if (!ok) return;
    }
    setState(() => _securityBusy = true);
    try {
      await up.patchSecurityPrefs(antiCapture: value);
      if (!mounted) return;
      setState(() => _securityBusy = false);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _securityBusy = false;
        _errorMessage = 'Mise à jour impossible: $e';
      });
    }
  }

  Future<void> _setFiligrane(UserProvider up, bool value) async {
    if (value == false) {
      final ok = await _confirmRelaxSecurity(
        'la désactivation du filigrane à l’affichage',
      );
      if (!ok) return;
    }
    setState(() => _securityBusy = true);
    try {
      await up.patchSecurityPrefs(filigraneActif: value);
      if (!mounted) return;
      setState(() => _securityBusy = false);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _securityBusy = false;
        _errorMessage = 'Mise à jour impossible: $e';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final userProvider = Provider.of<UserProvider>(context);
    final profile = userProvider.userProfile;
    final isCompact = MediaQuery.of(context).size.width < 700;

    return Scaffold(
      backgroundColor: const Color(0xFFF4F7FA),
      appBar: AppBar(
        title: const Text(
          'PARAMÈTRES SÉCURISÉS',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w900,
            letterSpacing: 1.2,
          ),
        ),
      ),
      body: ListView(
        padding: EdgeInsets.all(isCompact ? 14 : 24),
        children: [
          // --- PROFILE HEADER ---
          Container(
            padding: EdgeInsets.all(isCompact ? 18 : 32),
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
            child: isCompact
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _profileAvatarChip(
                        profile?['nomComplet']?.toString(),
                        profile?['avatarBase64']?.toString(),
                      ),
                      const SizedBox(height: 14),
                      _ProfileHeaderInfo(
                        theme: theme,
                        profile: profile,
                        avatarBusy: _avatarBusy,
                        onPickAvatar: () => _pickAndUploadAvatar(userProvider),
                        onRemoveAvatar: () => _removeAvatar(userProvider),
                      ),
                    ],
                  )
                : Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Stack(
                        alignment: Alignment.bottomRight,
                        children: [
                          _profileAvatarChip(
                            profile?['nomComplet']?.toString(),
                            profile?['avatarBase64']?.toString(),
                          ),
                          if (_avatarBusy)
                            const Positioned.fill(
                              child: Center(
                                child: SizedBox(
                                  width: 28,
                                  height: 28,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(width: 20),
                      Expanded(
                        child: _ProfileHeaderInfo(
                          theme: theme,
                          profile: profile,
                          avatarBusy: _avatarBusy,
                          onPickAvatar: () =>
                              _pickAndUploadAvatar(userProvider),
                          onRemoveAvatar: () => _removeAvatar(userProvider),
                        ),
                      ),
                    ],
                  ),
          ),
          const SizedBox(height: 32),

          if (_successMessage != null) ...[
            _MessageCard(
              icon: Icons.check_circle_rounded,
              text: _successMessage!,
              color: const Color(0xFF1E8E5A),
            ),
            const SizedBox(height: 24),
          ],
          if (_errorMessage != null) ...[
            _MessageCard(
              icon: Icons.error_outline_rounded,
              text: _errorMessage!,
              color: Colors.red,
            ),
            const SizedBox(height: 24),
          ],

          _SectionHeader(title: 'IDENTITÉ ET ACCÈS'),
          const SizedBox(height: 12),
          _SettingsSection(
            title: 'Profil',
            child: Column(
              children: [
                _InfoRow(
                  label: 'Nom complet',
                  value: '${profile?['nomComplet'] ?? 'Non renseigné'}',
                ),
                const Divider(height: 24),
                _InfoRow(
                  label: 'Email',
                  value: '${profile?['email'] ?? 'Non renseigné'}',
                ),
                const Divider(height: 24),
                _InfoRow(
                  label: 'Espace actif',
                  value: userProvider.currentOrganisationId == null
                      ? 'Coffre personnel'
                      : userProvider.currentOrganisationNom,
                ),
              ],
            ),
          ),
          const SizedBox(height: 32),

          if (userProvider.isCurrentContextOrganisation) ...[
            _SectionHeader(title: 'ORGANISATION'),
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: const Color(0xFFE8F4EE),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: const Color(0xFF1E8E5A).withValues(alpha: 0.35),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.verified_user_rounded,
                        color: Color(0xFF0A3D2E),
                      ),
                      SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Politique stricte',
                          style: TextStyle(
                            fontWeight: FontWeight.w900,
                            fontSize: 15,
                            color: Color(0xFF0A3D2E),
                          ),
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: 10),
                  Text(
                    'Dans cet espace organisation, le copier-coller et les captures sont interdits selon la politique du coffre. '
                    'Le téléchargement reste possible lorsque vos droits le permettent.',
                    style: TextStyle(
                      fontSize: 13,
                      height: 1.4,
                      color: Color(0xFF1A3D33),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 32),
          ],

          if (userProvider.isIndividualAccount &&
              !userProvider.isCurrentContextOrganisation) ...[
            _SectionHeader(title: 'PROTECTION DU COFFRE PERSONNEL'),
            const SizedBox(height: 12),
            _SettingsSection(
              title: 'Contrôles (hors organisation)',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Ces réglages s’appliquent uniquement à votre coffre personnel. '
                    'Dès que vous travaillez dans une organisation, les protections maximales sont appliquées.',
                    style: TextStyle(
                      fontSize: 13,
                      height: 1.4,
                      color: Colors.blueGrey[600],
                    ),
                  ),
                  const SizedBox(height: 16),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Bloquer copier / coller'),
                    subtitle: const Text(
                      'Raccourcis et menu contextuel dans l’application',
                    ),
                    value: userProvider.securityPrefs?['antiCopie'] != false,
                    onChanged: _securityBusy
                        ? null
                        : (v) => _setAntiCopie(userProvider, v),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Limiter les captures d’écran'),
                    subtitle: const Text('Protection d’écran sur l’appareil'),
                    value: userProvider.securityPrefs?['antiCapture'] != false,
                    onChanged: _securityBusy
                        ? null
                        : (v) => _setAntiCapture(userProvider, v),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Filigrane confidentiel'),
                    subtitle: const Text(
                      'Affichage discret sur les écrans sensibles',
                    ),
                    value:
                        userProvider.securityPrefs?['filigraneActif'] != false,
                    onChanged: _securityBusy
                        ? null
                        : (v) => _setFiligrane(userProvider, v),
                  ),
                  if (_securityBusy)
                    const Padding(
                      padding: EdgeInsets.only(top: 8),
                      child: LinearProgressIndicator(),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 32),
          ],

          _SectionHeader(title: 'SÉCURITÉ DU COFFRE'),
          const SizedBox(height: 12),
          _SettingsSection(
            title: 'Sécurité',
            child: Column(
              children: [
                _CustomTextField(
                  controller: _currentPasswordController,
                  label: 'Mot de passe actuel',
                  icon: Icons.lock_outline_rounded,
                  isPassword: true,
                ),
                const SizedBox(height: 20),
                _CustomTextField(
                  controller: _newPasswordController,
                  label: 'Nouveau mot de passe maître',
                  icon: Icons.key_rounded,
                  isPassword: true,
                ),
                const SizedBox(height: 20),
                _CustomTextField(
                  controller: _confirmPasswordController,
                  label: 'Confirmer le nouveau mot de passe',
                  icon: Icons.verified_user_outlined,
                  isPassword: true,
                ),
                const SizedBox(height: 24),
                SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: ElevatedButton(
                    onPressed: _isLoading
                        ? null
                        : () => _changePassword(
                            _currentPasswordController.text,
                            _newPasswordController.text,
                            _confirmPasswordController.text,
                          ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF0052CC),
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: _isLoading
                        ? const CircularProgressIndicator(color: Colors.white)
                        : const Text(
                            'METTRE À JOUR LE MOT DE PASSE',
                            style: TextStyle(fontWeight: FontWeight.w900),
                          ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 32),

          _SectionHeader(title: 'PRÉFÉRENCES'),
          const SizedBox(height: 12),
          _SettingsSection(
            title: 'Usage',
            child: Column(
              children: [
                _PreferenceTile(
                  icon: Icons.language_rounded,
                  title: 'Langue de l\'interface',
                  subtitle: 'Français (Gouvernemental)',
                ),
                const SizedBox(height: 12),
                _PreferenceTile(
                  icon: Icons.palette_outlined,
                  title: 'Ambiance visuelle',
                  subtitle: 'Thème Clair Premium',
                ),
              ],
            ),
          ),
          const SizedBox(height: 48),

          SizedBox(
            width: double.infinity,
            height: 56,
            child: OutlinedButton.icon(
              onPressed: _logout,
              style: OutlinedButton.styleFrom(
                foregroundColor: Colors.red,
                side: const BorderSide(color: Colors.red),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
              icon: const Icon(Icons.logout_rounded),
              label: const Text(
                'SE DÉCONNECTER DU COFFRE',
                style: TextStyle(fontWeight: FontWeight.w900),
              ),
            ),
          ),
          const SizedBox(height: 60),
        ],
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String title;
  const _SectionHeader({required this.title});

  @override
  Widget build(BuildContext context) {
    return Text(
      title,
      style: const TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w900,
        color: Colors.blueGrey,
        letterSpacing: 1.5,
      ),
    );
  }
}

class _ProfileHeaderInfo extends StatelessWidget {
  const _ProfileHeaderInfo({
    required this.theme,
    required this.profile,
    required this.avatarBusy,
    required this.onPickAvatar,
    required this.onRemoveAvatar,
  });

  final ThemeData theme;
  final Map<String, dynamic>? profile;
  final bool avatarBusy;
  final VoidCallback onPickAvatar;
  final VoidCallback onRemoveAvatar;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '${profile?['nomComplet'] ?? 'Utilisateur'}'.toUpperCase(),
          style: theme.textTheme.titleMedium?.copyWith(
            color: Colors.white,
            fontWeight: FontWeight.w900,
            letterSpacing: 1.1,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          '${profile?['email'] ?? ''}',
          style: theme.textTheme.bodyMedium?.copyWith(
            color: Colors.white.withValues(alpha: 0.7),
          ),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            TextButton.icon(
              onPressed: avatarBusy ? null : onPickAvatar,
              style: TextButton.styleFrom(
                foregroundColor: Colors.white,
                visualDensity: VisualDensity.compact,
              ),
              icon: const Icon(Icons.photo_camera_outlined, size: 18),
              label: const Text('Photo'),
            ),
            if ((profile?['avatarBase64']?.toString() ?? '').isNotEmpty)
              TextButton.icon(
                onPressed: avatarBusy ? null : onRemoveAvatar,
                style: TextButton.styleFrom(
                  foregroundColor: Colors.white70,
                  visualDensity: VisualDensity.compact,
                ),
                icon: const Icon(Icons.delete_outline, size: 18),
                label: const Text('Retirer'),
              ),
          ],
        ),
      ],
    );
  }
}

class _CustomTextField extends StatefulWidget {
  final TextEditingController controller;
  final String label;
  final IconData icon;
  final bool isPassword;

  const _CustomTextField({
    required this.controller,
    required this.label,
    required this.icon,
    this.isPassword = false,
  });

  @override
  State<_CustomTextField> createState() => _CustomTextFieldState();
}

class _CustomTextFieldState extends State<_CustomTextField> {
  bool _obscure = true;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: widget.controller,
      obscureText: widget.isPassword && _obscure,
      decoration: InputDecoration(
        labelText: widget.label,
        prefixIcon: Icon(widget.icon, size: 20),
        suffixIcon: widget.isPassword
            ? IconButton(
                icon: Icon(
                  _obscure
                      ? Icons.visibility_off_rounded
                      : Icons.visibility_rounded,
                ),
                onPressed: () => setState(() => _obscure = !_obscure),
              )
            : null,
      ),
    );
  }
}

class _SettingsSection extends StatelessWidget {
  const _SettingsSection({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w900,
              color: const Color(0xFF081A2F),
            ),
          ),
          const SizedBox(height: 20),
          child,
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: TextStyle(
              color: Colors.blueGrey[400],
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: const TextStyle(
              fontWeight: FontWeight.w900,
              color: Color(0xFF081A2F),
            ),
          ),
        ),
      ],
    );
  }
}

class _PreferenceTile extends StatelessWidget {
  const _PreferenceTile({
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  final IconData icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFF4F7FA),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          Icon(icon, color: const Color(0xFF0052CC)),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 14,
                  ),
                ),
                Text(
                  subtitle,
                  style: TextStyle(color: Colors.blueGrey[400], fontSize: 12),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MessageCard extends StatelessWidget {
  const _MessageCard({
    required this.icon,
    required this.text,
    required this.color,
  });

  final IconData icon;
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withValues(alpha: 0.2)),
      ),
      child: Row(
        children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                color: color,
                fontWeight: FontWeight.bold,
                fontSize: 13,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
