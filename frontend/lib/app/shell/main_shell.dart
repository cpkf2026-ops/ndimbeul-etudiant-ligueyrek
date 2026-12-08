import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../features/auth/presentation/providers/auth_provider.dart';
import '../../shared/extensions/context_extensions.dart';
import '../../shared/widgets/ai_floating_button.dart';
import '../../shared/widgets/bottom_nav_bar.dart';
import '../../shared/widgets/en_tete_app.dart';
import '../../shared/widgets/sidebar_nav.dart';
import '../../shared/widgets/welcome_snackbar.dart';
import '../router/route_paths.dart';
import '../theme/page_transitions.dart';

/// Shell principal — bascule bottom nav (mobile, 5 onglets max selon le statut) / sidebar
/// (tablette-desktop, 8 entrées) et héberge le bouton flottant assistant IA.
/// Les 8 branches (Accueil, Orientation, Écosystème, Profil, Universités,
/// Emploi & Stages, Actualités, Assistant IA) vivent toutes dans le même
/// [StatefulShellRoute.indexedStack] — seul le nombre d'entrées affichées
/// diffère selon la largeur d'écran (voir kMainNavDestinations vs
/// kSidebarNavDestinations dans shared/widgets).

/// Branche de l'Assistant IA (voir kSidebarNavDestinations).
const int _brancheAssistant = 6;

class MainShell extends ConsumerWidget {
  const MainShell({super.key, required this.navigationShell, this.chemin = ''});

  final StatefulNavigationShell navigationShell;

  /// Adresse affichée : une fiche université ouverte depuis l'Accueil reste techniquement
  /// dans la branche Accueil, mais le menu et le header doivent indiquer « Universités ».
  final String chemin;

  static const _rubriques = [
    (RoutePaths.universities, 3),
    (RoutePaths.jobs, 4),
    (RoutePaths.news, 5),
    (RoutePaths.chat, 6),
    (RoutePaths.orientation, 1),
    (RoutePaths.profile, 2),
    (RoutePaths.dashboard, 0),
  ];

  /// Rubrique du menu correspondant à [chemin] (sinon la branche courante).
  int get _rubriqueActive {
    for (final (prefixe, index) in _rubriques) {
      if (chemin == prefixe || chemin.startsWith('$prefixe/')) return index;
    }
    return navigationShell.currentIndex;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authProvider).valueOrNull;

    // Le flag est déjà vrai avant même le premier `build` de ce shell (posé
    // par `login()` puis consommé ici) — un `ref.listen` ne le verrait
    // jamais car la transition d'état a eu lieu pendant que LoginScreen,
    // pas MainShell, était monté. `consumeJustLoggedIn()` se réinitialise
    // tout seul, donc l'appeler à chaque `build` reste bien un coup unique.
    if (user != null && ref.read(authProvider.notifier).consumeJustLoggedIn()) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (context.mounted) showWelcomeSnackBar(context, user);
      });
    }

    void onTap(int index) => navigationShell.goBranch(
          index,
          initialLocation: index == navigationShell.currentIndex,
        );

    Future<void> deconnexion() async {
      if (user == null) {
        context.go(RoutePaths.login);
        return;
      }
      // Accueil d'abord : évite que la fenêtre "Connexion requise"
      // ne s'ouvre sur la page courante une fois déconnecté.
      context.go(RoutePaths.dashboard);
      await ref.read(authProvider.notifier).logout();
    }

    // Pas de bouton robot sur la page de l'Assistant (il cachait le bouton d'envoi), ni pour
    // un visiteur (l'assistant demande un compte).
    final rubrique = _rubriqueActive;
    final afficherBoutonIa = user != null && rubrique != _brancheAssistant;

    // Header commun + page : identique sur toutes les pages du shell.
    final contenu = Column(
      children: [
        EnTeteApp(
          currentIndex: rubrique,
          user: user,
          onDeconnexion: deconnexion,
        ),
        Expanded(
          // Le header gère déjà la barre d'état : les pages en dessous ne doivent pas
          // rajouter cette marge (sinon double espace en haut sur téléphone).
          child: MediaQuery.removePadding(
            context: context,
            removeTop: true,
            child: BranchSwitchAnimator(
              index: navigationShell.currentIndex,
              child: navigationShell,
            ),
          ),
        ),
      ],
    );

    if (context.isDesktop || context.isTablet) {
      return Scaffold(
        body: Row(
          children: [
            SidebarNav(
              currentIndex: rubrique,
              onTap: onTap,
              compact: context.isTablet,
              userName: user?.nomComplet ?? 'Invité',
              userSubtitle: user?.role?.label ?? 'Mode visiteur',
              role: user?.role,
              isGuest: user == null,
              onLogout: deconnexion,
            ),
            Expanded(child: contenu),
          ],
        ),
        // Pas de bouton robot sur la page de l'Assistant : il cachait le bouton d'envoi.
        floatingActionButton: afficherBoutonIa ? const AiFloatingButton() : null,
      );
    }

    return Scaffold(
      body: contenu,
      // Visiteur : une seule page accessible (Accueil) -> pas de barre d'onglets.
      bottomNavigationBar: user == null
          ? null
          : BottomNavBar(
              currentIndex: rubrique,
              onTap: onTap,
              role: user.role,
            ),
      floatingActionButton: afficherBoutonIa ? const AiFloatingButton() : null,
    );
  }
}
