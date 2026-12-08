import 'package:flutter/material.dart';

import '../../app/theme/app_colors.dart';
import '../extensions/context_extensions.dart';

/// Pagination par numéros (‹ 1 … 4 5 6 … 20 ›), commune aux listes paginées côté
/// serveur (Emplois & stages, Universités). Rien n'est affiché s'il n'y a qu'une page.
class BarrePagination extends StatelessWidget {
  const BarrePagination({
    super.key,
    required this.pageCourante,
    required this.dernierePage,
    required this.onPage,
    this.total,
    this.chargement = false,
  });

  final int pageCourante;
  final int dernierePage;
  final ValueChanged<int> onPage;

  /// Nombre total d'éléments (affiché sous les numéros), facultatif.
  final int? total;

  /// Une page est en cours de chargement : boutons désactivés.
  final bool chargement;

  /// Numéros à afficher : 1, la dernière, et la page courante ± [voisins]; null = « … ».
  List<int?> _numeros(int voisins) {
    final pages = <int>{1, dernierePage};
    for (var p = pageCourante - voisins; p <= pageCourante + voisins; p++) {
      if (p >= 1 && p <= dernierePage) pages.add(p);
    }
    final tries = pages.toList()..sort();
    final resultat = <int?>[];
    for (var i = 0; i < tries.length; i++) {
      if (i > 0 && tries[i] - tries[i - 1] > 1) resultat.add(null);
      resultat.add(tries[i]);
    }
    return resultat;
  }

  @override
  Widget build(BuildContext context) {
    if (dernierePage <= 1) return const SizedBox.shrink();
    final numeros = _numeros(context.isMobile ? 1 : 2);

    Widget fleche(IconData icone, String aide, int cible, bool actif) => IconButton(
          tooltip: aide,
          onPressed: actif && !chargement ? () => onPage(cible) : null,
          icon: Icon(icone),
          color: AppColors.primary,
        );

    return Column(
      children: [
        Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 4,
          runSpacing: 4,
          children: [
            fleche(Icons.chevron_left_rounded, 'Page précédente', pageCourante - 1, pageCourante > 1),
            for (final n in numeros)
              if (n == null)
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 4),
                  child: Text('…', style: TextStyle(color: AppColors.textSecondary)),
                )
              else
                _NumeroPage(
                  numero: n,
                  actif: n == pageCourante,
                  onTap: chargement || n == pageCourante ? null : () => onPage(n),
                ),
            fleche(Icons.chevron_right_rounded, 'Page suivante', pageCourante + 1,
                pageCourante < dernierePage),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          'Page $pageCourante sur $dernierePage${total != null ? ' · $total résultats' : ''}',
          style: context.textTheme.labelSmall,
        ),
      ],
    );
  }
}

class _NumeroPage extends StatelessWidget {
  const _NumeroPage({required this.numero, required this.actif, this.onTap});

  final int numero;
  final bool actif;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: actif ? AppColors.primary : AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: BorderSide(color: actif ? AppColors.primary : AppColors.border),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: SizedBox(
          width: 38,
          height: 38,
          child: Center(
            child: Text(
              '$numero',
              style: TextStyle(
                fontWeight: FontWeight.w700,
                color: actif ? Colors.white : AppColors.textPrimary,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
