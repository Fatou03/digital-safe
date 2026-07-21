import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/auth_provider.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import 'dashboard_screen.dart';
import 'forgot_password_screen.dart';
import 'register_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _isLoading = false;
  bool _obscurePassword = true;
  bool _autoFinalizeChecked = false;

  String _extractErrorMessage(Object e) {
    var msg = e.toString();
    if (msg.startsWith('Exception: ')) {
      msg = msg.substring('Exception: '.length);
    }
    final trimmed = msg.trim();
    if (trimmed.startsWith('{') && trimmed.endsWith('}')) {
      try {
        final decoded = jsonDecode(trimmed);
        if (decoded is Map) {
          final m = decoded['message'];
          if (m is String && m.trim().isNotEmpty) return m.trim();
          final d = decoded['error_description'];
          if (d is String && d.trim().isNotEmpty) return d.trim();
        }
      } catch (_) {}
    }
    return msg;
  }

  bool _needsFinalization(String message) {
    final m = message.toLowerCase();
    if (m.contains('keycloak') || m.contains('mot de passe non defini')) {
      return false;
    }
    return m.contains('aucun coff') ||
        m.contains('coffre applicatif') ||
        (m.contains('terminez') && m.contains('inscription')) ||
        (m.contains('finaliser') && m.contains('inscription')) ||
        (m.contains('compte') && m.contains('n est pas finalis'));
  }

  bool _needsKeycloakSetup(String message) {
    final m = message.toLowerCase();
    return m.contains('keycloak') ||
        m.contains('mot de passe non defini') ||
        m.contains('account is not fully set up') ||
        m.contains('account is not fully setup');
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _maybeAutoFinalize());
  }

  Future<void> _maybeAutoFinalize() async {
    if (_autoFinalizeChecked || !mounted) return;
    _autoFinalizeChecked = true;
    try {
      await ApiService().getMe();
    } catch (e) {
      if (!mounted) return;
      final msg = _extractErrorMessage(e);
      if (_needsKeycloakSetup(msg)) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(msg)));
        return;
      }
      if (_needsFinalization(msg)) {
        await _openFinalizeFlow();
      }
    }
  }

  Future<void> _openFinalizeFlow() async {
    // After login, go directly to dashboard
    // The dashboard will detect keysFinalized=false and show the finalization dialog ONCE
    final auth = Provider.of<AuthProvider>(context, listen: false);
    await auth.loginWithPassword(
      username: _emailController.text.trim(),
      password: _passwordController.text,
    );
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const DashboardScreen()),
      (route) => false,
    );
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _loginWithPassword(AuthProvider auth) async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    setState(() => _isLoading = true);
    try {
      await auth.loginWithPassword(
        username: _emailController.text.trim(),
        password: _passwordController.text,
      );

      // Vérifier que l'authentification a réussi AVANT de naviguer
      if (!mounted) return;
      if (!auth.isAuthenticated) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Identifiants incorrects. Veuillez réessayer.'),
            backgroundColor: Colors.red,
          ),
        );
        return; // Rester sur la page de login
      }

      // Navigation uniquement si authentification réussie
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const DashboardScreen()),
        (route) => false,
      );
    } catch (e) {
      if (!mounted) return;
      final msg = _extractErrorMessage(e);
      
      // Cas spéciaux : finalisation ou Keycloak
      if (_needsKeycloakSetup(msg)) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(msg)),
        );
        return; // Rester sur login
      }
      
      if (_needsFinalization(msg)) {
        // Pour la finalisation, on navigue quand même car l'user est authentifié
        await _openFinalizeFlow();
        return;
      }
      
      // Erreur générique : rester sur login avec message clair
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(msg),
          backgroundColor: Colors.red,
          duration: const Duration(seconds: 5),
        ),
      );
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _loginWithKeycloak(AuthProvider auth) async {
    setState(() => _isLoading = true);
    try {
      await auth.login();
      if (!mounted) return;
      if (auth.isAuthenticated) {
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(builder: (_) => const DashboardScreen()),
          (route) => false,
        );
      }
    } catch (e) {
      if (!mounted) return;
      final msg = _extractErrorMessage(e);
      if (_needsKeycloakSetup(msg)) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(msg)));
        return;
      }
      if (_needsFinalization(msg)) {
        await _openFinalizeFlow();
        return;
      }
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Connexion SSO impossible: $msg')));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = Provider.of<AuthProvider>(context, listen: false);

    return Scaffold(
      backgroundColor: AppColors.surface,
      body: Container(
        color: AppColors.surface,
        child: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final compact = constraints.maxWidth < 980;
              final phone = constraints.maxWidth < 600;
              final hero = const _HeroPanel();
              final form = _AuthCard(
                formKey: _formKey,
                emailController: _emailController,
                passwordController: _passwordController,
                isLoading: _isLoading,
                obscurePassword: _obscurePassword,
                onTogglePassword: () {
                  setState(() => _obscurePassword = !_obscurePassword);
                },
                onForgotPassword: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const ForgotPasswordScreen(),
                    ),
                  );
                },
                onLogin: () => _loginWithPassword(auth),
                onKeycloakLogin: () => _loginWithKeycloak(auth),
                onRegister: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const RegisterScreen()),
                  );
                },
              );

              if (compact) {
                return SingleChildScrollView(
                  padding: EdgeInsets.all(phone ? 12 : 20),
                  child: Column(
                    children: [
                      if (!phone) hero,
                      if (!phone) const SizedBox(height: 20),
                      form,
                    ],
                  ),
                );
              }

              return Padding(
                padding: const EdgeInsets.all(24),
                child: Row(
                  children: [
                    const Expanded(flex: 6, child: _HeroPanel()),
                    const SizedBox(width: 24),
                    Expanded(
                      flex: 5,
                      child: Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 520),
                          child: form,
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _HeroPanel extends StatelessWidget {
  const _HeroPanel();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(32),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(8),
        color: AppColors.primary,
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.08),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Icon(
              Icons.lock_person_rounded,
              color: Colors.white,
              size: 34,
            ),
          ),
          const SizedBox(height: 28),
          Text(
            'Coffre fort numerique securise',
            style: Theme.of(context).textTheme.headlineMedium?.copyWith(
              color: Colors.white,
              fontWeight: FontWeight.w900,
              height: 1.1,
            ),
          ),
          const SizedBox(height: 14),
          Text(
            'Une seule plateforme pour proteger, organiser et partager les documents sensibles sur web et mobile.',
            style: Theme.of(context).textTheme.bodyLarge?.copyWith(
              color: Colors.white.withValues(alpha: 0.82),
              height: 1.5,
            ),
          ),
          const SizedBox(height: 28),
          const _FeatureChip(
            icon: Icons.shield_outlined,
            text: 'Authentification centralisee avec Keycloak',
          ),
          const _FeatureChip(
            icon: Icons.cloud_done_outlined,
            text: 'Stockage chiffre et orchestration Docker',
          ),
          const _FeatureChip(
            icon: Icons.devices_outlined,
            text: 'Experience unifiee pour web et mobile Flutter',
          ),
        ],
      ),
    );
  }
}

