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
     * Mot de passe : n'importe quel format (lettres, chiffres, symboles, majuscules ou non —
     * chacun choisit le sien), seulement 6 caractères minimum. Avant, une majuscule et un
     * chiffre étaient exigés et des inscriptions échouaient.
     */
    public static function reglesMotDePasse(): array
    {
        return ['required', 'string', 'confirmed', 'min:6', 'max:255'];
    }

    public static function messagesMotDePasse(): array
    {
        return [
            'mot_de_passe.required' => 'Le mot de passe est obligatoire.',
            'mot_de_passe.min' => 'Le mot de passe doit contenir au moins 6 caractères.',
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
