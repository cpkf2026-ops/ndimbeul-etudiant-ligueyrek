import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'app/app.dart';
import 'core/constants/app_constants.dart';
import 'core/network/api_endpoints.dart';

void main() {
  _reveillerAssistant();
  runApp(const ProviderScope(child: App()));
}

/// Hébergement gratuit : le service IA s'endort après ~15 min sans visite et met ~20 à 50 s
/// à redémarrer. On le réveille dès l'ouverture de l'application (sans attendre la réponse),
/// pour qu'il soit prêt quand l'utilisateur pose sa première question.
void _reveillerAssistant() {
  unawaited(
    Dio(BaseOptions(baseUrl: AppConstants.baseUrl, connectTimeout: const Duration(seconds: 150)))
        .get<void>(ApiEndpoints.aiReveil)
        .then<void>((_) {}, onError: (_) {}),
  );
}
