import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../app/router/route_paths.dart';
import '../../app/theme/app_colors.dart';
import '../../core/constants/app_constants.dart';
import '../../features/auth/domain/entities/user.dart';
import '../extensions/context_extensions.dart';
import 'app_logo_button.dart';
import 'sidebar_nav.dart';

/// Header commun à TOUTES les pages du shell (voir MainShell) : même barre partout, au-dessus
/// du titre propre à chaque page.
///   - gauche : logo + nom (téléphone, où il n'y a pas de menu latéral) ou rubrique courante ;
///   - droite : connecté -> notifications + menu du compte ; visiteur -> S'inscrire / Se connecter.
class EnTeteApp extends StatelessWidget {
  const EnTeteApp({
    super.key,
    required this.currentIndex,
    required this.user,
    required this.onDeconnexion,
  });

  /// Branche active du shell (pour afficher le nom de la rubrique).
  final int currentIndex;
  final User? user;
  final VoidCallback onDeconnexion;

  String? get _rubrique {
    for (final d in kSidebarNavDestinations) {
      if (d.branchIndex == currentIndex) return d.label;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final mobile = context.isMobile;
    final connecte = user != null;

    return Material(
      color: AppColors.surface,
      child: SafeArea(
        bottom: false,
        child: Container(
          height: 56,
          padding: EdgeInsets.symmetric(horizontal: mobile ? 12 : 20),
          decoration: const BoxDecoration(
            border: Border(bottom: BorderSide(color: AppColors.border)),
          ),
          child: Row(
            children: [
              if (mobile) ...[
                const AppLogoButton(size: 32),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    AppConstants.appName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
                  ),
                ),
              ] else
                Expanded(
                  child: Text(
                    _rubrique ?? '',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.textTheme.titleMedium?.copyWith(color: AppColors.textSecondary),
                  ),
                ),
              if (connecte) ...[
                IconButton(
                  tooltip: 'Actualités et notifications',
                  onPressed: () => context.go(RoutePaths.news),
                  icon: const Icon(Icons.notifications_none_rounded, color: AppColors.textPrimary),
                ),
                const SizedBox(width: 4),
                _MenuCompte(user: user!, onDeconnexion: onDeconnexion),
              ] else ...[
                if (!mobile)
                  TextButton(
                    onPressed: () => context.push(RoutePaths.register),
                    style: TextButton.styleFrom(foregroundColor: AppColors.primary),
                    child: const Text("S'inscrire", style: TextStyle(fontWeight: FontWeight.w700)),
                  ),
                const SizedBox(width: 6),
                FilledButton.icon(
                  onPressed: () => context.push(RoutePaths.login),
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(100)),
                  ),
                  icon: const Icon(Icons.login_rounded, size: 16),
                  label: const Text('Se connecter'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Avatar cliquable : accès au profil et déconnexion.
class _MenuCompte extends StatelessWidget {
  const _MenuCompte({required this.user, required this.onDeconnexion});

  final User user;
  final VoidCallback onDeconnexion;

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<String>(
      tooltip: 'Mon compte',
      position: PopupMenuPosition.under,
      onSelected: (choix) {
        switch (choix) {
          case 'profil':
            context.go(RoutePaths.profile);
          case 'deconnexion':
            onDeconnexion();
        }
      },
      itemBuilder: (context) => [
        PopupMenuItem(
          enabled: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(user.nomComplet, style: context.textTheme.titleMedium),
              Text(user.email, style: context.textTheme.labelSmall),
            ],
          ),
        ),
        const PopupMenuDivider(),
        const PopupMenuItem(
          value: 'profil',
          child: ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(Icons.person_outline_rounded),
            title: Text('Mon profil'),
          ),
        ),
        const PopupMenuItem(
          value: 'deconnexion',
          child: ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(Icons.logout_rounded),
            title: Text('Se déconnecter'),
          ),
        ),
      ],
      child: CircleAvatar(
        radius: 17,
        backgroundColor: AppColors.primary,
        child: Text(
          user.initiale,
          style: const TextStyle(color: AppColors.accent, fontWeight: FontWeight.w800),
        ),
      ),
    );
  }
}