class _AuthCard extends StatelessWidget {
  const _AuthCard({
    required this.formKey,
    required this.emailController,
    required this.passwordController,
    required this.isLoading,
    required this.obscurePassword,
    required this.onTogglePassword,
    required this.onForgotPassword,
    required this.onLogin,
    required this.onKeycloakLogin,
    required this.onRegister,
  });

  final GlobalKey<FormState> formKey;
  final TextEditingController emailController;
  final TextEditingController passwordController;
  final bool isLoading;
  final bool obscurePassword;
  final VoidCallback onTogglePassword;
  final VoidCallback onForgotPassword;
  final VoidCallback onLogin;
  final VoidCallback onKeycloakLogin;
  final VoidCallback onRegister;

  @override
  Widget build(BuildContext context) {
    final phone = MediaQuery.of(context).size.width < 600;
    return Container(
      padding: EdgeInsets.all(phone ? 18 : 28),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Connexion',
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.w900,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Accedez a votre espace securise et retrouvez vos dossiers, journaux et partages.',
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: AppColors.textMuted,
              height: 1.5,
            ),
          ),
          SizedBox(height: phone ? 18 : 28),
          Form(
            key: formKey,
            child: Column(
              children: [
                TextFormField(
                  controller: emailController,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(
                    labelText: 'Email',
                    prefixIcon: Icon(Icons.alternate_email_rounded),
                  ),
                  validator: (value) {
                    final candidate = (value ?? '').trim();
                    if (candidate.isEmpty) return 'Email requis';
                    return RegExp(r'^[^@]+@[^@]+\.[^@]+$').hasMatch(candidate)
                        ? null
                        : 'Email invalide';
                  },
                ),
                const SizedBox(height: 18),
                TextFormField(
                  controller: passwordController,
                  obscureText: obscurePassword,
                  onFieldSubmitted: (_) => onLogin(),
                  decoration: InputDecoration(
                    labelText: 'Mot de passe',
                    prefixIcon: const Icon(Icons.key_rounded),
                    suffixIcon: IconButton(
                      onPressed: onTogglePassword,
                      icon: Icon(
                        obscurePassword
                            ? Icons.visibility_off_rounded
                            : Icons.visibility_rounded,
                      ),
                    ),
                  ),
                  validator: (value) {
                    if ((value ?? '').isEmpty) return 'Mot de passe requis';
                    return null;
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              onPressed: isLoading ? null : onForgotPassword,
              child: const Text('Mot de passe oublie ?'),
            ),
          ),
          SizedBox(height: phone ? 12 : 16),
          SizedBox(
            width: double.infinity,
            height: 56,
            child: ElevatedButton(
              onPressed: isLoading ? null : onLogin,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
              ),
              child: isLoading
                  ? const CircularProgressIndicator(color: Colors.white)
                  : const Text(
                      'Acceder a mon coffre',
                      style: TextStyle(fontWeight: FontWeight.w800),
                    ),
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            height: 54,
            child: OutlinedButton.icon(
              onPressed: isLoading ? null : onKeycloakLogin,
              icon: const Icon(Icons.admin_panel_settings_outlined),
              label: const Text('Connexion via Keycloak'),
            ),
          ),
          SizedBox(height: phone ? 14 : 22),
          Wrap(
            alignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              const Text('Pas encore de compte ? '),
              TextButton(
                onPressed: isLoading ? null : onRegister,
                child: const Text('Creer un espace'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _FeatureChip extends StatelessWidget {
  const _FeatureChip({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        children: [
          Icon(icon, color: const Color(0xFFB7FFF3), size: 20),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              text,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: Colors.white.withValues(alpha: 0.92),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
