<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Models\Formation;
use App\Models\OffreEmploi;
use App\Models\Universite;
use Illuminate\Http\JsonResponse;

/**
 * Chiffres clés de l'accueil (établissements, formations, régions), comptés dans la base :
 * avant, l'application affichait des valeurs écrites en dur (« 1 200 formations ») qui ne
 * correspondaient pas au catalogue réel.
 */
class StatsController extends Controller
{
    public function index(): JsonResponse
    {
        $actives = Universite::query()->where('statut_actif', true);

        return response()->json([
            'data' => [
                'etablissements' => (clone $actives)->count(),
                'formations' => Formation::query()
                    ->whereHas('universite', fn ($q) => $q->where('statut_actif', true))
                    ->count(),
                'regions' => (clone $actives)->whereNotNull('region')->where('region', '!=', '')
                    ->distinct()->count('region'),
                // Offres en cours (non expirées) : chiffre vérifiable, à la place de « 24/7 ».
                'offres' => OffreEmploi::query()->actives()->count(),
            ],
        ]);
    }
}
