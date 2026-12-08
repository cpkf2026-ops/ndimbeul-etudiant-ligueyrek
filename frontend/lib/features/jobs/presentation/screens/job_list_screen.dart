import 'package:flutter/material.dart';
import '../../../admin/presentation/widgets/bouton_ajout_admin.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../app/router/route_paths.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../shared/constants/app_images.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/error/failures.dart';
import '../../../../shared/extensions/context_extensions.dart';
import '../../../../shared/widgets/barre_pagination.dart';
import '../../../../shared/widgets/content_max_width.dart';
import '../../../../shared/widgets/empty_state.dart';
import '../../../../shared/widgets/filtres.dart';
import '../../../../shared/widgets/gradient_page_header.dart';
import '../../../../shared/widgets/region_dropdown_chip.dart';
import '../../../../shared/widgets/responsive_grid.dart';
import '../../../../shared/widgets/section_reveal.dart';
import '../../../../shared/widgets/skeleton_loader.dart';
import '../../domain/entities/offre_emploi.dart';
import '../providers/job_provider.dart';
import '../widgets/job_card.dart';
import '../../../../shared/widgets/bouton_actualiser.dart';
import '../../../../shared/widgets/bouton_retour.dart';
import '../widgets/job_type_style.dart';

/// Hauteur commune de toutes les cartes d'offre de la grille.
const double _hauteurCarte = 196;

/// Filtre « date de publication » : valeur (jours) -> libellé.
const Map<String, String> _periodes = {
  '1': 'Dernières 24 h',
  '7': '7 derniers jours',
  '30': '30 derniers jours',
};

class JobListScreen extends ConsumerStatefulWidget {
  const JobListScreen({super.key});

  @override
  ConsumerState<JobListScreen> createState() => _JobListScreenState();
}

