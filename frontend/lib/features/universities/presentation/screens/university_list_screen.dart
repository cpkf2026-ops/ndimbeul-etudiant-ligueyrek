import 'package:flutter/material.dart';
import '../../../admin/presentation/widgets/bouton_ajout_admin.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../app/router/route_paths.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/error/failures.dart';
import '../../../../shared/constants/app_images.dart';
import '../../../../shared/extensions/context_extensions.dart';
import '../../../../shared/widgets/barre_pagination.dart';
import '../../../../shared/widgets/content_max_width.dart';
import '../../../../shared/widgets/empty_state.dart';
import '../../../../shared/widgets/entity_card.dart';
import '../../../../shared/widgets/filtres.dart';
import '../../../../shared/widgets/gradient_page_header.dart';
import '../../../../shared/widgets/region_dropdown_chip.dart';
import '../../../../shared/widgets/section_reveal.dart';
import '../../../../shared/widgets/skeleton_loader.dart';
import '../../domain/entities/universite.dart';
import '../ouvrir_universite.dart';
import '../../../../shared/widgets/bouton_actualiser.dart';
import '../../../../shared/widgets/bouton_retour.dart';
import '../providers/university_provider.dart';

/// Liste des établissements — mêmes header, filtres et pagination que Emplois & stages.
/// Filtrage (nom, région, public/privé) et pagination faits par le serveur.
class UniversityListScreen extends ConsumerStatefulWidget {
  const UniversityListScreen({super.key});

  @override
  ConsumerState<UniversityListScreen> createState() => _UniversityListScreenState();
}

