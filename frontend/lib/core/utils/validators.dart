abstract final class Validators {
  static final RegExp _emailRegex =
      RegExp(r'^[\w\.\-]+@[\w\-]+\.[a-zA-Z]{2,}$');

  static String? email(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'L\'email est requis';
    }
    if (!_emailRegex.hasMatch(value.trim())) {
      return 'Format d\'email invalide';
    }
    return null;
  }

  static String? password(String? value) {
    if (value == null || value.isEmpty) {
      return 'Le mot de passe est requis';
    }
    if (value.length < 6) {
      return 'Minimum 6 caractères';
    }
    return null;
  }

  /// Mot de passe d'un NOUVEAU compte (inscription, réinitialisation) : mêmes règles que
  /// le serveur (RegisterRequest::reglesMotDePasse) — 8 caractères, une minuscule, une
  /// majuscule et un chiffre. Avant, l'appli acceptait 6 caractères et le serveur refusait
  /// ensuite avec un message vague.
  static String? nouveauMotDePasse(String? value) {
    if (value == null || value.isEmpty) {
      return 'Le mot de passe est requis';
    }
    if (value.length < 8) {
      return 'Au moins 8 caractères';
    }
    if (!RegExp('[a-z]').hasMatch(value) || !RegExp('[A-Z]').hasMatch(value) || !RegExp('[0-9]').hasMatch(value)) {
      return 'Ajoutez une majuscule, une minuscule et un chiffre (ex. : Ndimbeul2026)';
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