class _JobListScreenState extends ConsumerState<JobListScreen> {
  final _scrollController = ScrollController();
  final _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _searchController.text = ref.read(jobFiltersProvider).q ?? '';
  }

  @override
  void dispose() {
    _scrollController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  String? _failureMessage(Object error) =>
      error is Failure ? error.message : 'Une erreur est survenue.';

  void _setFilters(JobFilters filters) => ref.read(jobFiltersProvider.notifier).state = filters;

  /// Copie des filtres actuels avec un champ changé (null autorisé pour retirer un filtre).
  JobFilters _avec(
    JobFilters f, {
    Object? q = _inchange,
    Object? region = _inchange,
    Object? type = _inchange,
    Object? publieDepuis = _inchange,
  }) =>
      JobFilters(
        q: identical(q, _inchange) ? f.q : q as String?,
        region: identical(region, _inchange) ? f.region : region as String?,
        type: identical(type, _inchange) ? f.type : type as JobType?,
        publieDepuis:
            identical(publieDepuis, _inchange) ? f.publieDepuis : publieDepuis as int?,
      );

  void _resetFilters() {
    _searchController.clear();
    _setFilters(const JobFilters());
  }

  void _allerALaPage(int page) {
    ref.read(jobListProvider.notifier).allerALaPage(page);
    if (_scrollController.hasClients) {
      _scrollController.animateTo(0,
          duration: const Duration(milliseconds: 300), curve: Curves.easeOut);
    }
  }

  @override
  Widget build(BuildContext context) {
    final jobsAsync = ref.watch(jobListProvider);
    // Nouveautés arrivées toutes seules (veille IA) : petit message, sans recharger la page.
    ref.listen<int>(nouvellesOffresProvider, (avant, apres) {
      final n = apres - (avant ?? 0);
      if (n > 0 && mounted) {
        context.showSnack(n == 1 ? '1 nouvelle offre' : '$n nouvelles offres');
      }
    });
    final filters = ref.watch(jobFiltersProvider);
    final hasFilters = filters.actifs;
    final horizontal = context.pageHorizontalPadding;

    return Scaffold(
      // Visible seulement pour les administrateurs (ajout assisté par l'IA).
      floatingActionButton: const BoutonAjoutAdmin(libelle: 'Ajouter une offre', route: RoutePaths.adminAjoutOffre),
      backgroundColor: AppColors.background,
      body: RefreshIndicator(
        color: AppColors.primary,
        onRefresh: () => ref.read(jobListProvider.notifier).refresh(),
        child: CustomScrollView(
          controller: _scrollController,
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverToBoxAdapter(
              child: SectionReveal(
                child: GradientPageHeader(
                  leading: HeaderIconButton(
                    icon: Icons.arrow_back_rounded,
                    tooltip: 'Retour',
                    onTap: () => retourPage(context),
                  ),
                  imageFond: AppImages.dashboardHero,
                  eyebrow: 'Carrière',
                  straightTitle: 'Emplois, stages',
                  accentTitle: '& bourses',
                  subtitle: 'Offres collectées automatiquement sur des sites d\'emploi et des sources '
                      'officielles, avec le lien vers l\'annonce d\'origine.',
                  actions: [
                    HeaderIconButton(
                      icon: Icons.refresh_rounded,
                      tooltip: 'Actualiser la page',
                      onTap: () => actualiserPage(context, () => ref.invalidate(jobListProvider)),
                    ),
                    HeaderIconButton(
                      icon: Icons.bookmark_rounded,
                      tooltip: 'Offres suivies',
                      onTap: () => context.push(RoutePaths.jobsFavorites),
                    ),
                  ],
                  bottom: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 760),
                    child: ChampRechercheFiltre(
                      controller: _searchController,
                      hint: 'Poste, entreprise, domaine…',
                      onSubmitted: (value) => _setFilters(
                        _avec(filters, q: value.trim().isEmpty ? null : value.trim()),
                      ),
                      onClear: () {
                        _searchController.clear();
                        _setFilters(_avec(filters, q: null));
                      },
                      actions: [
                        RegionDropdownChip(
                          selected: filters.region,
                          onSelected: (region) => _setFilters(_avec(filters, region: region)),
                        ),
                        if (!context.isMobile)
                          RegionDropdownChip(
                            selected: filters.publieDepuis?.toString(),
                            regions: _periodes.keys.toList(),
                            labelOf: (v) => _periodes[v] ?? v,
                            allLabel: 'Toutes les dates',
                            placeholder: 'Date',
                            tooltip: 'Date de publication',
                            icon: Icons.event_rounded,
                            onSelected: (v) => _setFilters(
                              _avec(filters, publieDepuis: v == null ? null : int.parse(v)),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: ContentMaxWidth(
                child: SectionReveal(
                  delay: const Duration(milliseconds: 80),
                  child: RangeePastilles(
                    padding: EdgeInsets.fromLTRB(horizontal, 12, horizontal, 0),
                    children: [
                      PastilleFiltre(
                        label: 'Toutes',
                        icon: Icons.apps_rounded,
                        selected: filters.type == null,
                        onTap: () => _setFilters(_avec(filters, type: null)),
                      ),
                      for (final type in JobType.values)
                        PastilleFiltre(
                          label: type.label,
                          icon: type.icon,
                          color: type.color,
                          selected: filters.type == type,
                          onTap: () => _setFilters(
                            _avec(filters, type: filters.type == type ? null : type),
                          ),
                        ),
                      // Téléphone : la date de publication est ici (la barre de recherche est étroite).
                      if (context.isMobile)
                        RegionDropdownChip(
                          selected: filters.publieDepuis?.toString(),
                          regions: _periodes.keys.toList(),
                          labelOf: (v) => _periodes[v] ?? v,
                          allLabel: 'Toutes les dates',
                          placeholder: 'Date',
                          tooltip: 'Date de publication',
                          icon: Icons.event_rounded,
                          onSelected: (v) => _setFilters(
                            _avec(filters, publieDepuis: v == null ? null : int.parse(v)),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: ContentMaxWidth(
                child: Padding(
                  padding: EdgeInsets.fromLTRB(horizontal, 10, horizontal, 12),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text.rich(
                          TextSpan(
                            style: context.textTheme.bodyMedium,
                            children: [
                              TextSpan(
                                text: '${jobsAsync.valueOrNull?.total ?? '—'} ',
                                style: context.textTheme.titleMedium,
                              ),
                              const TextSpan(text: 'opportunités disponibles'),
                            ],
                          ),
                        ),
                      ),
                      if (hasFilters)
                        TextButton.icon(
                          onPressed: _resetFilters,
                          style: TextButton.styleFrom(
                            foregroundColor: AppColors.error,
                            visualDensity: VisualDensity.compact,
                          ),
                          icon: const Icon(Icons.filter_alt_off_rounded, size: 16),
                          label: const Text('Réinitialiser'),
                        ),
                    ],
                  ),
                ),
              ),
            ),
            if (filters.region != null || filters.q != null || filters.publieDepuis != null)
              SliverToBoxAdapter(
                child: ContentMaxWidth(
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(horizontal, 0, horizontal, 12),
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        if (filters.q != null)
                          PuceFiltreActif(
                            icon: Icons.search_rounded,
                            label: '« ${filters.q} »',
                            onRemove: () {
                              _searchController.clear();
                              _setFilters(_avec(filters, q: null));
                            },
                          ),
                        if (filters.region != null)
                          PuceFiltreActif(
                            icon: Icons.place_rounded,
                            label: filters.region!,
                            onRemove: () => _setFilters(_avec(filters, region: null)),
                          ),
                        if (filters.publieDepuis != null)
                          PuceFiltreActif(
                            icon: Icons.event_rounded,
                            label: _periodes['${filters.publieDepuis}'] ??
                                'Depuis ${filters.publieDepuis} j',
                            onRemove: () => _setFilters(_avec(filters, publieDepuis: null)),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            jobsAsync.when(
              skipLoadingOnReload: false,
              skipLoadingOnRefresh: false,
              loading: () => SliverToBoxAdapter(
                child: ContentMaxWidth(
                  child: Padding(
                    padding: EdgeInsets.symmetric(horizontal: horizontal),
                    child: ResponsiveGrid(
                      desktopColumns: 2,
                      spacing: 14,
                      runSpacing: 14,
                      children: List.generate(4, (_) => const _JobCardSkeleton()),
                    ),
                  ),
                ),
              ),
              error: (error, _) => SliverFillRemaining(
                hasScrollBody: false,
                child: EmptyState(
                  icon: Icons.cloud_off_rounded,
                  title: 'Impossible de charger les offres',
                  message: _failureMessage(error),
                  actionLabel: 'Réessayer',
                  onAction: () => ref.read(jobListProvider.notifier).refresh(),
                ),
              ),
              data: (page) {
                if (page.items.isEmpty) {
                  return SliverFillRemaining(
                    hasScrollBody: false,
                    child: EmptyState(
                      icon: Icons.work_off_outlined,
                      title: 'Aucune offre trouvée',
                      message: 'Essayez d\'élargir votre recherche ou revenez plus tard.',
                      actionLabel: hasFilters ? 'Effacer les filtres' : null,
                      onAction: hasFilters ? _resetFilters : null,
                    ),
                  );
                }

                Widget cardFor(OffreEmploi job) => JobCard(
                      job: job,
                      hauteurFixe: _hauteurCarte,
                      onTap: () => context.push(RoutePaths.jobDetailPath(job.id)),
                      onFavoriteTap: () async {
                        final failure =
                            await ref.read(jobListProvider.notifier).toggleFavorite(job);
                        if (failure != null && context.mounted) {
                          context.showSnack(failure.message, isError: true);
                        }
                      },
                    );

                return SliverToBoxAdapter(
                  child: ContentMaxWidth(
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(horizontal, 0, horizontal, 110),
                      child: Column(
                        children: [
                          ResponsiveGrid(
                            desktopColumns: 2,
                            spacing: 14,
                            runSpacing: 14,
                            children: [
                              for (var i = 0; i < page.items.length; i++)
                                SectionReveal(
                                  delay: Duration(milliseconds: 40 * (i % 8)),
                                  child: cardFor(page.items[i]),
                                ),
                            ],
                          ),
                          const SizedBox(height: AppSpacing.lg),
                          BarrePagination(
                            pageCourante: page.currentPage,
                            dernierePage: page.lastPage,
                            total: page.total,
                            chargement: jobsAsync.isLoading,
                            onPage: _allerALaPage,
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

/// Marqueur « champ non modifié » pour [_JobListScreenState._avec].
const Object _inchange = Object();

class _JobCardSkeleton extends StatelessWidget {
  const _JobCardSkeleton();

  @override
  Widget build(BuildContext context) {
    return Container(
      height: _hauteurCarte,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.border),
      ),
      child: const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              SkeletonLoader(width: 48, height: 48, borderRadius: 14),
              SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SkeletonLoader(height: 14, width: 200),
                    SizedBox(height: 8),
                    SkeletonLoader(height: 12, width: 120),
                  ],
                ),
              ),
            ],
          ),
          SizedBox(height: 16),
          Row(
            children: [
              SkeletonLoader(height: 22, width: 70),
              SizedBox(width: 6),
              SkeletonLoader(height: 22, width: 90),
            ],
          ),
          SizedBox(height: 16),
          SkeletonLoader(height: 24, width: 110, borderRadius: 100),
        ],
      ),
    );
  }
}
