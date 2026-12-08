import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/di/core_providers.dart';
import '../../../../core/network/api_endpoints.dart';

/// Résultat d'une modification de compte : [message] de l'API, et en cas de refus
/// les [erreurs] par champ (« mot_de_passe_actuel », « mot_de_passe », « email »).
class ResultatCompte {
  const ResultatCompte({required this.ok, required this.message, this.erreurs = const {}});
  final bool ok;
  final String message;
  final Map<String, String> erreurs;
}

/// Sécurité du compte (page Profil) : mot de passe et e-mail, mot de passe actuel exigé.
class CompteRemoteDataSource {
  CompteRemoteDataSource(this._dio);
  final Dio _dio;

  Future<ResultatCompte> changerMotDePasse({
    required String actuel,
    required String nouveau,
    required String confirmation,
  }) =>
      _envoyer(() => _dio.put(ApiEndpoints.changerMotDePasse, data: {
            'mot_de_passe_actuel': actuel,
            'mot_de_passe': nouveau,
            'mot_de_passe_confirmation': confirmation,
          }));

  Future<ResultatCompte> changerEmail({
    required String motDePasseActuel,
    required String email,
    required String confirmation,
  }) =>
      _envoyer(() => _dio.post(ApiEndpoints.changerEmail, data: {
            'mot_de_passe_actuel': motDePasseActuel,
            'email': email,
            'email_confirmation': confirmation,
          }));

  Future<ResultatCompte> _envoyer(Future<Response<dynamic>> Function() appel) async {
    try {
      final reponse = await appel();
      final corps = reponse.data is Map ? reponse.data as Map : const {};
      return ResultatCompte(ok: true, message: corps['message'] as String? ?? 'Modification enregistrée.');
    } on DioException catch (e) {
      final corps = e.response?.data is Map ? e.response!.data as Map : const {};
      final erreurs = <String, String>{
        for (final entree in ((corps['errors'] as Map?) ?? const {}).entries)
          if (entree.value is List && (entree.value as List).isNotEmpty)
            entree.key as String: (entree.value as List).first.toString(),
      };
      final message = switch (e.response?.statusCode) {
        null => 'Connexion impossible. Vérifiez votre réseau et réessayez.',
        429 => 'Trop de tentatives. Réessayez dans une minute.',
        _ => corps['message'] as String? ?? 'La modification a échoué.',
      };
      return ResultatCompte(ok: false, message: message, erreurs: erreurs);
    }
  }
}

final compteRemoteDataSourceProvider =
    Provider<CompteRemoteDataSource>((ref) => CompteRemoteDataSource(ref.watch(dioProvider)));
