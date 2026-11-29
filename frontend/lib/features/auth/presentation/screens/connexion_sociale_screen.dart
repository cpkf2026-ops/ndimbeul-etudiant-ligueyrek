import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/router/route_paths.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../core/di/core_providers.dart';
import '../../../../core/network/api_endpoints.dart';
import '../../../../core/utils/validators.dart';
import '../../domain/entities/user.dart';
import '../providers/auth_provider.dart';
import '../widgets/auth_form_field.dart';

/// Retour de « Continuer avec Google / Facebook / Microsoft » : Laravel renvoie ici avec un
/// code à usage unique (60 s), échangé contre la session.
///
/// Compte tout juste créé par le service : Google/Facebook/Microsoft ne nous donnent jamais
/// le mot de passe de l'utilisateur. On lui propose donc d'en CHOISIR un pour Ndimbeul,
/// pour pouvoir aussi se connecter avec son email et ce mot de passe (« Plus tard » possible).
class ConnexionSocialeScreen extends ConsumerStatefulWidget {
  const ConnexionSocialeScreen({super.key, this.code, this.erreur});

  final String? code;
  final String? erreur;

  @override
  ConsumerState<ConnexionSocialeScreen> createState() => _ConnexionSocialeScreenState();
}

class _ConnexionSocialeScreenState extends ConsumerState<ConnexionSocialeScreen> {
  final _formKey = GlobalKey<FormState>();
  final _motDePasse = TextEditingController();
  final _confirmation = TextEditingController();
  String? _erreur;
  User? _utilisateur; // non null : connexion réussie, choix du mot de passe à faire
  bool _envoi = false;

  @override
  void initState() {
    super.initState();
    _erreur = widget.erreur;
    if (_erreur == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _echanger());
    }
  }

  @override
  void dispose() {
    _motDePasse.dispose();
    _confirmation.dispose();
    super.dispose();
  }

  Future<void> _echanger() async {
    final code = widget.code;
    if (code == null || code.isEmpty) {
      setState(() => _erreur = 'Lien de connexion invalide. Réessaie.');
      return;
    }
    final r = await ref.read(authProvider.notifier).loginSocial(code);
    if (!mounted) return;
    if (r.echec != null) {
      setState(() => _erreur = r.echec!.message);
      return;
    }
    if (r.doitChoisirMotDePasse) {
      setState(() => _utilisateur = r.utilisateur);
    } else {
      _terminer(r.utilisateur!);
    }
  }

  void _terminer(User utilisateur) {
    ref.read(authProvider.notifier).terminerConnexionSociale(utilisateur);
    context.go(RoutePaths.dashboard); // le routeur redirige vers le profil à compléter si besoin
  }

  Future<void> _enregistrerMotDePasse() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _envoi = true);
    try {
      await ref.read(dioProvider).post(ApiEndpoints.choisirMotDePasse, data: {
        'mot_de_passe': _motDePasse.text,
        'mot_de_passe_confirmation': _confirmation.text,
      });
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Mot de passe enregistré : tu peux aussi te connecter avec ton email.'),
      ));
      _terminer(_utilisateur!);
    } on DioException catch (e) {
      if (!mounted) return;
      final message = (e.response?.data is Map ? (e.response!.data as Map)['message'] : null)?.toString();
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        backgroundColor: AppColors.error,
        content: Text(message ?? 'Impossible d\'enregistrer le mot de passe. Réessaie.'),
      ));
      setState(() => _envoi = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final Widget contenu;
    if (_erreur != null) {
      contenu = Column(mainAxisSize: MainAxisSize.min, children: [
        const Icon(Icons.error_outline_rounded, size: 48, color: AppColors.error),
        const SizedBox(height: 16),
        Text(_erreur!, textAlign: TextAlign.center),
        const SizedBox(height: 24),
        ElevatedButton(
          onPressed: () => context.go(RoutePaths.login),
          child: const Text('Retour à la connexion'),
        ),
      ]);
    } else if (_utilisateur != null) {
      contenu = Form(
        key: _formKey,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          Text('Bienvenue ${_utilisateur!.prenom} !', style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: 8),
          Text(
            'Choisis un mot de passe pour Ndimbeul-Étudiant : tu pourras te connecter avec '
            'ton email (${_utilisateur!.email}) et ce mot de passe, ou toujours avec le même bouton.',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          const SizedBox(height: 20),
          AuthFormField(
            label: 'Mot de passe',
            controller: _motDePasse,
            obscureText: true,
            prefixIcon: Icons.lock_outline_rounded,
            validator: Validators.nouveauMotDePasse,
          ),
          const SizedBox(height: 6),
          Text('6 caractères minimum (lettres, chiffres ou symboles, comme vous voulez).',
              style: Theme.of(context).textTheme.bodySmall),
          const SizedBox(height: 16),
          AuthFormField(
            label: 'Confirmer le mot de passe',
            controller: _confirmation,
            obscureText: true,
            prefixIcon: Icons.lock_outline_rounded,
            textInputAction: TextInputAction.done,
            validator: (v) => Validators.confirmPassword(v, _motDePasse.text),
          ),
          const SizedBox(height: 24),
          ElevatedButton(
            onPressed: _envoi ? null : _enregistrerMotDePasse,
            child: _envoi
                ? const SizedBox(
                    width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                : const Text('Enregistrer mon mot de passe'),
          ),
          TextButton(
            onPressed: _envoi ? null : () => _terminer(_utilisateur!),
            child: const Text('Plus tard'),
          ),
        ]),
      );
    } else {
      contenu = const Column(mainAxisSize: MainAxisSize.min, children: [
        CircularProgressIndicator(color: AppColors.primary),
        SizedBox(height: 20),
        Text('Connexion en cours…'),
      ]);
    }

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(28),
            child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 440), child: contenu),
          ),
        ),
      ),
    );
  }
}
