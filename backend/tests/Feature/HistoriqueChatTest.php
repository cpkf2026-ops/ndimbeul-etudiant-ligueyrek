<?php

namespace Tests\Feature;

use App\Models\ConversationIa;
use App\Models\Utilisateur;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\Hash;
use Tests\TestCase;

/** L'historique du chat affiche des phrases, jamais le flux technique (« data: {…} »). */
class HistoriqueChatTest extends TestCase
{
    use RefreshDatabase;

    private const FLUX = ": connexion a l'assistant\n\n: reponse en preparation\n\n"
        ."data: {\"token\": \"Salut ! Je suis l'assistant de Ndimbeul Étudiant.\"}\n\n"
        ."data: {\"done\": true, \"conversation_id\": \"x\", \"sources\": [{\"titre\": \"UCAD\", \"url\": \"https://ucad.sn\"}], \"temps_ms\": 490}\n\n";

    public function test_le_flux_est_transforme_en_texte_et_sources(): void
    {
        [$texte, $sources] = ConversationIa::texteDepuisFluxSse(self::FLUX);

        $this->assertSame("Salut ! Je suis l'assistant de Ndimbeul Étudiant.", $texte);
        $this->assertSame('UCAD', $sources[0]['titre']);
        // Un texte normal reste inchangé.
        $this->assertSame(['Bonjour', []], ConversationIa::texteDepuisFluxSse('Bonjour'));
    }

    public function test_une_ancienne_reponse_brute_s_affiche_en_phrase_dans_l_historique(): void
    {
        $u = Utilisateur::create([
            'prenom' => 'Paya', 'nom' => 'Niang', 'email' => 'paya@example.com', 'role' => 'lyceen',
            'mot_de_passe' => Hash::make('secret12'), 'statut' => 'actif', 'profil_complete' => true,
        ]);
        $conversation = ConversationIa::create(['utilisateur_id' => $u->id, 'messages' => [
            ['role' => 'user', 'contenu' => 'cv', 'sources' => []],
            ['role' => 'assistant', 'contenu' => self::FLUX, 'sources' => []], // enregistrée brute
        ]]);

        $reponse = $this->actingAs($u)->getJson("/api/v1/ai/conversations/{$conversation->id}")->assertOk();

        $this->assertSame("Salut ! Je suis l'assistant de Ndimbeul Étudiant.", $reponse->json('data.messages.1.contenu'));
        $this->assertSame('UCAD', $reponse->json('data.messages.1.sources.0.titre'));
        $this->assertStringNotContainsString('data:', $reponse->getContent());
    }
}
