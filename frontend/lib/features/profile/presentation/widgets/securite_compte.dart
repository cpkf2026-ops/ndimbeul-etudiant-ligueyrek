import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../core/utils/validators.dart';
import '../../../../shared/extensions/context_extensions.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../../auth/presentation/widgets/auth_form_field.dart';
import '../../data/datasources/compte_remote_datasource.dart';

/// « Sécurité du compte » (page Profil) : changer son mot de passe ou son e-mail.
/// Le mot de passe actuel est toujours demandé ; les erreurs s'affichent sous le champ concerné.
class SecuriteCompte extends StatelessWidget {
  const SecuriteCompte({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: const Column(
          children: [
            ExpansionTile(
              leading: Icon(Icons.lock_outline_rounded, color: AppColors.primary),
              title: Text('Modifier mon mot de passe'),
              childrenPadding: EdgeInsets.fromLTRB(16, 0, 16, 16),
              children: [_FormMotDePasse()],
            ),
            Divider(height: 1, color: AppColors.border),
            ExpansionTile(
              leading: Icon(Icons.alternate_email_rounded, color: AppColors.primary),
              title: Text('Modifier mon adresse e-mail'),
              childrenPadding: EdgeInsets.fromLTRB(16, 0, 16, 16),
              children: [_FormEmail()],
            ),
          ],
        ),
      ),
    );
  }
}

class _FormMotDePasse extends ConsumerStatefulWidget {
  const _FormMotDePasse();

  @override
  ConsumerState<_FormMotDePasse> createState() => _FormMotDePasseState();
}

class _FormMotDePasseState extends ConsumerState<_FormMotDePasse> {
  final _actuel = TextEditingController();
  final _nouveau = TextEditingController();
  final _confirmation = TextEditingController();
  Map<String, String> _erreurs = const {};
  bool _envoi = false;

  @override
  void dispose() {
    _actuel.dispose();
    _nouveau.dispose();
    _confirmation.dispose();
    super.dispose();
  }

  Map<String, String> _verifier() => {
        if (_actuel.text.isEmpty) 'mot_de_passe_actuel': 'Le mot de passe actuel est obligatoire.',
        if (_nouveau.text.length < 6)
          'mot_de_passe': 'Au moins 6 caractères.'
        else if (_nouveau.text == _actuel.text)
          'mot_de_passe': 'Le nouveau mot de passe doit être différent de l\'actuel.',
        if (_confirmation.text != _nouveau.text)
          'mot_de_passe_confirmation': 'Les deux mots de passe ne correspondent pas.',
      };

  Future<void> _envoyer() async {
    final erreurs = _verifier();
    setState(() => _erreurs = erreurs);
    if (erreurs.isNotEmpty) return;
    setState(() => _envoi = true);
    final resultat = await ref.read(compteRemoteDataSourceProvider).changerMotDePasse(
          actuel: _actuel.text,
          nouveau: _nouveau.text,
          confirmation: _confirmation.text,
        );
    if (!mounted) return;
    setState(() {
      _envoi = false;
      _erreurs = resultat.erreurs;
    });
    context.showSnack(resultat.message, isError: !resultat.ok);
    if (resultat.ok) {
      _actuel.clear();
      _nouveau.clear();
      _confirmation.clear();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AuthFormField(
          label: 'Mot de passe actuel',
          controller: _actuel,
          obscureText: true,
          requis: true,
          erreur: _erreurs['mot_de_passe_actuel'],
        ),
        const SizedBox(height: 12),
        AuthFormField(
          label: 'Nouveau mot de passe (6 caractères minimum)',
          controller: _nouveau,
          obscureText: true,
          requis: true,
          erreur: _erreurs['mot_de_passe'],
        ),
        const SizedBox(height: 12),
        AuthFormField(
          label: 'Confirmer le nouveau mot de passe',
          controller: _confirmation,
          obscureText: true,
          requis: true,
          textInputAction: TextInputAction.done,
          erreur: _erreurs['mot_de_passe_confirmation'],
        ),
        const SizedBox(height: 8),
        Text(
          'Par sécurité, vos autres appareils seront déconnectés.',
          style: context.textTheme.labelSmall,
        ),
        const SizedBox(height: 12),
        Align(
          alignment: Alignment.centerRight,
          child: FilledButton(
            onPressed: _envoi ? null : _envoyer,
            child: _envoi
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                : const Text('Changer le mot de passe'),
          ),
        ),
      ],
    );
  }
}

