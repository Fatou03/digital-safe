import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/auth_provider.dart';
import '../providers/user_provider.dart';

/// Service de verrouillage automatique après inactivité
/// Verrouille l'application après 3 minutes sans action
/// ou lors du passage en arrière-plan
class AutoLockService extends ChangeNotifier {
  Timer? _inactivityTimer;
  bool _isLocked = false;
  DateTime? _lastActivityTime;
  
  // Durée d'inactivité avant verrouillage (3 minutes)
  static const Duration lockTimeout = Duration(minutes: 3);
  
  bool get isLocked => _isLocked;
  DateTime? get lastActivityTime => _lastActivityTime;
  
  /// Réinitialise le timer d'inactivité
  /// À appeler à chaque action utilisateur
  void resetTimer() {
    _lastActivityTime = DateTime.now();
    _inactivityTimer?.cancel();
    _inactivityTimer = Timer(lockTimeout, _lock);
    notifyListeners();
  }
  
  /// Verrouille l'application
  void _lock() {
    if (!_isLocked) {
      _isLocked = true;
      _inactivityTimer?.cancel();
      notifyListeners();
    }
  }
  
  /// Déverrouille l'application après authentification réussie
  void unlock() {
    _isLocked = false;
    resetTimer();
    notifyListeners();
  }
  
  /// Active le verrouillage immédiat (ex: passage en arrière-plan)
  void lockNow() {
    _lock();
  }
  
  /// Nettoie les ressources
  @override
  void dispose() {
    _inactivityTimer?.cancel();
    super.dispose();
  }
}

/// Widget wrapper pour détecter l'activité utilisateur
/// Capture les taps, swipes, et autres interactions
class ActivityDetector extends StatelessWidget {
  const ActivityDetector({
    super.key,
    required this.child,
  });

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final autoLock = Provider.of<AutoLockService>(context, listen: false);
    
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (_) => autoLock.resetTimer(),
      child: GestureDetector(
        behavior: HitTestBehavior.translucent,
        onTap: () => autoLock.resetTimer(),
        onPanUpdate: (_) => autoLock.resetTimer(),
        child: child,
      ),
    );
  }
}

/// Overlay de verrouillage affiché quand l'app est verrouillée
class LockScreenOverlay extends StatelessWidget {
  const LockScreenOverlay({super.key});

  @override
  Widget build(BuildContext context) {
    final autoLock = Provider.of<AutoLockService>(context);
    
    if (!autoLock.isLocked) {
      return const SizedBox.shrink();
    }
    
    return Positioned.fill(
      child: Container(
        color: Colors.black.withValues(alpha: 0.95),
        child: Center(
          child: Card(
            margin: const EdgeInsets.symmetric(horizontal: 32),
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.lock_outline,
                    size: 64,
                    color: Colors.blue,
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Application verrouillée',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Dernière activité: ${_formatTime(autoLock.lastActivityTime)}',
                    style: TextStyle(
                      fontSize: 12,
                      color: Colors.grey[600],
                    ),
                  ),
                  const SizedBox(height: 24),
                  const Text(
                    'Connectez-vous pour continuer',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 14),
                  ),
                  const SizedBox(height: 24),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: () => _showUnlockDialog(context),
                      icon: const Icon(Icons.lock_open),
                      label: const Text('Déverrouiller'),
                      style: ElevatedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: () => _switchAccount(context),
                      icon: const Icon(Icons.switch_account),
                      label: const Text('Changer de compte'),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
  
  String _formatTime(DateTime? time) {
    if (time == null) return 'Inconnue';
    return '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}';
  }
  
  void _showUnlockDialog(BuildContext context) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => const _UnlockDialog(),
    );
  }
  
  Future<void> _switchAccount(BuildContext context) async {
    final auth = Provider.of<AuthProvider>(context, listen: false);
    final autoLock = Provider.of<AutoLockService>(context, listen: false);
    final userProvider = Provider.of<UserProvider>(context, listen: false);
    
    // Close the dialog first before doing async operations
    if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    }
    
    // Logout, unlock, and clear user data
    await auth.logout();
    autoLock.unlock();
    userProvider.clear(); // Clear cached user profile
    
    // Note: After logout, the main app routing will automatically
    // show the login screen since isAuthenticated becomes false
  }
}

/// Dialog de déverrouillage
class _UnlockDialog extends StatefulWidget {
  const _UnlockDialog();

  @override
  State<_UnlockDialog> createState() => _UnlockDialogState();
}

class _UnlockDialogState extends State<_UnlockDialog> {
  final _passwordController = TextEditingController();
  bool _isLoading = false;
  String? _error;

  @override
  void dispose() {
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _unlock() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      // Récupérer l'email du UserProvider
      final userProvider = Provider.of<UserProvider>(context, listen: false);
      final email = userProvider.userProfile?['email'] as String?;
      
      if (email == null || email.isEmpty) {
        // Si le profil n'est pas disponible, utiliser un message plus clair
        setState(() {
          _error = 'Utilisateur non trouvé. Veuillez vous reconnecter.';
        });
        return;
      }
      
      // Vérifier le mot de passe via le AuthProvider
      final auth = Provider.of<AuthProvider>(context, listen: false);
      final success = await auth.verifyPassword(
        username: email,
        password: _passwordController.text,
      );
      
      if (success && mounted) {
        final autoLock = Provider.of<AutoLockService>(context, listen: false);
        autoLock.unlock();
        Navigator.of(context).pop();
      } else if (mounted) {
        setState(() {
          _error = 'Mot de passe incorrect';
        });
      }
    } catch (e) {
      if (mounted) {
        String errorMsg = 'Erreur: $e';
        // Messages d'erreur plus clairs
        if (e.toString().contains('Utilisateur non trouvé') || 
            e.toString().contains('user not found')) {
          errorMsg = 'Utilisateur non trouvé. Veuillez vous reconnecter.';
        } else if (e.toString().contains('401') || e.toString().contains('Unauthorized')) {
          errorMsg = 'Mot de passe incorrect';
        }
        setState(() {
          _error = errorMsg;
        });
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Row(
        children: [
          Icon(Icons.lock_open, color: Colors.blue),
          SizedBox(width: 12),
          Text('Déverrouiller'),
        ],
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text(
            'Entrez votre mot de passe pour déverrouiller l\'application',
            style: TextStyle(fontSize: 14),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _passwordController,
            obscureText: true,
            autofocus: true,
            decoration: InputDecoration(
              labelText: 'Mot de passe',
              prefixIcon: const Icon(Icons.password),
              border: const OutlineInputBorder(),
              errorText: _error,
            ),
            onSubmitted: (_) => _unlock(),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: _isLoading ? null : () => Navigator.of(context).pop(),
          child: const Text('Annuler'),
        ),
        FilledButton(
          onPressed: _isLoading ? null : _unlock,
          child: _isLoading
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('Déverrouiller'),
        ),
      ],
    );
  }
}
