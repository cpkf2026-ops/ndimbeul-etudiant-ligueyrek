import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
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

/// Logos officiels (SVG intégrés, nets à toutes les tailles) — Google « G » 4 couleurs,
/// Facebook « f » bleu, Microsoft 4 carrés — tels que fournis dans les chartes de connexion
/// de chaque service.
class _Logo extends StatelessWidget {
  const _Logo({required this.fournisseur});
  final String fournisseur;

  static const _google = '''<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 48 48"><path fill="#EA4335" d="M24 9.5c3.54 0 6.71 1.22 9.21 3.6l6.85-6.85C35.9 2.38 30.47 0 24 0 14.62 0 6.51 5.38 2.56 13.22l7.98 6.19C12.43 13.72 17.74 9.5 24 9.5z"/><path fill="#4285F4" d="M46.98 24.55c0-1.57-.15-3.09-.38-4.55H24v9.02h12.94c-.58 2.96-2.26 5.48-4.78 7.18l7.73 6c4.51-4.18 7.09-10.36 7.09-17.65z"/><path fill="#FBBC05" d="M10.53 28.59c-.48-1.45-.76-2.99-.76-4.59s.27-3.14.76-4.59l-7.98-6.19C.92 16.46 0 20.12 0 24c0 3.88.92 7.54 2.56 10.78l7.97-6.19z"/><path fill="#34A853" d="M24 48c6.48 0 11.93-2.13 15.89-5.81l-7.73-6c-2.15 1.45-4.92 2.3-8.16 2.3-6.26 0-11.57-4.22-13.47-9.91l-7.98 6.19C6.51 42.62 14.62 48 24 48z"/></svg>''';

  static const _facebook = '''<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 36 36"><path fill="#0866FF" d="M15 35.8C6.5 34.3 0 26.9 0 18 0 8.1 8.1 0 18 0s18 8.1 18 18c0 8.9-6.5 16.3-15 17.8l-1-.8h-4l-1 .8z"/><path fill="#FFFFFF" d="m25 23 .8-5H21v-3.5c0-1.4.5-2.5 2.7-2.5H26V7.4c-1.3-.2-2.7-.4-4-.4-4.1 0-7 2.5-7 7v4h-4.5v5H15v12.7c1 .2 2 .3 3 .3s2-.1 3-.3V23h4z"/></svg>''';

  static const _microsoft = '''<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 21 21"><rect x="1" y="1" width="9" height="9" fill="#F25022"/><rect x="11" y="1" width="9" height="9" fill="#7FBA00"/><rect x="1" y="11" width="9" height="9" fill="#00A4EF"/><rect x="11" y="11" width="9" height="9" fill="#FFB900"/></svg>''';

  @override
  Widget build(BuildContext context) {
    final svg = switch (fournisseur) {
      'google' => _google,
      'facebook' => _facebook,
      _ => _microsoft,
    };
    return SvgPicture.string(svg, width: 22, height: 22);
  }
}
