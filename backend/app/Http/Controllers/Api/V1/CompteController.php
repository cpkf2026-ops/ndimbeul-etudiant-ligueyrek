<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Http\Requests\Auth\RegisterRequest;
use App\Http\Resources\UtilisateurResource;
use App\Services\AuditLogger;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Hash;
use Illuminate\Validation\Rule;
use Illuminate\Validation\ValidationException;

/**
 * Sécurité du compte (page Profil) : changer son mot de passe ou son e-mail.
 *
 * Dans les deux cas le mot de passe ACTUEL est exigé : une session restée ouverte sur un
 * appareil partagé ne suffit pas pour prendre le contrôle du compte.
 * Aucune donnée supprimée, aucune colonne ajoutée : on met à jour `mot_de_passe` / `email`.
 */
class CompteController extends Controller
{
    public function __construct(private readonly AuditLogger $audit) {}

    /**
     * PUT /api/v1/profile/mot-de-passe
     * { mot_de_passe_actuel, mot_de_passe, mot_de_passe_confirmation }
     * Les autres sessions (autres appareils) sont déconnectées ; celle-ci reste ouverte.
     */
    public function changerMotDePasse(Request $request): JsonResponse
    {
        $request->validate(
            [
                'mot_de_passe_actuel' => ['required', 'string'],
                'mot_de_passe' => array_merge(RegisterRequest::reglesMotDePasse(), ['different:mot_de_passe_actuel']),
            ],
            RegisterRequest::messagesMotDePasse() + [
                'mot_de_passe_actuel.required' => 'Le mot de passe actuel est obligatoire.',
                'mot_de_passe.different' => 'Le nouveau mot de passe doit être différent de l\'actuel.',
            ],
        );

        $utilisateur = $request->user();
        $this->verifierMotDePasseActuel($utilisateur, $request->input('mot_de_passe_actuel'));

        $utilisateur->forceFill([
            'mot_de_passe' => Hash::make($request->input('mot_de_passe')),
            'mot_de_passe_choisi' => true,
        ])->save();

        $this->deconnecterAutresAppareils($request);
        // Action « update » (liste fermée de la colonne audit_logs.action) ; jamais le mot de passe.
        $this->audit->log($utilisateur, 'update', 'utilisateurs', $utilisateur->id,
            null, ['champ' => 'mot_de_passe']);

        return response()->json(['message' => 'Mot de passe modifié. Vos autres appareils ont été déconnectés.']);
    }

    /**
     * POST /api/v1/profile/email
     * { mot_de_passe_actuel, email, email_confirmation }
     * Confirmation par double saisie (choix validé le 08/12/2026), changement immédiat.
     */
    public function changerEmail(Request $request): JsonResponse
    {
        $utilisateur = $request->user();
        $request->validate(
            [
                'mot_de_passe_actuel' => ['required', 'string'],
                'email' => [
                    'required', 'email', 'max:255', 'confirmed',
                    Rule::unique('utilisateurs', 'email')->ignore($utilisateur->id),
                    Rule::notIn([$utilisateur->email]),
                ],
            ],
            [
                'mot_de_passe_actuel.required' => 'Le mot de passe actuel est obligatoire.',
                'email.required' => 'La nouvelle adresse e-mail est obligatoire.',
                'email.email' => 'L\'adresse e-mail n\'est pas valide.',
                'email.confirmed' => 'Les deux adresses e-mail ne correspondent pas.',
                'email.unique' => 'Un compte existe déjà avec cette adresse e-mail.',
                'email.not_in' => 'C\'est déjà votre adresse e-mail actuelle.',
            ],
        );

        $this->verifierMotDePasseActuel($utilisateur, $request->input('mot_de_passe_actuel'));

        $ancien = $utilisateur->email;
        $utilisateur->forceFill(['email' => trim($request->input('email'))])->save();

        $this->audit->log($utilisateur, 'update', 'utilisateurs', $utilisateur->id,
            ['email' => $ancien], ['email' => $utilisateur->email]);

        return response()->json([
            'message' => 'Adresse e-mail modifiée.',
            'data' => new UtilisateurResource($utilisateur->fresh()),
        ]);
    }

    private function verifierMotDePasseActuel($utilisateur, ?string $motDePasse): void
    {
        if (! $motDePasse || ! Hash::check($motDePasse, $utilisateur->mot_de_passe)) {
            throw ValidationException::withMessages([
                'mot_de_passe_actuel' => ['Le mot de passe actuel est incorrect.'],
            ]);
        }
    }

    private function deconnecterAutresAppareils(Request $request): void
    {
        $jeton = $request->user()->currentAccessToken();
        $request->user()->tokens()
            ->when($jeton && isset($jeton->id), fn ($q) => $q->where('id', '!=', $jeton->id))
            ->delete();
    }
}
