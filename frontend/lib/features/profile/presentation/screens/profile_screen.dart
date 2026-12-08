import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../app/router/route_paths.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/error/failures.dart';
import '../../../../features/auth/presentation/providers/auth_provider.dart';
import '../../../../features/universities/presentation/providers/formation_provider.dart';
import '../../../../shared/extensions/context_extensions.dart';
import '../../../../shared/widgets/content_max_width.dart';
import '../../../../shared/widgets/empty_state.dart';
import '../../../../shared/widgets/skeleton_loader.dart';
import '../../domain/entities/profil_academique.dart';
import '../../domain/entities/profil_diplome.dart';
import '../../domain/entities/profil_etudiant.dart';
import '../../domain/entities/profil_lyceen.dart';
import '../../../../shared/widgets/bouton_actualiser.dart';
import '../../../../shared/widgets/bouton_retour.dart';
import '../providers/profile_provider.dart';
import '../widgets/securite_compte.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authProvider).valueOrNull;
    final profileAsync = ref.watch(profileProvider);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        leading: const BoutonRetour(),
        title: const Text('Mon profil'),
        actions: [
          BoutonActualiser(onActualiser: () {
            ref.invalidate(profileProvider);
            ref.invalidate(favoriteFormationsProvider);
          }),
          IconButton(
            tooltip: 'Se déconnecter',
            icon: const Icon(Icons.logout_rounded),
            onPressed: () async {
              // Accueil d'abord : évite que la fenêtre "Connexion requise"
              // ne s'ouvre sur la page courante une fois déconnecté.
              context.go(RoutePaths.dashboard);
              await ref.read(authProvider.notifier).logout();
            },
          ),
        ],
      ),
      body: LayoutBuilder(
        builder: (context, contraintes) {
          // Large écran : profil académique à gauche, raccourcis + sécurité à droite.
          final deuxColonnes = contraintes.maxWidth >= 900;
          final identite = _CarteIdentite(
            initiale: user?.initiale ?? '?',
            nom: user?.nomComplet ?? '',
            email: user?.email ?? '',
            statut: user?.role?.label ?? '',
          );
          final raccourcis = Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _ProfileLinkTile(
                icon: Icons.forum_outlined,
                title: 'Historique des conversations IA',
                onTap: () => context.push(RoutePaths.chatHistory),
              ),
              if (user?.role?.voitEmplois ?? true) ...[
                const SizedBox(height: 10),
                _ProfileLinkTile(
                  icon: Icons.bookmark_border_rounded,
                  title: 'Offres suivies',
                  onTap: () => context.push(RoutePaths.jobsFavorites),
                ),
              ],
              if (user?.role?.isAdmin ?? false) ...[
                const SizedBox(height: 10),
                _ProfileLinkTile(
                  icon: Icons.admin_panel_settings_outlined,
                  title: 'Back-office administration',
                  onTap: () => context.push(RoutePaths.admin),
                ),
              ],
            ],
          );
          final formationsSuivies = Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Formations suivies', style: context.textTheme.headlineMedium),
              const SizedBox(height: 10),
              Consumer(
                builder: (context, ref, _) {
                  final favoritesAsync = ref.watch(favoriteFormationsProvider);
                  return favoritesAsync.when(
                    loading: () => const SkeletonLoader(height: 60),
                    error: (error, _) => Text(
                      error is Failure ? error.message : 'Formations suivies indisponibles.',
                      style: context.textTheme.bodyMedium,
                    ),
                    data: (formations) => formations.isEmpty
                        ? Text(
                            'Ajoutez des formations à vos favoris depuis une fiche université.',
                            style: context.textTheme.bodyMedium,
                          )
                        : Column(
                            children: formations
                                .map(
                                  (f) => Padding(
                                    padding: const EdgeInsets.only(bottom: 8),
                                    child: _ProfileLinkTile(
                                      icon: Icons.school_outlined,
                                      title: f.intitule,
                                      subtitle: f.universiteNom,
                                      onTap: () => context
                                          .push(RoutePaths.universityDetailPath(f.universiteId)),
                                    ),
                                  ),
                                )
                                .toList(),
                          ),
                  );
                },
              ),
            ],
          );
          final securite = Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Sécurité du compte', style: context.textTheme.headlineMedium),
              const SizedBox(height: 10),
              const SecuriteCompte(),
            ],
          );
          final academique = _Carte(
            titre: 'Mon parcours',
            child: profileAsync.when(
              loading: () => const Column(
                children: [
                  SkeletonLoader(height: 20),
                  SizedBox(height: 12),
                  SkeletonLoader(height: 200),
                ],
              ),
              error: (error, _) => EmptyState(
                icon: Icons.error_outline_rounded,
                title: 'Impossible de charger le profil',
                message: error is Failure ? error.message : null,
              ),
              data: (profil) => switch (profil) {
                ProfilAcademiqueLyceen(:final profil) => _LyceenForm(profil: profil),
                ProfilAcademiqueEtudiant(:final profil) => _EtudiantForm(profil: profil),
                ProfilAcademiqueDiplome(:final profil) => _DiplomeForm(profil: profil),
              },
            ),
          );

          return ListView(
            padding: EdgeInsets.fromLTRB(
              context.pageHorizontalPadding, 16, context.pageHorizontalPadding, 100),
            children: [
              ContentMaxWidth(
                maxWidth: 1200,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    identite,
                    const SizedBox(height: 20),
                    if (deuxColonnes)
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(flex: 3, child: academique),
                          const SizedBox(width: 24),
                          Expanded(
                            flex: 2,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                raccourcis,
                                const SizedBox(height: 24),
                                securite,
                                const SizedBox(height: 24),
                                formationsSuivies,
                              ],
                            ),
                          ),
                        ],
                      )
                    else ...[
                      raccourcis,
                      const SizedBox(height: 20),
                      academique,
                      const SizedBox(height: 24),
                      formationsSuivies,
                      const SizedBox(height: 24),
                      securite,
                    ],
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// En-tête du profil : avatar, nom, e-mail, statut.
class _CarteIdentite extends StatelessWidget {
  const _CarteIdentite({
    required this.initiale,
    required this.nom,
    required this.email,
    required this.statut,
  });