class _UniversityListScreenState extends ConsumerState<UniversityListScreen> {
  final _scrollController = ScrollController();
  final _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _searchController.text = ref.read(universityFiltersProvider).q ?? '';
  }

  @override
  void dispose() {
    _scrollController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  /// `UniversityFilters.copyWith` ne sait pas remettre un champ à null : on reconstruit.
  void _setFilters({required String? q, required String? region, required EtablissementType? type}) {
    ref.read(universityFiltersProvider.notifier).state =
        UniversityFilters(q: q, region: region, type: type);
  }

  void _resetFilters() {
    _searchController.clear();
    _setFilters(q: null, region: null, type: null);
  }

  void _allerALaPage(int page) {
    ref.read(universityListProvider.notifier).allerALaPage(page);
    if (_scrollController.hasClients) {
      _scrollController.animateTo(0,
          duration: const Duration(milliseconds: 300), curve: Curves.easeOut);
    }
  }

  @override
  Widget build(BuildContext context) {
    final universitiesAsync = ref.watch(universityListProvider);
    final filters = ref.watch(universityFiltersProvider);
    final selection = ref.watch(universityCompareSelectionProvider);
    final hasFilters = filters.q != null || filters.region != null || filters.type != null;
    final horizontal = context.pageHorizontalPadding;

    return Scaffold(
      // Visible seulement pour les administrateurs (ajout assisté par l'IA).
      floatingActionButton: const BoutonAjoutAdmin(
          libelle: 'Ajouter un établissement', route: RoutePaths.adminAjoutEtablissement),
      backgroundColor: AppColors.background,
      body: RefreshIndicator(
        color: AppColors.primary,
        onRefresh: () => ref.read(universityListProvider.notifier).refresh(),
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
                  eyebrow: 'Établissements',
                  straightTitle: 'Universités',
                  accentTitle: '& écoles',
                  subtitle: 'Universités, instituts et écoles du Sénégal, publics et privés.',
                  actions: [
                    HeaderIconButton(
                      icon: Icons.refresh_rounded,
                      tooltip: 'Actualiser la page',
                      onTap: () => actualiserPage(
                          context, () => ref.invalidate(universityListProvider)),
                    ),
                    HeaderIconButton(
                      icon: Icons.compare_arrows_rounded,
                      tooltip: selection.isEmpty
                          ? 'Comparer : cochez 2 à 4 établissements'
                          : 'Comparer (${selection.length})',
                      onTap: () => context.push(RoutePaths.universitiesCompare),
                    ),
                  ],
                  bottom: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 760),
                    child: ChampRechercheFiltre(
                      controller: _searchController,
                      // Recherche par NOM seulement : la région a son propre filtre.
                      hint: 'Nom de l\'établissement…',
                      onSubmitted: (value) => _setFilters(
                        q: value.trim().isEmpty ? null : value.trim(),
                        region: filters.region,
                        type: filters.type,
                      ),
                      onClear: () {
                        _searchController.clear();
                        _setFilters(q: null, region: filters.region, type: filters.type);
                      },
                      actions: [
                        RegionDropdownChip(
                          selected: filters.region,
                          onSelected: (region) =>
                              _setFilters(q: filters.q, region: region, type: filters.type),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: ContentMaxWidth(
                child: RangeePastilles(
                  padding: EdgeInsets.fromLTRB(horizontal, 12, horizontal, 0),
                  children: [
                    PastilleFiltre(
                      label: 'Tous',
                      icon: Icons.apps_rounded,
                      selected: filters.type == null,
                      onTap: () => _setFilters(q: filters.q, region: filters.region, type: null),
                    ),
                    for (final type in EtablissementType.values)
                      PastilleFiltre(
                        label: type.label,
                        icon: type == EtablissementType.public
                            ? Icons.account_balance_rounded
                            : Icons.business_rounded,
                        selected: filters.type == type,
                        onTap: () => _setFilters(
                          q: filters.q,
                          region: filters.region,
                          type: filters.type == type ? null : type,
                        ),
                      ),
                  ],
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
                                text: '${universitiesAsync.valueOrNull?.total ?? '—'} ',
                                style: context.textTheme.titleMedium,
                              ),
                              const TextSpan(text: 'établissements'),
                            ],
                          ),
                        ),
                      ),
                      if (selection.isNotEmpty)
                        TextButton.icon(
                          onPressed: () => context.push(RoutePaths.universitiesCompare),
                          icon: const Icon(Icons.compare_arrows_rounded, size: 16),
                          label: Text('Comparer (${selection.length})'),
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
            if (filters.q != null || filters.region != null)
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
                              _setFilters(q: null, region: filters.region, type: filters.type);
                            },
                          ),
                        if (filters.region != null)
                          PuceFiltreActif(
                            icon: Icons.place_rounded,
                            label: filters.region!,
                            onRemove: () =>
                                _setFilters(q: filters.q, region: null, type: filters.type),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            universitiesAsync.when(
              skipLoadingOnReload: false,
              skipLoadingOnRefresh: false,
              loading: () => SliverPadding(
                padding: EdgeInsets.symmetric(horizontal: horizontal),
                sliver: const SliverToBoxAdapter(
                  child: ContentMaxWidth(child: SkeletonCard(height: 180)),
                ),
              ),
              error: (error, _) => SliverFillRemaining(
                hasScrollBody: false,
                child: EmptyState(
                  icon: Icons.error_outline_rounded,
                  title: 'Impossible de charger les universités',
                  message: error is Failure ? error.message : null,
                  actionLabel: 'Réessayer',
                  onAction: () => ref.read(universityListProvider.notifier).refresh(),
                ),
              ),
              data: (page) => page.items.isEmpty
                  ? SliverFillRemaining(
                      hasScrollBody: false,
                      child: EmptyState(
                        icon: Icons.school_outlined,
                        title: 'Aucun établissement trouvé',
                        message: 'Modifiez vos critères de recherche.',
                        actionLabel: hasFilters ? 'Effacer les filtres' : null,
                        onAction: hasFilters ? _resetFilters : null,
                      ),
                    )
                  : SliverToBoxAdapter(
                      child: ContentMaxWidth(
                        child: Padding(
                          padding: EdgeInsets.fromLTRB(horizontal, 0, horizontal, 110),
                          child: Column(
                            children: [
                              GridView.builder(
                                shrinkWrap: true,
                                physics: const NeverScrollableScrollPhysics(),
                                gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
                                  maxCrossAxisExtent: context.isMobile ? 220 : 260,
                                  mainAxisSpacing: 14,
                                  crossAxisSpacing: 14,
                                  childAspectRatio: 0.82,
                                ),
                                itemCount: page.items.length,
                                itemBuilder: (context, i) {
                                  final u = page.items[i];
                                  final isSelected = selection.contains(u.id);
                                  return EntityCard(
                                    imageUrl: u.imageUrl ?? '',
                                    title: u.nom,
                                    subtitle: u.localisation,
                                    // Statut non vérifié -> pas de pastille (jamais de statut deviné).
                                    badge: u.type?.label,
                                    width: double.infinity,
                                    height: double.infinity,
                                    trailingText: isSelected ? '✓ Sélection' : null,
                                    // Site officiel directement si connu, sinon la fiche.
                                    onTap: () => ouvrirUniversite(
                                      context,
                                      id: u.id,
                                      siteWebOfficiel: u.siteWebOfficiel,
                                    ),
                                    onFavoriteTap: () {
                                      final notifier =
                                          ref.read(universityCompareSelectionProvider.notifier);
                                      if (isSelected) {
                                        notifier.state =
                                            selection.where((id) => id != u.id).toList();
                                      } else if (selection.length < 4) {
                                        notifier.state = [...selection, u.id];
                                      } else {
                                        context.showSnack('Maximum 4 universités à comparer');
                                      }
                                    },
                                    isFavorite: isSelected,
                                  );
                                },
                              ),
                              const SizedBox(height: AppSpacing.lg),
                              BarrePagination(
                                pageCourante: page.currentPage,
                                dernierePage: page.lastPage,
                                total: page.total,
                                chargement: universitiesAsync.isLoading,
                                onPage: _allerALaPage,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
