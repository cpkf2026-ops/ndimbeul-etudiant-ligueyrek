<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Http\Resources\UtilisateurResource;
use App\Models\Utilisateur;
use App\Services\AuditLogger;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\RedirectResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Cache;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Facades\Log;
use Illuminate\Support\Str;
use Laravel\Socialite\Facades\Socialite;

/**
 * « Continuer avec Google / Facebook / Microsoft ».
 *
 *  1. GET  /auth/social/{fournisseur}/redirection : envoie vers la page de connexion du service ;
 *  2. GET  /auth/social/{fournisseur}/retour      : le service renvoie l'utilisateur ici. On crée
 *     (ou retrouve, par l'email) son compte, puis on renvoie vers l'application avec un CODE à
 *     usage unique valable 60 s — le jeton de connexion n'apparaît jamais dans une adresse ;
 *  3. POST /auth/social/echange {code}            : l'application échange ce code contre le jeton
 *     (même réponse que /auth/login).
 *
 * Nouveau compte : rôle vide et profil à compléter (comme une inscription classique). Mot de
 * passe aléatoire : l'utilisateur se reconnecte avec le même bouton (ou « mot de passe oublié »).
 */
class SocialAuthController extends Controller
{
    private const FOURNISSEURS = ['google', 'facebook', 'microsoft'];
    private const DUREE_CODE_SECONDES = 60;

    public function __construct(private readonly AuditLogger $auditLogger)
    {
    }

    /** Services configurés (identifiant présent) : l'application n'affiche que ces boutons. */
    public function fournisseurs(): JsonResponse
    {
        return response()->json([
            'data' => array_values(array_filter(self::FOURNISSEURS, fn ($f) => filled(config("services.$f.client_id")))),
        ]);
    }

    public function redirection(string $fournisseur): RedirectResponse
    {
        $this->verifierFournisseur($fournisseur);

        $pilote = Socialite::driver($fournisseur)->stateless();
        if ($fournisseur === 'facebook') {
            $pilote->scopes(['email']);
        }

        return $pilote->redirect();
    }

    public function retour(Request $request, string $fournisseur): RedirectResponse
    {
        $this->verifierFournisseur($fournisseur);

        // Bouton « Annuler » chez le service, ou accès refusé.
        if ($request->filled('error')) {
            return $this->versApplication(['erreur' => 'Connexion annulée.']);
        }

        try {
            $profil = Socialite::driver($fournisseur)->stateless()->user();
        } catch (\Throwable $e) {
            Log::warning("Connexion $fournisseur impossible : ".$e->getMessage());

            return $this->versApplication(['erreur' => 'La connexion a échoué. Réessaie.']);
        }

        $email = Str::lower(trim((string) $profil->getEmail()));
        if ($email === '') {
            return $this->versApplication([
                'erreur' => 'Ce compte ne partage pas d\'adresse email : inscris-toi avec le formulaire.',
            ]);
        }

        $utilisateur = Utilisateur::where('email', $email)->first();
        if (! $utilisateur) {
            [$prenom, $nom] = $this->decouperNom($profil);
            $utilisateur = Utilisateur::create([
                'prenom' => $prenom,
                'nom' => $nom,
                'email' => $email,
                'mot_de_passe' => Hash::make(Str::random(40)),
                'statut' => 'actif',
                'profil_complete' => false,
                'mot_de_passe_choisi' => false,
            ]);
        }

        if (! $utilisateur->estActif()) {
            return $this->versApplication(['erreur' => 'Ce compte est suspendu.']);
        }

        $code = Str::random(48);
        Cache::put("auth:social:$code", $utilisateur->id, self::DUREE_CODE_SECONDES);

        return $this->versApplication(['code' => $code]);
    }

    public function echange(Request $request): JsonResponse
    {
        $request->validate(['code' => ['required', 'string', 'max:100']]);

        $id = Cache::pull('auth:social:'.$request->input('code')); // usage unique
        $utilisateur = $id ? Utilisateur::find($id) : null;
        if (! $utilisateur || ! $utilisateur->estActif()) {
            return response()->json(['message' => 'Lien de connexion expiré. Réessaie.'], 401);
        }

        $utilisateur->forceFill(['date_derniere_connexion' => now()])->save();
        $token = $utilisateur->createToken($request->input('device_name', 'social'))->plainTextToken;
        $this->auditLogger->connexion($utilisateur);

        $relation = match ($utilisateur->role) {
            'etudiant' => 'profilEtudiant',
            'diplome' => 'profilDiplome',
            'admin_etablissement', 'super_admin' => 'profilAdmin',
            default => 'profilLyceen',
        };

        return response()->json([
            'access_token' => $token,
            'token_type' => 'Bearer',
            // Compte créé avec le service : proposer de choisir un mot de passe Ndimbeul.
            'doit_choisir_mot_de_passe' => ! $utilisateur->mot_de_passe_choisi,
            'utilisateur' => new UtilisateurResource($utilisateur->load($relation)),
        ]);
    }

    /**
     * POST /profile/mot-de-passe {mot_de_passe, mot_de_passe_confirmation} — l'utilisateur
     * choisit son mot de passe Ndimbeul (après une 1re connexion Google/Facebook/Microsoft),
     * pour se connecter aussi avec son email et ce mot de passe.
     */
    public function choisirMotDePasse(Request $request): JsonResponse
    {
        $request->validate(
            ['mot_de_passe' => \App\Http\Requests\Auth\RegisterRequest::reglesMotDePasse()],
            \App\Http\Requests\Auth\RegisterRequest::messagesMotDePasse(),
        );

        $request->user()->forceFill([
            'mot_de_passe' => Hash::make($request->input('mot_de_passe')),
            'mot_de_passe_choisi' => true,
        ])->save();

        return response()->json(['message' => 'Mot de passe enregistré.']);
    }

    private function verifierFournisseur(string $fournisseur): void
    {
        abort_unless(
            in_array($fournisseur, self::FOURNISSEURS, true) && filled(config("services.$fournisseur.client_id")),
            404,
        );
    }

    /** [prénom, nom] à partir du profil du service (prénom / nom fournis, sinon nom complet). */
    private function decouperNom($profil): array
    {
        $brut = $profil->getRaw() ?? [];
        $prenom = $brut['given_name'] ?? $brut['first_name'] ?? $brut['givenName'] ?? null;
        $nom = $brut['family_name'] ?? $brut['last_name'] ?? $brut['surname'] ?? null;
        if (! $prenom || ! $nom) {
            $morceaux = preg_split('/\s+/', trim((string) ($profil->getName() ?: $profil->getNickname() ?: 'Utilisateur')));
            $prenom = $prenom ?: array_shift($morceaux);
            $nom = $nom ?: (implode(' ', $morceaux) ?: '-');
        }

        return [Str::limit($prenom, 100, ''), Str::limit($nom, 100, '')];
    }

    /** Retour vers l'application Flutter (route #/connexion-sociale), avec le code ou l'erreur. */
    private function versApplication(array $parametres): RedirectResponse
    {
        $base = rtrim((string) config('services.frontend.url'), '/');

        return redirect()->away($base.'/#/connexion-sociale?'.http_build_query($parametres));
    }
}