  final String initiale;
  final String nom;
  final String email;
  final String statut;

  @override
  Widget build(BuildContext context) {
    return _Carte(
      child: Row(
        children: [
          CircleAvatar(
            radius: 28,
            backgroundColor: AppColors.primary,
            child: Text(
              initiale,
              style: const TextStyle(
                color: AppColors.accent,
                fontSize: 22,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(nom, style: context.textTheme.headlineMedium),
                const SizedBox(height: 2),
                Text(email, style: context.textTheme.bodyMedium),
                const SizedBox(height: 4),
                Text(statut, style: context.textTheme.labelSmall),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Bloc blanc bordé, avec titre facultatif.
class _Carte extends StatelessWidget {
  const _Carte({required this.child, this.titre});

  final Widget child;
  final String? titre;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (titre != null) ...[
            Text(titre!, style: context.textTheme.headlineMedium),
            const SizedBox(height: 14),
          ],
          child,
        ],
      ),
    );
  }
}

/// Champs du formulaire en 2 colonnes dès que la largeur le permet (une seule sur
/// téléphone). Un enfant [_Large] occupe toute la largeur.
class _GrilleChamps extends StatelessWidget {
  const _GrilleChamps({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        const espace = 20.0;
        final colonnes = c.maxWidth >= 560 ? 2 : 1;
        final largeur = (c.maxWidth - espace * (colonnes - 1)) / colonnes;
        return Wrap(
          spacing: espace,
          runSpacing: 18,
          children: [
            for (final enfant in children)
              SizedBox(
                width: enfant is _Large ? c.maxWidth : largeur,
                child: enfant,
              ),
          ],
        );
      },
    );
  }
}

/// Champ qui occupe toute la largeur de la grille.
class _Large extends StatelessWidget {
  const _Large(this.child);
  final Widget child;

  @override
  Widget build(BuildContext context) => child;
}

/// Libellé + contenu (puces, menus…) d'un champ de la grille.
class _ChampTitre extends StatelessWidget {
  const _ChampTitre({required this.titre, required this.child});

  final String titre;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(titre, style: context.textTheme.titleMedium),
        const SizedBox(height: 8),
        child,
      ],
    );
  }
}

/// Bouton « Enregistrer » commun aux trois formulaires.
class _BoutonEnregistrer extends StatelessWidget {
  const _BoutonEnregistrer({required this.enCours, required this.onPressed});

  final bool enCours;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerRight,
      child: SizedBox(
        width: context.isMobile ? double.infinity : 220,
        child: FilledButton(
          onPressed: enCours ? null : onPressed,
          child: enCours
              ? const SizedBox(
                  height: 18,
                  width: 18,
                  child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                )
              : const Text('Enregistrer'),
        ),
      ),
    );
  }
}

