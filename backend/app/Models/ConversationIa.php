<?php

namespace App\Models;

use App\Models\Concerns\HasUuid;
use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

class ConversationIa extends Model
{
    use HasFactory, HasUuid;

    protected $table = 'conversations_ia';

    protected $fillable = ['utilisateur_id', 'messages', 'date_derniere_activite'];

    protected function casts(): array
    {
        return [
            'messages' => 'array',
            'date_derniere_activite' => 'datetime',
        ];
    }

    public function utilisateur(): BelongsTo
    {
        return $this->belongsTo(Utilisateur::class, 'utilisateur_id');
    }

    /**
     * Réponse du chat reçue en flux SSE (« : reponse en preparation », « data: {"token": …} »,
     * « data: {"done": true, "sources": …} ») -> [texte lisible, sources]. Sans ligne « data: »,
     * le contenu est rendu tel quel (déjà du texte). Sert à l'enregistrement ET à la lecture
     * de l'historique : des réponses avaient été enregistrées brutes et s'affichaient en code.
     *
     * @return array{0: string, 1: array}
     */
    public static function texteDepuisFluxSse(string $brut): array
    {
        if (! preg_match('/^data:\s*\{/m', $brut)) {
            return [$brut, []];
        }
        $texte = '';
        $sources = [];
        $erreur = null;
        foreach (preg_split('/\r?\n/', $brut) as $ligne) {
            if (! str_starts_with($ligne, 'data:')) {
                continue; // commentaires SSE (« : reponse en preparation »…) et lignes vides
            }
            $donnees = json_decode(trim(substr($ligne, 5)), true);
            if (! is_array($donnees)) {
                continue;
            }
            $texte .= (string) ($donnees['token'] ?? '');
            if (! empty($donnees['sources']) && is_array($donnees['sources'])) {
                $sources = $donnees['sources'];
            }
            $erreur ??= $donnees['error'] ?? null;
        }

        return [trim($texte) !== '' ? $texte : (string) ($erreur ?? ''), $sources];
    }

    public function ajouterMessage(string $role, string $contenu, array $sources = []): void
    {
        $messages = $this->messages ?? [];
        $messages[] = [
            'role' => $role,
            'contenu' => $contenu,
            'sources' => $sources,
            'date' => now()->toIso8601String(),
        ];

        $this->update([
            'messages' => $messages,
            'date_derniere_activite' => now(),
        ]);
    }

    public function obtenirContexte(int $n = 10): array
    {
        return collect($this->messages ?? [])->take(-$n)->values()->all();
    }
}
