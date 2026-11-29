<?php

namespace App\Services;

use Illuminate\Http\Client\PendingRequest;
use Illuminate\Http\Client\Response;
use Illuminate\Support\Facades\Http;
use RuntimeException;

/**
 * Client HTTP interne Laravel -> Django (§9 CDC : "Communication API REST Flutter ↔ Laravel
 * (Sanctum JWT) ↔ Django IA"). Django n'est JAMAIS exposé directement à Flutter : tous les appels
 * transitent par ce service, qui ajoute l'en-tête d'authentification inter-services X-Service-Token
 * (valeur DJANGO_IA_INTERNAL_KEY, identique à LARAVEL_SHARED_TOKEN côté superapp_ia/.env).
 *
 * Routes du service IA (voir superapp_ia/API_IA.md pour les exemples JSON) :
 *   POST /api/ia/orientation/   GET /api/ia/opportunites/   GET /api/ia/actualites/
 *   POST /api/ia/chat/          POST /api/ia/chat/stream/   GET /api/ia/sante/
 */
class DjangoAiClient
{
    private string $baseUrl;
    private string $internalKey;
    private int $timeout;

    public function __construct()
    {
        $this->baseUrl = rtrim((string) config('services.django_ia.base_url'), '/');
        $this->internalKey = (string) config('services.django_ia.internal_key');
        $this->timeout = (int) config('services.django_ia.timeout', 30);

        if (empty($this->baseUrl) || empty($this->internalKey)) {
            throw new RuntimeException(
                'Configuration Django IA manquante : vérifier DJANGO_IA_BASE_URL et DJANGO_IA_INTERNAL_KEY dans .env'
            );
        }
    }

    /**
     * Hébergement gratuit (Render) : le service IA s'endort après ~15 min sans requête. Pendant
     * son réveil (~20 à 50 s), Render répond 502/503/504 ou une page HTML au lieu de la réponse.
     * On réessaie alors au lieu de renvoyer ce « vide » à l'application (bulle de chat vide).
     */
    private const REVEIL_ESSAIS = 10;
    private const REVEIL_PAUSE_MS = 7000;

    public static function estEnReveil(Response $reponse): bool
    {
        return in_array($reponse->status(), [502, 503, 504], true)
            || ($reponse->successful() && str_contains((string) $reponse->header('Content-Type'), 'text/html'));
    }

    private function client(): PendingRequest
    {
        return Http::baseUrl($this->baseUrl)
            ->withHeaders(['X-Service-Token' => $this->internalKey])
            ->timeout($this->timeout)
            ->acceptJson()
            // 502/503/504 pendant le réveil : nouvel essai (la dernière réponse est rendue
            // telle quelle, sans exception, si le service ne se réveille pas).
            ->retry(self::REVEIL_ESSAIS, self::REVEIL_PAUSE_MS, function ($exception) {
                $reponse = $exception->response ?? null;

                return $exception instanceof \Illuminate\Http\Client\ConnectionException
                    || ($reponse instanceof Response && in_array($reponse->status(), [502, 504], true));
            }, throw: false);
    }

    /**
     * Réveille le service IA (hébergement gratuit endormi) sans attendre sa réponse : la
     * requête suffit à lancer son démarrage. Appelé à l'ouverture de l'application.
     */
    public function reveiller(): void
    {
        try {
            Http::baseUrl($this->baseUrl)
                ->withHeaders(['X-Service-Token' => $this->internalKey])
                ->timeout(3)
                ->get('/internal/health');
        } catch (\Throwable) {
            // délai dépassé = le service est en train de démarrer : c'est le but.
        }
    }

    public function chat(array $payload): Response
    {
        return $this->client()->post('/internal/chat', $payload);
    }

    /**
     * Variante streaming SSE : on ouvre la connexion et on relaie le flux
     * brut à Flutter sans attendre la réponse complète (voir AiProxyController).
     */
    /**
     * Réveil du service IA pour le chat : jusqu'à REVEIL_CHAT_SECONDES d'essais. Sur l'offre
     * gratuite (0,1 processeur), un réveil peut dépasser une minute : 70 s ne suffisaient pas.
     * $patienter() est appelé avant chaque nouvel essai : le contrôleur envoie alors une ligne
     * vide au navigateur, sinon l'hébergeur coupe une connexion muette (~100 s).
     */
    private const REVEIL_CHAT_SECONDES = 150;