class _CompletionBar extends StatelessWidget {
  const _CompletionBar({required this.completude});
  final int completude;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Complétude du profil', style: context.textTheme.titleMedium),
              Text(
                '$completude%',
                style: context.textTheme.titleMedium?.copyWith(color: AppColors.primary),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(100),
            child: LinearProgressIndicator(
              value: completude / 100,
              minHeight: 8,
              backgroundColor: AppColors.divider,
              valueColor: AlwaysStoppedAnimation(
                completude >= 80 ? AppColors.success : AppColors.accent,
              ),
            ),
          ),
          if (completude < 100) ...[
            const SizedBox(height: 8),
            Text(
              'Complétez votre profil pour des recommandations plus précises.',
              style: context.textTheme.labelSmall,
            ),
          ],
        ],
      ),
    );
  }
}

class _LyceenForm extends ConsumerStatefulWidget {
  const _LyceenForm({required this.profil});
  final ProfilLyceen profil;

  @override
  ConsumerState<_LyceenForm> createState() => _LyceenFormState();
}

class _LyceenFormState extends ConsumerState<_LyceenForm> {
  late ProfilLyceen _draft = widget.profil;
  late final _moyenneController =
      TextEditingController(text: widget.profil.moyenneGenerale?.toString() ?? '');
  // Texte encore en cours de saisie dans les champs à étiquettes : il est ajouté au
  // moment d'« Enregistrer », sinon il était perdu sans que l'élève le sache.
  final _passionsController = TextEditingController();
  final _matieresController = TextEditingController();
  final _metiersController = TextEditingController();
  bool _saving = false;

  static const _series = ['S1', 'S2', 'S3', 'L', 'L1', 'L2', 'ES', 'STI2D', 'STG'];
  static const _regions = [
    'Dakar',
    'Thiès',
    'Saint-Louis',
    'Diourbel',
    'Ziguinchor',
    'Kaolack',
    'Tambacounda',
    'Fatick',
    'Kolda',
    'Louga',
    'Matam',
    'Kaffrine',
    'Kédougou',
    'Sédhiou',
  ];

  @override
  void dispose() {
    _moyenneController.dispose();
    _passionsController.dispose();
    _matieresController.dispose();
    _metiersController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() {
      _draft = _draft.copyWith(
        passions: ajouterSaisieEnCours(_draft.passions, _passionsController),
        matieresFortes: ajouterSaisieEnCours(_draft.matieresFortes, _matieresController),
        metiersEnvisages: ajouterSaisieEnCours(_draft.metiersEnvisages, _metiersController),
      );
      _saving = true;
    });
    final failure = await ref.read(profileProvider.notifier).saveLyceen(_draft);
    if (!mounted) return;
    setState(() => _saving = false);
    if (failure != null) {
      context.showSnack(failure.message, isError: true);
    } else {
      context.showSnack('Profil mis à jour');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _CompletionBar(completude: widget.profil.completude),
        const SizedBox(height: 20),
        _GrilleChamps(
          children: [
            _ChampTitre(
              titre: 'Série au Bac',
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final serie in _series)
                    ChoiceChip(
                      label: Text(serie),
                      selected: _draft.serieBac == serie,
                      onSelected: (_) => setState(() => _draft = _draft.copyWith(serieBac: serie)),
                    ),
                ],
              ),
            ),
            _ChampTitre(
              titre: 'Moyenne générale (/20)',
              child: TextField(
                controller: _moyenneController,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(hintText: 'Ex : 13,5'),
                onChanged: (v) => _draft =
                    _draft.copyWith(moyenneGenerale: double.tryParse(v.replaceAll(',', '.'))),
              ),
            ),
            _ChampTitre(
              titre: 'Année de terminale',
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final annee in [2025, 2026, 2027])
                    ChoiceChip(
                      label: Text('$annee'),
                      selected: _draft.anneeTerminale == annee,
                      onSelected: (_) =>
                          setState(() => _draft = _draft.copyWith(anneeTerminale: annee)),
                    ),
                ],
              ),
            ),
            _ChampTitre(
              titre: 'Région cible',
              child: DropdownButtonFormField<String>(
                initialValue: _draft.regionCible,
                hint: const Text('Choisir une région'),
                items: [
                  for (final region in _regions)
                    DropdownMenuItem(value: region, child: Text(region)),
                ],
                onChanged: (v) => setState(() => _draft = _draft.copyWith(regionCible: v)),
              ),
            ),
            _ChampTitre(
              titre: 'Préférence établissement',
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final pref in PrefEtablissement.values)
                    ChoiceChip(
                      label: Text(pref.label),
                      selected: _draft.prefPublicPrive == pref,
                      onSelected: (_) =>
                          setState(() => _draft = _draft.copyWith(prefPublicPrive: pref)),
                    ),
                ],
              ),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Mobilité géographique'),
              subtitle: const Text('Prêt(e) à étudier en dehors de ma région'),
              value: _draft.mobilite,
              activeThumbColor: AppColors.primary,
              onChanged: (v) => setState(() => _draft = _draft.copyWith(mobilite: v)),
            ),
            _ChampTitre(
              titre: 'Passions / centres d\'intérêt',
              child: _ChipInput(
                controller: _passionsController,
                values: _draft.passions,
                onChanged: (values) => setState(() => _draft = _draft.copyWith(passions: values)),
                hint: 'Ex : Médecine, Informatique...',
              ),
            ),
            _ChampTitre(
              titre: 'Matières fortes',
              child: _ChipInput(
                controller: _matieresController,
                values: _draft.matieresFortes,
                onChanged: (values) =>
                    setState(() => _draft = _draft.copyWith(matieresFortes: values)),
                hint: 'Ex : Mathématiques, Physique-Chimie...',
              ),
            ),
            _Large(
              _ChampTitre(
                titre: 'Métiers envisagés',
                child: _ChipInput(
                  controller: _metiersController,
                  values: _draft.metiersEnvisages,
                  onChanged: (values) =>
                      setState(() => _draft = _draft.copyWith(metiersEnvisages: values)),
                  hint: 'Ex : Médecin, Ingénieur...',
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 24),
        _BoutonEnregistrer(enCours: _saving, onPressed: _save),
      ],
    );
  }
}

