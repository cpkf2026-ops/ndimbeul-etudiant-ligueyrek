<?php

namespace App\Http\Requests\Auth;

use Illuminate\Foundation\Http\FormRequest;

class RegisterRequest extends FormRequest
{
    public function authorize(): bool
    {
        return true; // inscription publique
    }

    public function rules(): array
    {
        return [
            'nom' => ['required', 'string', 'max:100'],
            'prenom' => ['required', 'string', 'max:100'],
            'email' => ['required', 'email', 'max:255', 'unique:utilisateurs,email'],
            'mot_de_passe' => self::reglesMotDePasse(),
            'region' => ['nullable', 'string', 'max:100'],
        ];
    }

    /**
     * Mot de passe : 8 caractères minimum, au moins une minuscule, une majuscule et un
     * chiffre. Règles écrites une à une (et non Password::min()->mixedCase()) pour que
     * chaque refus ait un message clair en français, affiché tel quel dans l'application.
     */
    public static function reglesMotDePasse(): array
    {
        return ['required', 'string', 'confirmed', 'min:8', 'regex:/[a-z]/', 'regex:/[A-Z]/', 'regex:/[0-9]/'];
    }

    public static function messagesMotDePasse(): array
    {
        return [
            'mot_de_passe.required' => 'Le mot de passe est obligatoire.',
            'mot_de_passe.min' => 'Le mot de passe doit contenir au moins 8 caractères.',
            'mot_de_passe.regex' => 'Le mot de passe doit contenir au moins une majuscule, une minuscule et un chiffre (ex. : Ndimbeul2026).',
            'mot_de_passe.confirmed' => 'La confirmation du mot de passe ne correspond pas.',
        ];
    }

    public function messages(): array
    {
        return [
            'required' => 'Ce champ est obligatoire.',
            'prenom.required' => 'Le prénom est obligatoire.',
            'nom.required' => 'Le nom est obligatoire.',
            'email.required' => 'L\'adresse email est obligatoire.',
            'email.email' => 'L\'adresse email n\'est pas valide.',
            'email.unique' => 'Un compte existe déjà avec cet email.',
            'max' => 'Ce champ est trop long.',
        ] + self::messagesMotDePasse();
    }
}