    public function chatStream(array $payload, ?callable $patienter = null): ?\Psr\Http\Message\StreamInterface
    {
        $limite = microtime(true) + self::REVEIL_CHAT_SECONDES;
        do {
            try {
                $response = Http::baseUrl($this->baseUrl)
                    ->withHeaders(['X-Service-Token' => $this->internalKey])
                    ->withOptions(['stream' => true])
                    // Service endormi : on le sait en 10 s au lieu d'attendre tout le délai.
                    ->connectTimeout(10)
                    ->timeout($this->timeout)
                    ->post('/internal/chat', $payload);
            } catch (\Illuminate\Http\Client\ConnectionException) {
                $response = null;
            }

            if ($response !== null && ! self::estEnReveil($response) && $response->successful()) {
                return $response->toPsrResponse()->getBody();
            }
            if ($patienter) {
                $patienter();
            }
            usleep(5_000_000);
        } while (microtime(true) < $limite);

        return null; // le contrôleur envoie alors un message d'erreur lisible
    }

    public function recommendations(array $payload): Response
    {
        return $this->client()->post('/internal/recommendations', $payload);
    }

    public function searchUniversity(array $payload): Response
    {
        return $this->client()->post('/internal/search-university', $payload);
    }

    /**
     * Transmet le CONTENU réel du fichier (pas seulement son chemin) : Laravel et Django
     * tournent dans des conteneurs distincts (architecture Docker du CDC §9), donc un simple
     * chemin de stockage local n'est pas résoluble côté Django. On envoie le fichier en
     * multipart, ce qui fonctionne quel que soit le déploiement (conteneurs séparés ou
     * volume partagé). $metadonnees contient les champs texte (source_id, universite_id, categorie...).
     */
    public function indexDocument(string $cheminAbsolu, string $nomOriginal, array $metadonnees): Response
    {
        // ->attach() bascule le client en multipart ; les champs simples passés ensuite à
        // post($url, $data) sont automatiquement envoyés comme champs texte du même formulaire.
        return Http::baseUrl($this->baseUrl)
            ->withHeaders(['X-Service-Token' => $this->internalKey])
            ->timeout($this->timeout)
            ->attach('document', file_get_contents($cheminAbsolu), $nomOriginal)
            ->post('/internal/documents/index', $metadonnees);
    }

    public function qualityMetrics(): Response
    {
        return $this->client()->get('/internal/quality-metrics');
    }

    // ------------------------------------------------------------------
    // Service IA « Tavily cherche, Mistral rédige » (modules 1 à 4)
    // ------------------------------------------------------------------

    /** Module 1 : {serie_bac, moyenne, passions[], ville?, utilisateur_id?} -> métiers, formations, universités. */
    public function orientation(array $profil): Response
    {
        return $this->client()->post('/api/ia/orientation/', $profil);
    }

    /** Module 2 : $filtres = ['categorie' => 'stage', 'page' => 1, 'par_page' => 20]. */
    public function opportunites(array $filtres = []): Response
    {
        return $this->client()->get('/api/ia/opportunites/', $filtres);
    }

    /** Module 3 : $filtres = ['page' => 1, 'categorie' => 'bourse']. */
    public function actualites(array $filtres = []): Response
    {
        return $this->client()->get('/api/ia/actualites/', $filtres);
    }

    /** Module 4 (JSON) : {message, utilisateur_id?, conversation_id?, profil?, historique?} -> {reponse, sources, temps_ms}. */
    public function chatJson(array $payload): Response
    {
        return $this->client()->post('/api/ia/chat/', $payload);
    }

    /**
     * Back-office : recherche web d'un établissement (proposition à relire). Délai plus
     * long que les autres appels : recherche Tavily + lecture du site officiel.
     */
    public function rechercherEtablissement(string $nom): Response
    {
        return $this->client()->timeout(90)->post('/api/ia/back-office/etablissement/', ['nom' => $nom]);
    }

    /** Back-office : lecture d'un lien d'actualité ou d'offre ($genre = actualite|offre). */
    public function analyserLien(string $url, string $genre): Response
    {
        return $this->client()->timeout(60)->post('/api/ia/back-office/lien/', ['url' => $url, 'genre' => $genre]);
    }

    /** Back-office : enregistre la proposition relue ($genre = etablissement|actualite|offre). */
    public function publier(string $genre, array $donnees): Response
    {
        return $this->client()->timeout(60)->post('/api/ia/back-office/publier/', ['genre' => $genre, 'donnees' => $donnees]);
    }

    /** Dernier passage de chaque veille (heure, trouvés, ajoutés) et prochain passage prévu. */
    public function etatVeille(): Response
    {
        return $this->client()->get('/api/ia/veille/etat/');
    }

    /** État d'Ollama, Redis, base et crédits Tavily restants. */
    public function sante(): Response
    {
        return $this->client()->get('/api/ia/sante/');
    }
}
