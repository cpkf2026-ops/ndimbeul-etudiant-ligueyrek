import 'package:flutter/material.dart';
import '../../app/theme/app_colors.dart';

/// Les 14 régions administratives du Sénégal.
const List<String> kSenegalRegions = [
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

/// "Sticker" Région : un clic déroule la liste des régions sous le bouton,
/// un clic à l'extérieur (ou sur une région) la referme. Remplace les
/// longues rangées de puces de régions qui débordaient de l'écran.
class RegionDropdownChip extends StatelessWidget {
  const RegionDropdownChip({
    super.key,
    required this.selected,
    required this.onSelected,
    this.regions = kSenegalRegions,
    this.allLabel = 'Tout le Sénégal',
    this.icon = Icons.place_rounded,
    this.placeholder = 'Région',
    this.tooltip = 'Choisir une région',
    this.labelOf,
  });

  /// Réutilisable pour d'autres menus de filtre (ex. date de publication) : icône,
  /// texte quand rien n'est choisi, info-bulle et libellé affiché pour une valeur.
  final IconData icon;
  final String placeholder;
  final String tooltip;
  final String Function(String value)? labelOf;

  String _libelle(String value) => labelOf?.call(value) ?? value;

  /// Région active, ou null pour "Tout le Sénégal".
  final String? selected;

  /// Appelé avec la région choisie, ou null pour retirer le filtre.
  final ValueChanged<String?> onSelected;
  final List<String> regions;
  final String allLabel;

  PopupMenuItem<String> _item(String value, String label, {IconData? icon}) {
    final isSelected = (value.isEmpty && selected == null) || value == selected;
    return PopupMenuItem<String>(
      value: value,
      height: 44,
      child: Row(
        children: [
          Icon(
            icon ?? this.icon,
            size: 18,
            color: isSelected ? AppColors.primary : AppColors.textSecondary,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                fontSize: 14,
                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                color: isSelected ? AppColors.primary : AppColors.textPrimary,
              ),
            ),
          ),
          if (isSelected)
            const Icon(Icons.check_circle_rounded, size: 18, color: AppColors.success),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final active = selected != null;
    final fg = active ? Colors.white : AppColors.primary;

    return PopupMenuButton<String>(
      tooltip: tooltip,
      onSelected: (value) => onSelected(value.isEmpty ? null : value),
      position: PopupMenuPosition.under,
      offset: const Offset(0, 8),
      color: AppColors.surface,
      surfaceTintColor: Colors.transparent,
      elevation: 8,
      constraints: const BoxConstraints(minWidth: 220, maxWidth: 260, maxHeight: 380),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      itemBuilder: (context) => [
        _item('', allLabel, icon: Icons.public_rounded),
        const PopupMenuDivider(height: 8),
        for (final region in regions) _item(region, _libelle(region)),
      ],
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: active ? AppColors.primary : AppColors.greenSoft,
          borderRadius: BorderRadius.circular(14),
          boxShadow: active
              ? [
                  BoxShadow(
                    color: AppColors.primary.withValues(alpha: 0.25),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ]
              : null,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 17, color: active ? AppColors.accent : fg),
            const SizedBox(width: 5),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 120),
              child: Text(
                selected != null ? _libelle(selected!) : placeholder,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: fg),
              ),
            ),
            const SizedBox(width: 2),
            Icon(Icons.keyboard_arrow_down_rounded, size: 18, color: fg),
          ],
        ),
      ),
    );
  }
}