class _EtudiantForm extends ConsumerStatefulWidget {
  const _EtudiantForm({required this.profil});
  final ProfilEtudiant profil;

  @override
  ConsumerState<_EtudiantForm> createState() => _EtudiantFormState();
}

class _EtudiantFormState extends ConsumerState<_EtudiantForm> {
  late ProfilEtudiant _draft = widget.profil;
  late final _universiteController =
      TextEditingController(text: widget.profil.universiteActuelle ?? '');
  late final _formationController =
      TextEditingController(text: widget.profil.formationActuelle ?? '');
  final _domainesController = TextEditingController();
  bool _saving = false;

  @override
  void dispose() {
    _universiteController.dispose();
    _formationController.dispose();
    _domainesController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() {
      _draft = _draft.copyWith(
        domainesInterets: ajouterSaisieEnCours(_draft.domainesInterets, _domainesController),
      );
      _saving = true;
    });
    final failure = await ref.read(profileProvider.notifier).saveEtudiant(_draft);
    if (!mounted) return;
    setState(() => _saving = false);
    if (failure != null) {
      context.showSnack(failure.message, isError: true);
    } else {
      context.showSnack('Profil mis à jour');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _GrilleChamps(
          children: [
            _ChampTitre(
              titre: 'Université actuelle',
              child: TextField(
                controller: _universiteController,
                onChanged: (v) => _draft = _draft.copyWith(universiteActuelle: v),
              ),
            ),
            _ChampTitre(
              titre: 'Formation actuelle',
              child: TextField(
                controller: _formationController,
                onChanged: (v) => _draft = _draft.copyWith(formationActuelle: v),
              ),
            ),
            _ChampTitre(
              titre: 'Niveau actuel',
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final niveau in NiveauEtudiant.values)
                    ChoiceChip(
                      label: Text(niveau.label),
                      selected: _draft.niveauActuel == niveau,
                      onSelected: (_) =>
                          setState(() => _draft = _draft.copyWith(niveauActuel: niveau)),
                    ),
                ],
              ),
            ),
            _ChampTitre(
              titre: 'Domaines d\'intérêt',
              child: _ChipInput(
                controller: _domainesController,
                values: _draft.domainesInterets,
                onChanged: (values) =>
                    setState(() => _draft = _draft.copyWith(domainesInterets: values)),
                hint: 'Ajouter un domaine',
              ),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Je recherche un stage'),
              value: _draft.rechercheStage,
              activeThumbColor: AppColors.primary,
              onChanged: (v) => setState(() => _draft = _draft.copyWith(rechercheStage: v)),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Je recherche un emploi'),
              value: _draft.rechercheEmploi,
              activeThumbColor: AppColors.primary,
              onChanged: (v) => setState(() => _draft = _draft.copyWith(rechercheEmploi: v)),
            ),
          ],
        ),
        const SizedBox(height: 24),
        _BoutonEnregistrer(enCours: _saving, onPressed: _save),
      ],
    );
  }
}

class _DiplomeForm extends ConsumerStatefulWidget {
  const _DiplomeForm({required this.profil});
  final ProfilDiplome profil;

  @override
  ConsumerState<_DiplomeForm> createState() => _DiplomeFormState();
}

