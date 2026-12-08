import '../../../../shared/constants/app_images.dart';

/// Données d'aperçu pour l'Accueil — remplacées par les providers réels
/// des features `universities` / `news` / `jobs` une fois ces modules
/// branchés (voir §11 : le dashboard consomme leurs Repository/UseCase).
class DashboardActuality {
  const DashboardActuality({
    required this.title,
    required this.category,
    required this.imageUrl,
    this.sourceUrl,
  });

  final String title;
  final String category;
  final String imageUrl;
  /// Lien de l'article d'origine (null pour l'aperçu de démo).
  final String? sourceUrl;
}

class DashboardUniversity {
  const DashboardUniversity({
    required this.id,
    required this.nom,
    required this.sousTitre,
    required this.imageUrl,
    required this.recherche,
  });

  final String id;
  final String nom;
  final String sousTitre;
  final String imageUrl;

  /// Nom réel en base : un clic ouvre la liste des universités filtrée sur ce nom.
  /// (Les anciens identifiants « univ_ucad »… n'existent pas dans l'API réelle -> 404,
  /// et les nombres de formations affichés étaient inventés : retirés.)
  final String recherche;
}

final List<DashboardActuality> kMockActualites = [
  DashboardActuality(
    title: 'Ouverture des inscriptions CAMPUSEN 2026',
    category: 'Inscriptions',
    imageUrl: AppImages.etudiantsGroupe,
  ),
  DashboardActuality(
    title: 'Nouvelles bourses d\'excellence ISEP disponibles',
    category: 'Bourses',
    imageUrl: AppImages.bibliotheque,
  ),
  DashboardActuality(
    title: 'Journée portes ouvertes UCAD — 20 septembre',
    category: 'Événement',
    imageUrl: AppImages.amphi,
  ),
];

// Photos réelles et spécifiques à chaque établissement (voir
// CREDITS_IMAGES.md) — plus aucune photo générique dupliquée entre
// plusieurs universités sur cette section. ISEP Thiès n'a aucune photo de
// bâtiment exploitable trouvée (aucune page Wikipédia/Commons dédiée) ;
// repli sur une photo réelle mais spécifique tout de même — des étudiants
// en atelier, tirée du site officiel isep-thies.sn — plutôt qu'une photo
// générique sans rapport (bibliothèque déjà utilisée ailleurs).
final List<DashboardUniversity> kMockUniversities = [
  DashboardUniversity(
    id: 'univ_ucad',
    nom: 'UCAD',
    sousTitre: 'Cheikh Anta Diop University',
    imageUrl: AppImages.campusUcadReal,
    recherche: 'Cheikh Anta Diop',
  ),
  DashboardUniversity(
    id: 'univ_isep_thies',
    nom: 'ISEP Thiès',
    sousTitre: 'Institut Supérieur',
    imageUrl: AppImages.isepThiesAtelier,
    recherche: 'ISEP-Thiès',
  ),
  DashboardUniversity(
    id: 'univ_esp',
    nom: 'ESP',
    sousTitre: 'École Sup. Polytechnique',
    imageUrl: AppImages.campusEspReal,
    recherche: 'Polytechnique de Dakar',
  ),
  DashboardUniversity(
    id: 'univ_ugb',
    nom: 'UGB',
    sousTitre: 'Gaston Berger',
    imageUrl: AppImages.campusUgbReal,
    recherche: 'Gaston Berger',
  ),
  DashboardUniversity(
    id: 'univ_uam',
    nom: 'UAM',
    sousTitre: 'Amadou Mahtar Mbow',
    imageUrl: AppImages.etudiantsDakar,
    recherche: 'Amadou Mahtar Mbow',
  ),
];

// -----------------------------------------------------------------------------
// Contenus de démonstration supplémentaires de l'Accueil — à remplacer par
// les données réelles du backend (calendrier, statistiques, avis).
// -----------------------------------------------------------------------------

/// Chiffre clé de la plateforme (bandeau animé sous le hero).
class DashboardKeyFigure {
  const DashboardKeyFigure({
    required this.value,
    required this.suffix,
    required this.label,
  });
  final int value;
  final String suffix;
  final String label;
}

const List<DashboardKeyFigure> kKeyFigures = [
  DashboardKeyFigure(value: 50, suffix: '+', label: 'Établissements'),
  DashboardKeyFigure(value: 1200, suffix: '+', label: 'Formations'),
  DashboardKeyFigure(value: 14, suffix: '', label: 'Régions couvertes'),
  DashboardKeyFigure(value: 0, suffix: '', label: 'Offres en cours'),
];

