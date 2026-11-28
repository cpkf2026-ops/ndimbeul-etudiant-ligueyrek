import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/di/core_providers.dart';
import '../../../../core/usecases/usecase.dart';
import '../../data/datasources/mock_news_remote_datasource.dart';
import '../../data/datasources/mock_notification_remote_datasource.dart';
import '../../data/datasources/news_remote_datasource.dart';
import '../../data/datasources/notification_remote_datasource.dart';
import '../../data/repositories/news_repository_impl.dart';
import '../../data/repositories/notification_repository_impl.dart';
import '../../domain/entities/actualite.dart';
import '../../domain/entities/app_notification.dart';
import '../../domain/repositories/news_repository.dart';
import '../../domain/repositories/notification_repository.dart';
import '../../domain/usecases/get_actualites.dart';
import '../../domain/usecases/get_notifications.dart';
import '../../domain/usecases/mark_all_notifications_read.dart';
import '../../domain/usecases/mark_notification_read.dart';

final newsRemoteDataSourceProvider = Provider<NewsRemoteDataSource>((ref) {
  // Fil réel (veille IA toutes les 2 h) même en mode démo — voir kUseMockNews.
  if (ref.watch(useMockProvider) && kUseMockNews) return MockNewsRemoteDataSource();
  return NewsRemoteDataSourceImpl(dio: ref.watch(dioProvider));
});

final newsRepositoryProvider = Provider<NewsRepository>((ref) {
  return NewsRepositoryImpl(
    remoteDataSource: ref.watch(newsRemoteDataSourceProvider),
    networkInfo: ref.watch(networkInfoProvider),
  );
});

final getActualitesUseCaseProvider =
    Provider((ref) => GetActualites(ref.watch(newsRepositoryProvider)));

final newsCategoryFilterProvider = StateProvider<CategorieActualite?>((ref) => null);

/// Nombre total d'actualités arrivées toutes seules depuis l'ouverture de l'app :
/// l'écran l'écoute pour afficher « 2 nouvelles actualités ».
final nouvellesActualitesProvider = StateProvider<int>((ref) => 0);

class NewsListNotifier extends AsyncNotifier<ActualitePage> {
  @override
  Future<ActualitePage> build() async {
    // Vérification automatique des nouveautés (voir kRafraichissementFils), annulée
    // si le provider est détruit ou reconstruit (changement de catégorie).
    final minuteur = Timer.periodic(kRafraichissementFils, (_) => _verifierNouveautes());
    ref.onDispose(minuteur.cancel);
    final categorie = ref.watch(newsCategoryFilterProvider);
    final result =
        await ref.read(getActualitesUseCaseProvider).call(GetActualitesParams(categorie: categorie));
    return result.fold((failure) => throw failure, (page) => page);
  }

  /// Relit la 1re page en silence : les actualités inconnues passent en haut, la liste
  /// déjà affichée est conservée (pas d'écran vide, pas de retour en haut forcé).
  Future<void> _verifierNouveautes() async {
    final actuelle = state.valueOrNull;
    if (actuelle == null || state.isLoading) return;
    final result = await ref
        .read(getActualitesUseCaseProvider)
        .call(GetActualitesParams(categorie: ref.read(newsCategoryFilterProvider)));
    result.fold((_) {}, (page) {
      final apres = state.valueOrNull;
      if (apres == null || !identical(apres, actuelle)) return; // liste changée entre-temps
      final connus = actuelle.items.map((a) => a.id).toSet();
      final nouveaux = page.items.where((a) => !connus.contains(a.id)).length;
      if (nouveaux == 0) return;
      final idsPage = page.items.map((a) => a.id).toSet();
      state = AsyncValue.data(actuelle.copyWith(
        items: [...page.items, ...actuelle.items.where((a) => !idsPage.contains(a.id))],
        total: page.total,
      ));
      ref.read(nouvellesActualitesProvider.notifier).state += nouveaux;
    });
  }

  Future<void> refresh() async {
    ref.invalidateSelf();
    await future;
  }
}

final newsListProvider = AsyncNotifierProvider<NewsListNotifier, ActualitePage>(
  NewsListNotifier.new,
);

final notificationRemoteDataSourceProvider = Provider<NotificationRemoteDataSource>((ref) {
  if (ref.watch(useMockProvider)) return MockNotificationRemoteDataSource();
  return NotificationRemoteDataSourceImpl(dio: ref.watch(dioProvider));
});

final notificationRepositoryProvider = Provider<NotificationRepository>((ref) {
  return NotificationRepositoryImpl(
    remoteDataSource: ref.watch(notificationRemoteDataSourceProvider),
  );
});

final getNotificationsUseCaseProvider =
    Provider((ref) => GetNotifications(ref.watch(notificationRepositoryProvider)));
final markAllNotificationsReadUseCaseProvider =
    Provider((ref) => MarkAllNotificationsRead(ref.watch(notificationRepositoryProvider)));
final markNotificationReadUseCaseProvider =
    Provider((ref) => MarkNotificationRead(ref.watch(notificationRepositoryProvider)));

class NotificationsNotifier extends AsyncNotifier<NotificationPage> {
  @override
  Future<NotificationPage> build() async {
    final result =
        await ref.read(getNotificationsUseCaseProvider).call(const GetNotificationsParams());
    return result.fold((failure) => throw failure, (page) => page);
  }

  Future<void> markRead(String id) async {
    final current = state.valueOrNull;
    if (current == null) return;
    final updated = current.items
        .map((n) => n.id == id ? n.copyWith(readAt: DateTime.now()) : n)
        .toList();
    state = AsyncValue.data(
      NotificationPage(
        items: updated,
        nbNonLues: (current.nbNonLues - 1).clamp(0, 999),
        currentPage: current.currentPage,
        lastPage: current.lastPage,
      ),
    );
    await ref.read(markNotificationReadUseCaseProvider).call(id);
  }

  Future<void> markAllRead() async {
    final current = state.valueOrNull;
    if (current == null) return;
    final updated = current.items.map((n) => n.copyWith(readAt: DateTime.now())).toList();
    state = AsyncValue.data(
      NotificationPage(
        items: updated,
        nbNonLues: 0,
        currentPage: current.currentPage,
        lastPage: current.lastPage,
      ),
    );
    await ref.read(markAllNotificationsReadUseCaseProvider).call(const NoParams());
  }
}

final notificationsProvider = AsyncNotifierProvider<NotificationsNotifier, NotificationPage>(
  NotificationsNotifier.new,
);
