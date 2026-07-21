import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/enums/type_compte.dart';
import '../providers/auth_provider.dart';
import '../services/api_service.dart';
import '../services/key_manager_service.dart';
import 'dashboard_screen.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _organisationNameController = TextEditingController();
  final _secteurController = TextEditingController();
  final _adresseController = TextEditingController();
  final _nineaController = TextEditingController();
  final _apiService = ApiService();

  TypeCompte _typeCompte = TypeCompte.individual;
  bool _isLoading = false;

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _organisationNameController.dispose();
    _secteurController.dispose();
    _adresseController.dispose();
    _nineaController.dispose();
    super.dispose();
  }

  String? _requiredValidator(String? value) {
    if ((value ?? '').trim().isEmpty) return 'Champ requis';
    return null;
  }

  String? _organisationRequiredValidator(String? value) {
    if (_typeCompte != TypeCompte.organization) return null;
    return _requiredValidator(value);
  }

  String? _emailValidator(String? value) {
    final candidate = (value ?? '').trim();
    if (candidate.isEmpty) return 'Champ requis';
    return RegExp(r'^[^@]+@[^@]+\.[^@]+$').hasMatch(candidate)
        ? null
        : 'Email invalide';
  }

  String? _passwordValidator(String? value) {
    final candidate = value ?? '';
    if (candidate.length < 12) return '12 caracteres minimum';
    if (!RegExp(r'[a-z]').hasMatch(candidate)) return 'Ajoutez une minuscule';
    if (!RegExp(r'[A-Z]').hasMatch(candidate)) return 'Ajoutez une majuscule';
    if (!RegExp(r'\d').hasMatch(candidate)) return 'Ajoutez un chiffre';
    if (!RegExp(r'[^A-Za-z0-9]').hasMatch(candidate)) return 'Ajoutez un symbole';
    return null;
  }

  String? _nineaValidator(String? value) {
    if (_typeCompte != TypeCompte.organization) return null;
    final candidate = (value ?? '').trim();
    if (candidate.isEmpty) return 'Champ requis';
    if (!RegExp(r'^\d{7}$').hasMatch(candidate)) {
      return 'Le NINEA doit contenir 7 chiffres';
    }
    return null;
  }

  Future<void> _register() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() => _isLoading = true);
    try {
      final email = _emailController.text.trim();
      final password = _passwordController.text;
      final name = _nameController.text.trim();

      final request = {
        'email': email,
        'motDePasse': password,
        'nomComplet': name,
        'typeCompte': _typeCompte.apiValue,
        if (_typeCompte == TypeCompte.organization) ...{
          'nomOrganisation': _organisationNameController.text.trim(),
          'secteur': _secteurController.text.trim(),
          'adresse': _adresseController.text.trim(),
          'ninea': _nineaController.text.trim(),
        },
      };

      await _apiService.register(request);
      if (!mounted) return;

      // After registration, go directly to dashboard
      // The dashboard will detect keysFinalized=false and show the finalization dialog ONCE
      final auth = Provider.of<AuthProvider>(context, listen: false);
      await auth.loginWithPassword(username: email, password: password);
      if (!mounted) return;
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const DashboardScreen()),
        (route) => false,
      );
    } catch (e) {
      if (!mounted) return;
      
      // Formater le message d'erreur pour l'utilisateur
      String errorMessage = 'Inscription impossible';
      final errorMsg = e.toString();
      
      if (errorMsg.contains('Email déjà utilisé') || errorMsg.contains('already exists')) {
        errorMessage = 'Cet email est déjà utilisé. Veuillez vous connecter ou utiliser un autre email.';
      } else if (errorMsg.contains('Keycloak') || errorMsg.contains('401') || errorMsg.contains('403')) {
        errorMessage = 'Erreur de connexion au serveur d\'authentification. Veuillez réessayer.';
      } else if (errorMsg.contains('Socket') || errorMsg.contains('network') || errorMsg.contains('Connection')) {
        errorMessage = 'Impossible de joindre le serveur. Vérifiez que le backend est démarré.';
      } else if (errorMsg.contains('timeout') || errorMsg.contains('délai')) {
        errorMessage = 'Le serveur met trop de temps à répondre. Réessayez.';
      } else if (errorMsg.contains('500') || errorMsg.contains('Interne')) {
        errorMessage = 'Erreur interne du serveur. Veuillez réessayer plus tard.';
      } else if (errorMsg.contains('Exception:')) {
        final exceptionMsg = errorMsg.split('Exception:').last.trim();
        errorMessage = 'Inscription impossible: $exceptionMsg';
      } else {
        errorMessage = 'Inscription impossible: $errorMsg';
      }
      
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(errorMessage),
          backgroundColor: Colors.red,
          duration: const Duration(seconds: 5),
        ),
      );
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(0xFFF6F8FC), Color(0xFFE8F0F6)],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
        ),
        child: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final compact = constraints.maxWidth < 900;
              final phone = constraints.maxWidth < 600;
              final hero = const _RegisterHero();
              final form = _RegisterFormCard(
                formKey: _formKey,
                typeCompte: _typeCompte,
                isLoading: _isLoading,
                nameController: _nameController,
                emailController: _emailController,
                passwordController: _passwordController,
                organisationNameController: _organisationNameController,
                secteurController: _secteurController,
                adresseController: _adresseController,
                nineaController: _nineaController,
                onTypeChanged: (value) {
                  setState(() => _typeCompte = value);
                },
                onSubmit: _register,
                requiredValidator: _requiredValidator,
                emailValidator: _emailValidator,
                passwordValidator: _passwordValidator,
                organisationValidator: _organisationRequiredValidator,
                nineaValidator: _nineaValidator,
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

              return SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Expanded(flex: 5, child: _RegisterHero()),
                    const SizedBox(width: 24),
                    Expanded(flex: 6, child: form),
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

class FinalizeAccountScreen extends StatefulWidget {
  const FinalizeAccountScreen({super.key, this.initialPassword});

  final String? initialPassword;

  @override
  State<FinalizeAccountScreen> createState() => _FinalizeAccountScreenState();
}

class _FinalizeAccountScreenState extends State<FinalizeAccountScreen> {
  final _formKey = GlobalKey<FormState>();
  final _passwordController = TextEditingController();
  bool _busy = false;
  bool _obscure = true;

  @override
  void initState() {
    super.initState();
    _passwordController.text = widget.initialPassword ?? '';
  }

  @override
  void dispose() {
    _passwordController.dispose();
    super.dispose();
  }

  String? _passwordValidator(String? value) {
    final candidate = value ?? '';
    if (candidate.length < 12) return '12 caracteres minimum';
    if (!RegExp(r'[a-z]').hasMatch(candidate)) return 'Ajoutez une minuscule';
    if (!RegExp(r'[A-Z]').hasMatch(candidate)) return 'Ajoutez une majuscule';
    if (!RegExp(r'\d').hasMatch(candidate)) return 'Ajoutez un chiffre';
    if (!RegExp(r'[^A-Za-z0-9]').hasMatch(candidate)) return 'Ajoutez un symbole';
    return null;
  }

  Future<void> _finalize() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() => _busy = true);
    try {
      final keyManager = Provider.of<KeyManagerService>(context, listen: false);
      final recoveryKey = await keyManager.setupNewKeys(
        _passwordController.text,
      );

      if (!mounted) return;
      await showDialog(
        context: context,
        barrierDismissible: false,
        builder: (context) => AlertDialog(
          title: const Text('Sauvegardez votre cle de secours'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Voici votre CLE DE SECOURS. Elle est indispensable si vous oubliez votre mot de passe maitre.',
                style: TextStyle(fontWeight: FontWeight.bold),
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
      final auth = Provider.of<AuthProvider>(context, listen: false);
      await auth.checkAuth();
      if (!mounted) return;
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const DashboardScreen()),
        (route) => false,
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Finalisation impossible: $e')));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      child: Scaffold(
        appBar: AppBar(title: const Text('Finaliser mon compte')),
        body: Padding(
          padding: const EdgeInsets.all(20),
          child: Form(
            key: _formKey,
            child: Column(
              children: [
                const Text(
                  'Votre compte est authentifie, mais il manque la configuration de securite du coffre. '
                  'Entrez votre mot de passe maitre pour generer les cles et finaliser.',
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _passwordController,
                  obscureText: _obscure,
                  validator: _passwordValidator,
                  decoration: InputDecoration(
                    labelText: 'Mot de passe maitre',
                    prefixIcon: const Icon(Icons.password_rounded),
                    suffixIcon: IconButton(
                      onPressed: _busy
                          ? null
                          : () => setState(() => _obscure = !_obscure),
                      icon: Icon(
                        _obscure
                            ? Icons.visibility_off_rounded
                            : Icons.visibility_rounded,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                SizedBox(
                  width: double.infinity,
                  height: 54,
                  child: ElevatedButton(
                    onPressed: _busy ? null : _finalize,
                    child: _busy
                        ? const CircularProgressIndicator(color: Colors.white)
                        : const Text('Finaliser mon coffre'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _RegisterHero extends StatelessWidget {
  const _RegisterHero();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(28),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(32),
        gradient: const LinearGradient(
          colors: [Color(0xFF12243D), Color(0xFF0F5D73)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(18),
            ),
            child: const Icon(Icons.vpn_key_rounded, color: Colors.white),
          ),
          const SizedBox(height: 20),
          Text(
            'Creer un espace fiable des la premiere connexion',
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(
              color: Colors.white,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 14),
          Text(
            'Les cles sont generees dans l application, le compte est provisionne dans Keycloak et votre espace reste pret pour le web comme pour le mobile.',
            style: Theme.of(context).textTheme.bodyLarge?.copyWith(
              color: Colors.white.withValues(alpha: 0.82),
              height: 1.5,
            ),
          ),
          const SizedBox(height: 24),
          const _InfoLine(text: 'Flux d inscription unifie et securise'),
          const _InfoLine(text: 'Compte individuel ou organisationnel'),
          const _InfoLine(text: 'Base Docker portable pour le deploiement'),
        ],
      ),
    );
  }
}

class _RegisterFormCard extends StatelessWidget {
  const _RegisterFormCard({
    required this.formKey,
    required this.typeCompte,
    required this.isLoading,
    required this.nameController,
    required this.emailController,
    required this.passwordController,
    required this.organisationNameController,
    required this.secteurController,
    required this.adresseController,
    required this.nineaController,
    required this.onTypeChanged,
    required this.onSubmit,
    required this.requiredValidator,
    required this.emailValidator,
    required this.passwordValidator,
    required this.organisationValidator,
    required this.nineaValidator,
  });

  final GlobalKey<FormState> formKey;
  final TypeCompte typeCompte;
  final bool isLoading;
  final TextEditingController nameController;
  final TextEditingController emailController;
  final TextEditingController passwordController;
  final TextEditingController organisationNameController;
  final TextEditingController secteurController;
  final TextEditingController adresseController;
  final TextEditingController nineaController;
  final ValueChanged<TypeCompte> onTypeChanged;
  final VoidCallback onSubmit;
  final String? Function(String?) requiredValidator;
  final String? Function(String?) emailValidator;
  final String? Function(String?) passwordValidator;
  final String? Function(String?) organisationValidator;
  final String? Function(String?) nineaValidator;

  @override
  Widget build(BuildContext context) {
    final phone = MediaQuery.of(context).size.width < 600;
    return Container(
      padding: EdgeInsets.all(phone ? 18 : 28),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(phone ? 20 : 32),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF10233C).withValues(alpha: 0.08),
            blurRadius: 30,
            offset: const Offset(0, 16),
          ),
        ],
      ),
      child: Form(
        key: formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Ouverture de compte',
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                color: const Color(0xFF10233C),
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Renseignez les informations principales. La configuration cryptographique est preparee automatiquement.',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: const Color(0xFF5E7188),
                height: 1.45,
              ),
            ),
            SizedBox(height: phone ? 16 : 24),
            Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                _TypeCard(
                  label: 'Individuel',
                  icon: Icons.person_outline_rounded,
                  selected: typeCompte == TypeCompte.individual,
                  onTap: () => onTypeChanged(TypeCompte.individual),
                ),
                _TypeCard(
                  label: 'Organisation',
                  icon: Icons.apartment_rounded,
                  selected: typeCompte == TypeCompte.organization,
                  onTap: () => onTypeChanged(TypeCompte.organization),
                ),
              ],
            ),
            SizedBox(height: phone ? 16 : 24),
            TextFormField(
              controller: nameController,
              validator: requiredValidator,
              decoration: const InputDecoration(
                labelText: 'Nom complet',
                prefixIcon: Icon(Icons.badge_outlined),
              ),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: emailController,
              validator: emailValidator,
              decoration: const InputDecoration(
                labelText: 'Email',
                prefixIcon: Icon(Icons.alternate_email_rounded),
              ),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: passwordController,
              obscureText: true,
              validator: passwordValidator,
              decoration: const InputDecoration(
                labelText: 'Mot de passe maitre',
                prefixIcon: Icon(Icons.password_rounded),
              ),
            ),
            if (typeCompte == TypeCompte.organization) ...[
              const SizedBox(height: 24),
              Text(
                'Informations organisation',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                  color: const Color(0xFF16314D),
                ),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: organisationNameController,
                validator: organisationValidator,
                decoration: const InputDecoration(
                  labelText: 'Nom de l organisation',
                  prefixIcon: Icon(Icons.business_outlined),
                ),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: secteurController,
                validator: organisationValidator,
                decoration: const InputDecoration(
                  labelText: 'Secteur',
                  prefixIcon: Icon(Icons.work_outline_rounded),
                ),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: adresseController,
                validator: organisationValidator,
                decoration: const InputDecoration(
                  labelText: 'Adresse',
                  prefixIcon: Icon(Icons.location_on_outlined),
                ),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: nineaController,
                validator: nineaValidator,
                decoration: const InputDecoration(
                  labelText: 'NINEA',
                  prefixIcon: Icon(Icons.numbers_rounded),
                ),
              ),
            ],
            SizedBox(height: phone ? 20 : 28),
            SizedBox(
              width: double.infinity,
              height: 56,
              child: ElevatedButton(
                onPressed: isLoading ? null : onSubmit,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF0F5D73),
                  foregroundColor: Colors.white,
                ),
                child: isLoading
                    ? const CircularProgressIndicator(color: Colors.white)
                    : const Text(
                        'Creer mon coffre',
                        style: TextStyle(fontWeight: FontWeight.w800),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TypeCard extends StatelessWidget {
  const _TypeCard({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          color: selected
              ? const Color(0xFF0F5D73).withValues(alpha: 0.08)
              : const Color(0xFFF5F8FC),
          border: Border.all(
            color: selected ? const Color(0xFF0F5D73) : const Color(0xFFD9E3EF),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              color: selected
                  ? const Color(0xFF0F5D73)
                  : const Color(0xFF667A91),
            ),
            const SizedBox(width: 10),
            Text(
              label,
              style: TextStyle(
                fontWeight: FontWeight.w700,
                color: selected
                    ? const Color(0xFF0F5D73)
                    : const Color(0xFF22364D),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _InfoLine extends StatelessWidget {
  const _InfoLine({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          const Icon(Icons.check_circle_outline, color: Color(0xFF9BF3DE)),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              text,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: Colors.white.withValues(alpha: 0.9),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
