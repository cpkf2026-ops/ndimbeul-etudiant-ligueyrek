import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/router/route_paths.dart';
import '../../../../app/theme/app_colors.dart';
import '../providers/auth_provider.dart';

/// Retour de « Continuer avec Google / Facebook / Microsoft » : Laravel renvoie ici avec un
/// code à usage unique (60 s), échangé contre la session. Le routeur envoie ensuite vers
/// l'accueil, ou vers « Compléter mon profil » pour un nouveau compte.
class ConnexionSocialeScreen extends ConsumerStatefulWidget {
  const ConnexionSocialeScreen({super.key, this.code, this.erreur});

  final String? code;
  final String? erreur;

  @override
  ConsumerState<ConnexionSocialeScreen> createState() => _ConnexionSocialeScreenState();
}

class _ConnexionSocialeScreenState extends ConsumerState<ConnexionSocialeScreen> {
  String? _erreur;

  @override
  void initState() {
    super.initState();
    _erreur = widget.erreur;
    if (_erreur == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _echanger());
    }
  }

  Future<void> _echanger() async {
    final code = widget.code;
    if (code == null || code.isEmpty) {
      setState(() => _erreur = 'Lien de connexion invalide. Réessaie.');
      return;
    }
    final echec = await ref.read(authProvider.notifier).loginSocial(code);
    if (!mounted) return;
    if (echec != null) {
      setState(() => _erreur = echec.message);
      return;
    }
    context.go(RoutePaths.dashboard); // le routeur redirige vers le profil à compléter si besoin
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: _erreur == null
              ? const Column(mainAxisSize: MainAxisSize.min, children: [
                  CircularProgressIndicator(color: AppColors.primary),
                  SizedBox(height: 20),
                  Text('Connexion en cours…'),
                ])
              : Column(mainAxisSize: MainAxisSize.min, children: [
                  const Icon(Icons.error_outline_rounded, size: 48, color: AppColors.error),
                  const SizedBox(height: 16),
                  Text(_erreur!, textAlign: TextAlign.center),
                  const SizedBox(height: 24),
                  ElevatedButton(
                    onPressed: () => context.go(RoutePaths.login),
                    child: const Text('Retour à la connexion'),
                  ),
                ]),
        ),
      ),
    );
  }
}
