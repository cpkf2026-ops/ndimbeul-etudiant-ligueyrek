import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/network/api_endpoints.dart';
import '../../../../shared/extensions/context_extensions.dart';
import '../providers/auth_provider.dart';

/// « Continuer avec Google / Facebook / Microsoft » (écrans Connexion et Inscription).
/// N'affiche que les services configurés côté serveur : tant qu'aucun identifiant n'est
/// renseigné sur Render, le bloc entier reste invisible (aucun bouton cassé).
class BoutonsConnexionSociale extends ConsumerWidget {
  const BoutonsConnexionSociale({super.key});

  static const _libelles = {
    'google': 'Continuer avec Google',
    'facebook': 'Continuer avec Facebook',
    'microsoft': 'Continuer avec Microsoft',
  };

  Future<void> _ouvrir(BuildContext context, String fournisseur) async {
    final uri = Uri.parse('${AppConstants.baseUrl}${ApiEndpoints.socialRedirection(fournisseur)}');
    // Même onglet : le service renvoie ensuite vers l'application (#/connexion-sociale).
    final ok = await launchUrl(uri, webOnlyWindowName: '_self');
    if (!ok && context.mounted) {
      context.showSnack('Impossible d\'ouvrir la page de connexion.', isError: true);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final fournisseurs = ref.watch(fournisseursSociauxProvider).valueOrNull ?? const [];
    final connus = fournisseurs.where(_libelles.containsKey).toList();
    if (connus.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 20),
        Row(children: [
          const Expanded(child: Divider(color: AppColors.border)),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Text('ou', style: Theme.of(context).textTheme.bodySmall),
          ),
          const Expanded(child: Divider(color: AppColors.border)),
        ]),
        const SizedBox(height: 16),
        for (final f in connus) ...[
          OutlinedButton(
            onPressed: () => _ouvrir(context, f),
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(50),
              backgroundColor: Colors.white,
              side: const BorderSide(color: AppColors.border),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            ),
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              _Logo(fournisseur: f),
              const SizedBox(width: 12),
              Text(
                _libelles[f]!,
                style: const TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.w600, fontSize: 15),
              ),
            ]),
          ),
          const SizedBox(height: 10),
        ],
      ],
    );
  }
}

/// Petits logos dessinés (pas d'image à télécharger).
class _Logo extends StatelessWidget {
  const _Logo({required this.fournisseur});
  final String fournisseur;

  @override
  Widget build(BuildContext context) {
    switch (fournisseur) {
      case 'google':
        return const SizedBox(
          width: 22,
          child: Text('G',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: Color(0xFF4285F4))),
        );
      case 'facebook':
        return Container(
          width: 22,
          height: 22,
          alignment: Alignment.center,
          decoration: const BoxDecoration(color: Color(0xFF1877F2), shape: BoxShape.circle),
          child: const Text('f',
              style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w800, height: 1.25)),
        );
      default: // microsoft : quatre carrés
        const couleurs = [Color(0xFFF25022), Color(0xFF7FBA00), Color(0xFF00A4EF), Color(0xFFFFB900)];
        return SizedBox(
          width: 20,
          height: 20,
          child: GridView.count(
            crossAxisCount: 2,
            mainAxisSpacing: 2,
            crossAxisSpacing: 2,
            physics: const NeverScrollableScrollPhysics(),
            padding: EdgeInsets.zero,
            children: [for (final c in couleurs) ColoredBox(color: c)],
          ),
        );
    }
  }
}