class _DiplomeFormState extends ConsumerState<_DiplomeForm> {
  late ProfilDiplome _draft = widget.profil;
  late final _dernierDiplomeController =
      TextEditingController(text: widget.profil.dernierDiplome ?? '');
  late final _domaineController = TextEditingController(text: widget.profil.domaine ?? '');
  late final _entrepriseController =
      TextEditingController(text: widget.profil.entreprise ?? '');
  bool _saving = false;

  @override
  void dispose() {
    _dernierDiplomeController.dispose();
    _domaineController.dispose();
    _entrepriseController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    final failure = await ref.read(profileProvider.notifier).saveDiplome(_draft);
    if (!mounted) return;
    setState(() => _saving = false);
    if (failure != null) {
      context.showSnack(failure.message, isError: true);
    } else {
      context.showSnack('Profil mis à jour');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _GrilleChamps(
          children: [
            _ChampTitre(
              titre: 'Dernier diplôme obtenu',
              child: TextField(
                controller: _dernierDiplomeController,
                onChanged: (v) => _draft = _draft.copyWith(dernierDiplome: v),
              ),
            ),
            _ChampTitre(
              titre: 'Domaine',
              child: TextField(
                controller: _domaineController,
                onChanged: (v) => _draft = _draft.copyWith(domaine: v),
              ),
            ),
            _ChampTitre(
              titre: 'Situation actuelle',
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final situation in SituationActuelle.values)
                    ChoiceChip(
                      label: Text(situation.label),
                      selected: _draft.situationActuelle == situation,
                      onSelected: (_) =>
                          setState(() => _draft = _draft.copyWith(situationActuelle: situation)),
                    ),
                ],
              ),
            ),
            _ChampTitre(
              titre: 'Entreprise',
              child: TextField(
                controller: _entrepriseController,
                onChanged: (v) => _draft = _draft.copyWith(entreprise: v),
              ),
            ),
          ],
        ),
        const SizedBox(height: 24),
        _BoutonEnregistrer(enCours: _saving, onPressed: _save),
      ],
    );
  }
}

/// Ajoute aux [valeurs] le texte encore saisi dans [controller] (plusieurs valeurs
/// possibles, séparées par des virgules), puis vide le champ. Utilisé à l'enregistrement :
/// un élève qui tape « Médecine » sans cliquer sur + ne doit pas perdre sa saisie.
List<String> ajouterSaisieEnCours(List<String> valeurs, TextEditingController controller) {
  final ajouts = controller.text
      .split(',')
      .map((v) => v.trim())
      .where((v) => v.isNotEmpty && !valeurs.contains(v))
      .toSet();
  controller.clear();
  return [...valeurs, ...ajouts];
}

/// Saisie de tags libres (passions, métiers, domaines) — ajout via Entrée ou +,
/// plusieurs à la fois séparés par des virgules ; suppression via chip fermable.
/// Le [controller] appartient au formulaire, qui reprend le texte en attente
/// lors de l'enregistrement (voir [ajouterSaisieEnCours]).
class _ChipInput extends StatelessWidget {
  const _ChipInput({
    required this.controller,
    required this.values,
    required this.onChanged,
    required this.hint,
  });

  final TextEditingController controller;
  final List<String> values;
  final ValueChanged<List<String>> onChanged;
  final String hint;

  void _add() {
    final nouvelles = ajouterSaisieEnCours(values, controller);
    if (nouvelles.length != values.length) onChanged(nouvelles);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final value in values)
              Chip(
                label: Text(value),
                onDeleted: () => onChanged(values.where((v) => v != value).toList()),
              ),
          ],
        ),
        const SizedBox(height: 8),
        TextField(
          controller: controller,
          decoration: InputDecoration(
            hintText: hint,
            helperText: 'Entrée ou + pour ajouter (plusieurs : séparez par des virgules)',
            suffixIcon: IconButton(
              tooltip: 'Ajouter',
              icon: const Icon(Icons.add_rounded),
              onPressed: _add,
            ),
          ),
          onSubmitted: (_) => _add(),
        ),
      ],
    );
  }
}

class _ProfileLinkTile extends StatelessWidget {
  const _ProfileLinkTile({
    required this.icon,
    required this.title,
    this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.border),
          ),
          child: Row(
            children: [
              Icon(icon, color: AppColors.primary, size: 22),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.textTheme.titleMedium,
                    ),
                    if (subtitle != null)
                      Text(
                        subtitle!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: context.textTheme.labelSmall,
                      ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right_rounded, color: AppColors.textSecondary),
            ],
          ),
        ),
      ),
    );
  }
}
