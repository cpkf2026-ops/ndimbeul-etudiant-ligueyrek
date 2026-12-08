import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/di/core_providers.dart';
import '../../../../core/error/failures.dart';
import '../../../../core/usecases/usecase.dart';
import '../../data/datasources/job_remote_datasource.dart';
import '../../data/datasources/mock_job_remote_datasource.dart';
import '../../data/repositories/job_repository_impl.dart';
import '../../domain/entities/job_page.dart';
import '../../domain/entities/offre_emploi.dart';
import '../../domain/repositories/job_repository.dart';
import '../../domain/usecases/favorite_job.dart';
import '../../domain/usecases/get_job_detail.dart';
import '../../domain/usecases/get_job_favorites.dart';
import '../../domain/usecases/get_jobs.dart';
import '../../domain/usecases/job_id_params.dart';
import '../../domain/usecases/unfavorite_job.dart';

final jobRemoteDataSourceProvider = Provider<JobRemoteDataSource>((ref) {
  // Offres réelles (veille IA toutes les 2 h) même en mode démo — voir kUseMockJobs.
  if (ref.watch(useMockProvider) && kUseMockJobs) return MockJobRemoteDataSource();
  return JobRemoteDataSourceImpl(dio: ref.watch(dioProvider));
});

final jobRepositoryProvider = Provider<JobRepository>((ref) {
  return JobRepositoryImpl(
    remoteDataSource: ref.watch(jobRemoteDataSourceProvider),
    networkInfo: ref.watch(networkInfoProvider),
  );
});

final getJobsUseCaseProvider = Provider((ref) => GetJobs(ref.watch(jobRepositoryProvider)));
final getJobDetailUseCaseProvider =
    Provider((ref) => GetJobDetail(ref.watch(jobRepositoryProvider)));
final getJobFavoritesUseCaseProvider =
    Provider((ref) => GetJobFavorites(ref.watch(jobRepositoryProvider)));
final favoriteJobUseCaseProvider =
    Provider((ref) => FavoriteJob(ref.watch(jobRepositoryProvider)));
final unfavoriteJobUseCaseProvider =
    Provider((ref) => UnfavoriteJob(ref.watch(jobRepositoryProvider)));

/// Filtres actifs de la liste d'offres — modifiés par les widgets de filtre.
/// (Pas de copyWith : un champ doit pouvoir revenir à null, on reconstruit l'objet.)
class JobFilters {
  const JobFilters({this.q, this.region, this.type, this.publieDepuis});

  /// Recherche libre : poste, entreprise, domaine…
  final String? q;
  final String? region;
  final JobType? type;

  /// Offres publiées depuis N jours (null = toutes les dates).
  final int? publieDepuis;

  bool get actifs => q != null || region != null || type != null || publieDepuis != null;
}

final jobFiltersProvider = StateProvider<JobFilters>((ref) => const JobFilters());

/// Offres par page (2 colonnes × 6 sur ordinateur).
const int kOffresParPage = 12;

/// Nombre total d'offres arrivées toutes seules depuis l'ouverture de l'app :
/// l'écran l'écoute pour afficher « 3 nouvelles offres ».
final nouvellesOffresProvider = StateProvider<int>((ref) => 0);

/// Liste d'offres PAGINÉE côté serveur (une page à la fois), réagit aux filtres actifs :
/// un changement de filtre relance le build, donc revient à la page 1.
class JobListNotifier extends AsyncNotifier<JobPage> {
  @override
  Future<JobPage> build() async {
    // Vérification automatique des nouveautés (voir kRafraichissementFils), annulée
    // si le provider est détruit ou reconstruit (changement de filtre).
    final minuteur = Timer.periodic(kRafraichissementFils, (_) => _verifierNouveautes());
    ref.onDispose(minuteur.cancel);
    final filters = ref.watch(jobFiltersProvider);
    return _charger(filters, 1);
  }

  Future<JobPage> _charger(JobFilters filters, int page) async {
    final result = await ref.read(getJobsUseCaseProvider).call(
          GetJobsParams(
            q: filters.q,
            region: filters.region,
            type: filters.type,
            publieDepuis: filters.publieDepuis,
            page: page,
            perPage: kOffresParPage,
          ),
        );
    return result.fold((failure) => throw failure, (page) => page);
  }

  /// Sur la page 1 seulement : relit la page en silence et signale les offres inconnues.
  Future<void> _verifierNouveautes() async {
    final actuelle = state.valueOrNull;
    if (actuelle == null || state.isLoading || actuelle.currentPage != 1) return;
    try {
      final page = await _charger(ref.read(jobFiltersProvider), 1);
      final apres = state.valueOrNull;
      if (apres == null || !identical(apres, actuelle)) return; // liste changée entre-temps
      final connus = actuelle.items.map((j) => j.id).toSet();
      final nouveaux = page.items.where((j) => !connus.contains(j.id)).length;
      if (nouveaux == 0) return;
      state = AsyncValue.data(page);
      ref.read(nouvellesOffresProvider.notifier).state += nouveaux;
    } catch (_) {
      // Vérification silencieuse : une erreur réseau ne doit pas casser la liste affichée.
    }
  }

  /// Affiche la page [page] (pagination par numéros).
  Future<void> allerALaPage(int page) async {
    final actuelle = state.valueOrNull;
    if (actuelle == null || page < 1 || page > actuelle.lastPage || page == actuelle.currentPage) {
      return;
    }
    state = const AsyncValue<JobPage>.loading().copyWithPrevious(state);
    state = await AsyncValue.guard(() => _charger(ref.read(jobFiltersProvider), page));
  }

  Future<void> refresh() async {
    ref.invalidateSelf();
    await future;
  }

  Future<Failure?> toggleFavorite(OffreEmploi job) async {
    final current = state.valueOrNull;
    if (current == null) return null;
    final updated = current.items
        .map((j) => j.id == job.id ? j.copyWith(estFavori: !j.estFavori) : j)
        .toList();
    state = AsyncValue.data(current.copyWith(items: updated));

    final result = job.estFavori
        ? await ref.read(unfavoriteJobUseCaseProvider).call(JobIdParams(job.id))
        : await ref.read(favoriteJobUseCaseProvider).call(JobIdParams(job.id));

    return result.fold((failure) {
      // rollback optimiste en cas d'échec réseau
      state = AsyncValue.data(current);
      return failure;
    }, (_) => null);
  }
}

final jobListProvider = AsyncNotifierProvider<JobListNotifier, JobPage>(JobListNotifier.new);

final jobDetailProvider =
    FutureProvider.family<OffreEmploi, String>((ref, id) async {
  final result = await ref.read(getJobDetailUseCaseProvider).call(JobIdParams(id));
  return result.fold((failure) => throw failure, (job) => job);
});

class JobFavoritesNotifier extends AsyncNotifier<List<OffreEmploi>> {
  @override
  Future<List<OffreEmploi>> build() async {
    final result = await ref.read(getJobFavoritesUseCaseProvider).call(const NoParams());
    return result.fold((failure) => throw failure, (jobs) => jobs);
  }

  Future<void> remove(String id) async {
    final current = state.valueOrNull ?? [];
    state = AsyncValue.data(current.where((j) => j.id != id).toList());
    final result = await ref.read(unfavoriteJobUseCaseProvider).call(JobIdParams(id));
    result.fold((failure) => ref.invalidateSelf(), (_) => null);
  }
}

final jobFavoritesProvider =
    AsyncNotifierProvider<JobFavoritesNotifier, List<OffreEmploi>>(
  JobFavoritesNotifier.new,
);
