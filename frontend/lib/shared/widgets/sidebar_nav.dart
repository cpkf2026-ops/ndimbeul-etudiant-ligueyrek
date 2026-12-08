import 'package:flutter/material.dart';
import '../../app/theme/app_colors.dart';
import '../../core/constants/app_constants.dart';
import '../../features/auth/domain/entities/user.dart';
import 'app_logo_button.dart';
import 'bottom_nav_bar.dart';

/// Navigation complète du sidebar desktop/tablette — les onglets
/// principaux du bottom nav mobile, plus les modules fonctionnels
/// supplémentaires (Universités, Emploi & Stages, Actualités, Assistant IA)
/// qui n'ont pas leur place dans une barre du bas compacte mais méritent
/// un accès direct et persistant sur les formats plus larges. Chaque entrée
/// pointe vers sa propre branche de la [StatefulShellRoute] (voir
/// `app_router.dart`) — le sidebar reste donc visible et l'entrée active
/// correctement surlignée en naviguant vers ces modules.
const List<NavDestination> kSidebarNavDestinations = [
  NavDestination(
    icon: Icons.home_outlined,
    activeIcon: Icons.home_rounded,
    label: 'Accueil',
    branchIndex: 0,
  ),
  NavDestination(
    icon: Icons.explore_outlined,
    activeIcon: Icons.explore_rounded,
    // Libellé explicite : c'est ici que l'élève obtient ses recommandations.
    label: 'Orientation (recommandations)',
    branchIndex: 1,
  ),
  NavDestination(
    icon: Icons.school_outlined,
    activeIcon: Icons.school_rounded,
    label: 'Universités',
    branchIndex: 3,
  ),
  NavDestination(
    icon: Icons.work_outline_rounded,
    activeIcon: Icons.work_rounded,
    label: 'Emploi & Stages',
    branchIndex: 4,
  ),
  NavDestination(
    icon: Icons.article_outlined,
    activeIcon: Icons.article_rounded,
    label: 'Actualités',
    branchIndex: 5,
  ),
  NavDestination(
    icon: Icons.smart_toy_outlined,
    activeIcon: Icons.smart_toy_rounded,
    label: 'Assistant IA',
    branchIndex: 6,
  ),
  NavDestination(
    icon: Icons.person_outline_rounded,
    activeIcon: Icons.person_rounded,
    label: 'Profil',
    branchIndex: 2,
  ),
];

/// Entrées visibles pour [role] — même règle que [mainNavDestinationsFor]
/// (Orientation masquée pour les statuts qui n'en ont pas l'usage), plus
/// Emploi & Stages masqué pour les lycéens (`UserRole.voitEmplois`).
///
/// Visiteur non connecté ([invite]) : seul l'Accueil est accessible, le reste du menu
/// est masqué (connexion / inscription dans le header commun).
List<NavDestination> sidebarNavDestinationsFor(UserRole? role, {bool invite = false}) => [
      for (final dest in kSidebarNavDestinations)
        if (invite
            ? dest.branchIndex == 0
            : (dest.branchIndex != 1 || (role?.voitOrientation ?? true)) &&
                (dest.branchIndex != 4 || (role?.voitEmplois ?? true)))
          dest,
    ];

/// Sidebar web/desktop (>= 1024px) — logo, navigation verticale, bloc
/// profil utilisateur + déconnexion en bas, façon maquette Figma. Sur
/// tablette (600-1023px), passe en mode [compact] : rail étroit, icônes
/// seules avec tooltips — la version pleine largeur (260px) laisserait
/// trop peu de place au contenu à ces largeurs intermédiaires.
class SidebarNav extends StatelessWidget {
  const SidebarNav({
    super.key,
    required this.currentIndex,
    required this.onTap,
    required this.userName,
    required this.userSubtitle,
    required this.onLogout,
    this.compact = false,
    this.role,
    this.isGuest = false,
  });

  final int currentIndex;
  final ValueChanged<int> onTap;
  final String userName;
  final String userSubtitle;

  /// Déconnexion — ou, en mode visiteur ([isGuest]), ouverture de l'écran
  /// de connexion.
  final VoidCallback onLogout;
  final bool compact;
  final UserRole? role;
  final bool isGuest;