class _FormEmail extends ConsumerStatefulWidget {
  const _FormEmail();

  @override
  ConsumerState<_FormEmail> createState() => _FormEmailState();
}

class _FormEmailState extends ConsumerState<_FormEmail> {
  final _email = TextEditingController();
  final _confirmation = TextEditingController();
  final _motDePasse = TextEditingController();
  Map<String, String> _erreurs = const {};
  bool _envoi = false;

  @override
  void dispose() {
    _email.dispose();
    _confirmation.dispose();
    _motDePasse.dispose();
    super.dispose();
  }

  Map<String, String> _verifier() {
    final actuel = ref.read(authProvider).valueOrNull?.email ?? '';
    final email = _email.text.trim();
    final format = Validators.email(email);
    return {
      if (format != null)
        'email': format
      else if (email.toLowerCase() == actuel.toLowerCase())
        'email': 'C\'est déjà votre adresse e-mail actuelle.',
      if (_confirmation.text.trim() != email) 'email_confirmation': 'Les deux adresses ne correspondent pas.',
      if (_motDePasse.text.isEmpty) 'mot_de_passe_actuel': 'Le mot de passe actuel est obligatoire.',
    };
  }

  Future<void> _envoyer() async {
    final erreurs = _verifier();
    setState(() => _erreurs = erreurs);
    if (erreurs.isNotEmpty) return;
    setState(() => _envoi = true);
    final email = _email.text.trim();
    final resultat = await ref.read(compteRemoteDataSourceProvider).changerEmail(
          motDePasseActuel: _motDePasse.text,
          email: email,
          confirmation: _confirmation.text.trim(),
        );
    if (!mounted) return;
    setState(() {
      _envoi = false;
      _erreurs = resultat.erreurs;
    });
    context.showSnack(resultat.message, isError: !resultat.ok);
    if (resultat.ok) {
      ref.read(authProvider.notifier).mettreAJourEmail(email);
      _email.clear();
      _confirmation.clear();
      _motDePasse.clear();
    }
  }

  @override
  Widget build(BuildContext context) {
    final actuel = ref.watch(authProvider).valueOrNull?.email ?? '';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Adresse actuelle : $actuel', style: context.textTheme.bodyMedium),
        const SizedBox(height: 12),
        AuthFormField(
          label: 'Nouvelle adresse e-mail',
          controller: _email,
          keyboardType: TextInputType.emailAddress,
          requis: true,
          erreur: _erreurs['email'],
        ),
        const SizedBox(height: 12),
        AuthFormField(
          label: 'Confirmer la nouvelle adresse',
          controller: _confirmation,
          keyboardType: TextInputType.emailAddress,
          requis: true,
          erreur: _erreurs['email_confirmation'],
        ),
        const SizedBox(height: 12),
        AuthFormField(
          label: 'Mot de passe actuel',
          controller: _motDePasse,
          obscureText: true,
          requis: true,
          textInputAction: TextInputAction.done,
          erreur: _erreurs['mot_de_passe_actuel'],
        ),
        const SizedBox(height: 8),
        Text(
          'La nouvelle adresse servira à vous connecter dès l\'enregistrement.',
          style: context.textTheme.labelSmall,
        ),
        const SizedBox(height: 12),
        Align(
          alignment: Alignment.centerRight,
          child: FilledButton(
            onPressed: _envoi ? null : _envoyer,
            child: _envoi
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                : const Text('Changer l\'adresse e-mail'),
          ),
        ),
      ],
    );
  }
}
