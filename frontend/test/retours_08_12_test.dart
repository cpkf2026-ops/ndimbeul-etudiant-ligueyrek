import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:ndimbeul_etudiant/features/jobs/domain/entities/offre_emploi.dart';
import 'package:ndimbeul_etudiant/features/jobs/presentation/widgets/job_card.dart';
import 'package:ndimbeul_etudiant/shared/widgets/barre_pagination.dart';

/// Retours du 08/12/2026 : cartes d'offre de même taille, pagination par numéros.
void main() {
  setUpAll(() => initializeDateFormatting('fr_FR'));

  Widget app(Widget enfant, {double largeur = 500}) => MaterialApp(
        home: Scaffold(body: Center(child: SizedBox(width: largeur, child: enfant))),
      );

  OffreEmploi offre({String intitule = 'Stage', String region = 'Dakar', String domaine = ''}) =>
      OffreEmploi(
        id: '1',
        intitule: intitule,
        entreprise: 'Entreprise au nom assez long pour être coupé',
        type: JobType.emploi,
        domaine: domaine,
        region: region,
        description: '',
        statut: 'active',
        datePublication: DateTime(2026, 12, 1),
      );

  testWidgets('deux cartes au contenu très différent ont la même hauteur, sans débordement',
      (tester) async {
    for (final o in [
      offre(),
      offre(
        intitule: 'Responsable régional de la communication digitale et des partenariats '
            'institutionnels pour toute l\'Afrique de l\'Ouest',
        region: 'Sacré-cœur 3, centre des affaires, près de l\'arrêt du BRT',
        domaine: 'Formation professionnelle et insertion des jeunes diplômés',
      ),
    ]) {
      await tester.pumpWidget(app(JobCard(job: o, onTap: () {}, hauteurFixe: 196)));
      expect(tester.takeException(), isNull);
      expect(tester.getSize(find.byType(JobCard)).height, 196);
    }
  });

  testWidgets('pagination : numéros, points de suspension et changement de page', (tester) async {
    int? demandee;
    await tester.pumpWidget(app(
      BarrePagination(pageCourante: 5, dernierePage: 20, total: 240, onPage: (p) => demandee = p),
      largeur: 700,
    ));
    expect(find.text('1'), findsOneWidget);
    expect(find.text('20'), findsOneWidget);
    expect(find.text('…'), findsNWidgets(2));
    expect(find.text('Page 5 sur 20 · 240 résultats'), findsOneWidget);
    await tester.tap(find.text('6'));
    expect(demandee, 6);
    await tester.tap(find.byTooltip('Page précédente'));
    expect(demandee, 4);
  });

  testWidgets('pagination masquée quand il n\'y a qu\'une page', (tester) async {
    await tester.pumpWidget(app(BarrePagination(pageCourante: 1, dernierePage: 1, onPage: (_) {})));
    expect(find.byType(IconButton), findsNothing);
  });
}