  @override
  Widget build(BuildContext context) {
    if (compact) {
      return _CompactSidebarNav(
        currentIndex: currentIndex,
        onTap: onTap,
        onLogout: onLogout,
        role: role,
        isGuest: isGuest,
      );
    }

    return Container(
      width: 260,
      color: AppColors.surface,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 28, 24, 24),
            child: Row(
              children: [
                const AppLogoButton(size: 36),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    AppConstants.appName,
                    style: Theme.of(context).textTheme.titleLarge,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          const SizedBox(height: 12),
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              itemCount: sidebarNavDestinationsFor(role, invite: isGuest).length,
              itemBuilder: (context, index) {
                final dest = sidebarNavDestinationsFor(role, invite: isGuest)[index];
                final selected = dest.branchIndex == currentIndex;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Material(
                    color: selected
                        ? AppColors.greenSoft
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(12),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () => onTap(dest.branchIndex),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                        child: Row(
                          children: [
                            Icon(
                              selected ? dest.activeIcon : dest.icon,
                              size: 20,
                              color: selected
                                  ? AppColors.primary
                                  : AppColors.textSecondary,
                            ),
                            const SizedBox(width: 12),
                            Flexible(child: Text(
                              dest.label,
                              softWrap: true,
                              style: Theme.of(context).textTheme.bodyLarge
                                  ?.copyWith(
                                    color: selected
                                        ? AppColors.primary
                                        : AppColors.textPrimary,
                                    fontWeight: selected
                                        ? FontWeight.w700
                                        : FontWeight.w500,
                                  )),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          const Divider(height: 1),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 18,
                  backgroundColor: AppColors.greenSoft,
                  child: Text(
                    userName.isNotEmpty ? userName[0].toUpperCase() : '?',
                    style: const TextStyle(
                      color: AppColors.primary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        userName,
                        style: Theme.of(context).textTheme.titleMedium,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      Text(
                        userSubtitle,
                        style: Theme.of(context).textTheme.labelSmall,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: isGuest ? 'Se connecter' : 'Déconnexion',
                  onPressed: onLogout,
                  icon: Icon(
                    isGuest ? Icons.login_rounded : Icons.logout_rounded,
                    color: isGuest ? AppColors.primary : AppColors.textSecondary,
                    size: 20,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Rail compact (tablette, 600-1023px) — logo, icônes seules avec tooltips,
/// avatar + déconnexion en bas. ~76px de large contre 260px en plein format.
class _CompactSidebarNav extends StatelessWidget {
  const _CompactSidebarNav({
    required this.currentIndex,
    required this.onTap,
    required this.onLogout,
    this.role,
    this.isGuest = false,
  });

  final int currentIndex;
  final ValueChanged<int> onTap;
  final VoidCallback onLogout;
  final UserRole? role;
  final bool isGuest;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 76,
      color: AppColors.surface,
      child: Column(
        children: [
          const SizedBox(height: 20),
          const AppLogoButton(size: 36),
          const SizedBox(height: 20),
          const Divider(height: 1),
          const SizedBox(height: 12),
          Expanded(
            child: ListView.builder(
              itemCount: sidebarNavDestinationsFor(role, invite: isGuest).length,
              itemBuilder: (context, index) {
                final dest = sidebarNavDestinationsFor(role, invite: isGuest)[index];
                final selected = dest.branchIndex == currentIndex;
                return Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 4,
                  ),
                  child: Tooltip(
                    message: dest.label,
                    child: Material(
                      color: selected
                          ? AppColors.greenSoft
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(12),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: () => onTap(dest.branchIndex),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          child: Icon(
                            selected ? dest.activeIcon : dest.icon,
                            size: 22,
                            color: selected
                                ? AppColors.primary
                                : AppColors.textSecondary,
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          const Divider(height: 1),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 14),
            child: Tooltip(
              message: isGuest ? 'Se connecter' : 'Déconnexion',
              child: IconButton(
                onPressed: onLogout,
                icon: Icon(
                  isGuest ? Icons.login_rounded : Icons.logout_rounded,
                  color: isGuest ? AppColors.primary : AppColors.textSecondary,
                  size: 20,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
