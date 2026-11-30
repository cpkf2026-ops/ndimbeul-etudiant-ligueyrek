import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../app/router/route_paths.dart';

/// Retour : page précédente si on y est arrivé depuis une autre page (fiche ouverte depuis
/// la liste…), sinon l'Accueil (pages ouvertes depuis le menu : Universités, Actualités…).
void retourPage(BuildContext context) {
  if (context.canPop()) {
    context.pop();
  } else {
    context.go(RoutePaths.dashboard);
  }
}

/// Icône ← « Retour » pour les barres de titre (AppBar), présente sur toutes les pages
/// sauf l'Accueil.
class BoutonRetour extends StatelessWidget {
  const BoutonRetour({super.key, this.couleur});

  final Color? couleur;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: 'Retour',
      icon: Icon(Icons.arrow_back_rounded, color: couleur),
      onPressed: () => retourPage(context),
    );
  }
}
