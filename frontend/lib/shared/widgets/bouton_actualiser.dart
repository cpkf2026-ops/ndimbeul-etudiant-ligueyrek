import 'package:flutter/material.dart';

import '../extensions/context_extensions.dart';

/// Recharge les données de la page ([recharger] invalide ses providers) et le confirme
/// par un petit message — même effet que tirer la page vers le bas, mais visible.
void actualiserPage(BuildContext context, VoidCallback recharger) {
  recharger();
  context.showSnack('Page actualisée');
}

/// Icône ↻ « Actualiser la page », pour les barres de titre (AppBar).
class BoutonActualiser extends StatelessWidget {
  const BoutonActualiser({super.key, required this.onActualiser, this.couleur});

  final VoidCallback onActualiser;
  final Color? couleur;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: 'Actualiser la page',
      icon: Icon(Icons.refresh_rounded, color: couleur),
      onPressed: () => actualiserPage(context, onActualiser),
    );
  }
}
