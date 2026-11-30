abstract final class Validators {
  // Toute adresse « quelquechose@domaine.extension » : domaines à plusieurs points
  // (p.niang6@isepat.edu.sn), « + », tirets, majuscules, accents… Avant, seuls les domaines
  // à UN point passaient : nom@isepat.edu.sn ou nom@ucad.edu.sn étaient refusés.
  static final RegExp _emailRegex = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@.]{2,}$');

  static String? email(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'L\'email est requis';
    }
    if (!_emailRegex.hasMatch(value.trim())) {
      return 'Format d\'email invalide';
    }
    return null;
  }

  /// Connexion : tout mot de passe non vide est envoyé, c'est le serveur qui vérifie
  /// (un ancien compte peut avoir un mot de passe d'un autre format).
  static String? password(String? value) {
    if (value == null || value.isEmpty) {
      return 'Le mot de passe est requis';
    }
    return null;
  }

  /// Mot de passe d'un NOUVEAU compte (inscription, mot de passe choisi après Google…) :
  /// mêmes règles que le serveur (RegisterRequest::reglesMotDePasse) — n'importe quel format,
  /// seulement 6 caractères minimum.
  static String? nouveauMotDePasse(String? value) {
    if (value == null || value.isEmpty) {
      return 'Le mot de passe est requis';
    }
    if (value.length < 6) {
      return 'Au moins 6 caractères';
    }
    return null;
  }

  static String? required(String? value, {String field = 'Ce champ'}) {
    if (value == null || value.trim().isEmpty) {
      return '$field est requis';
    }
    return null;
  }

  static String? confirmPassword(String? value, String original) {
    if (value != original) {
      return 'Les mots de passe ne correspondent pas';
    }
    return null;
  }
}
