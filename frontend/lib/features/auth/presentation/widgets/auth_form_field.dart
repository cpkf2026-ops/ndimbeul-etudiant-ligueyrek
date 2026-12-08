import 'package:flutter/material.dart';
import '../../../../app/theme/app_colors.dart';

class AuthFormField extends StatefulWidget {
  const AuthFormField({
    super.key,
    required this.label,
    required this.controller,
    this.obscureText = false,
    this.keyboardType,
    this.validator,
    this.prefixIcon,
    this.textInputAction = TextInputAction.next,
    this.requis = false,
    this.erreur,
    this.onChanged,
  });

  /// Champ obligatoire : astérisque rouge après le libellé.
  final bool requis;

  /// Message affiché sous le champ (bordure rouge) — null = pas d'erreur.
  final String? erreur;
  final ValueChanged<String>? onChanged;

  final String label;
  final TextEditingController controller;
  final bool obscureText;
  final TextInputType? keyboardType;
  final String? Function(String?)? validator;
  final IconData? prefixIcon;
  final TextInputAction textInputAction;

  @override
  State<AuthFormField> createState() => _AuthFormFieldState();
}

class _AuthFormFieldState extends State<AuthFormField> {
  late bool _obscure = widget.obscureText;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        LibelleChamp(widget.label, requis: widget.requis),
        const SizedBox(height: 8),
        TextFormField(
          controller: widget.controller,
          onChanged: widget.onChanged,
          obscureText: _obscure,
          keyboardType: widget.keyboardType,
          textInputAction: widget.textInputAction,
          validator: widget.validator,
          style: Theme.of(context).textTheme.bodyLarge,
          decoration: InputDecoration(
            errorText: widget.erreur,
            prefixIcon: widget.prefixIcon != null
                ? Icon(widget.prefixIcon, color: AppColors.textSecondary, size: 20)
                : null,
            suffixIcon: widget.obscureText
                ? IconButton(
                    icon: Icon(
                      _obscure
                          ? Icons.visibility_off_outlined
                          : Icons.visibility_outlined,
                      color: AppColors.textSecondary,
                      size: 20,
                    ),
                    onPressed: () => setState(() => _obscure = !_obscure),
                  )
                : null,
          ),
        ),
      ],
    );
  }
}

/// Libellé de champ, suivi d'un astérisque rouge quand le champ est obligatoire.
class LibelleChamp extends StatelessWidget {
  const LibelleChamp(this.label, {super.key, this.requis = false});

  final String label;
  final bool requis;

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.titleMedium;
    return Text.rich(
      TextSpan(
        text: label,
        style: style,
        children: [
          if (requis)
            TextSpan(
              text: ' *',
              style: style?.copyWith(color: AppColors.error, fontWeight: FontWeight.w800),
            ),
        ],
      ),
    );
  }
}

/// Groupe de choix (puces) obligatoire : libellé avec astérisque, cadre rouge et
/// message sous le groupe quand [erreur] n'est pas null.
class GroupeChoixRequis extends StatelessWidget {
  const GroupeChoixRequis({
    super.key,
    required this.label,
    required this.child,
    this.requis = true,
    this.erreur,
  });

  final String label;
  final Widget child;
  final bool requis;
  final String? erreur;

  @override
  Widget build(BuildContext context) {
    final enErreur = erreur != null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        LibelleChamp(label, requis: requis),
        const SizedBox(height: 8),
        AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          width: double.infinity,
          padding: enErreur ? const EdgeInsets.all(8) : EdgeInsets.zero,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: enErreur ? Border.all(color: AppColors.error, width: 1.4) : null,
            color: enErreur ? AppColors.error.withValues(alpha: 0.04) : null,
          ),
          child: child,
        ),
        if (enErreur)
          Padding(
            padding: const EdgeInsets.only(top: 6, left: 4),
            child: Text(
              erreur!,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(color: AppColors.error),
            ),
          ),
      ],
    );
  }
}
