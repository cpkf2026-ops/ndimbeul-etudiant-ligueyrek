<?php

namespace Tests\Feature;

use App\Models\OffreEmploi;
use App\Models\Utilisateur;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Str;
use Tests\TestCase;

/**
 * Retours du 08/12/2026 : changement de mot de passe / d'e-mail depuis le Profil
 * (mot de passe actuel exigé) et nouveaux filtres de la liste des offres.
 */
class SecuriteCompteEtFiltresTest extends TestCase
{
    use RefreshDatabase;

    private function utilisateur(): Utilisateur
    {
        return Utilisateur::factory()->create([
            'email' => 'awa@example.sn',
            'mot_de_passe' => Hash::make('Ancien123'),
            'role' => 'etudiant',
            'profil_complete' => true,
        ]);
    }

    public function test_changer_mot_de_passe_avec_le_bon_mot_de_passe_actuel(): void
    {
        $u = $this->utilisateur();
        $autreAppareil = $u->createToken('autre')->plainTextToken;
        $jeton = $u->createToken('ici')->plainTextToken;

        $this->withToken($jeton)->putJson('/api/v1/profile/mot-de-passe', [
            'mot_de_passe_actuel' => 'Ancien123',
            'mot_de_passe' => 'Nouveau456',
            'mot_de_passe_confirmation' => 'Nouveau456',
        ])->assertOk();

        $this->assertTrue(Hash::check('Nouveau456', $u->fresh()->mot_de_passe));
        // L'autre appareil est déconnecté, la session courante reste ouverte.
        $this->assertSame(1, $u->tokens()->count());
        $this->assertNotNull(\Laravel\Sanctum\PersonalAccessToken::findToken($jeton));
        $this->assertNull(\Laravel\Sanctum\PersonalAccessToken::findToken($autreAppareil));
    }

    public function test_mot_de_passe_actuel_incorrect_refuse(): void
    {
        $u = $this->utilisateur();
        $this->actingAs($u, 'sanctum')->putJson('/api/v1/profile/mot-de-passe', [
            'mot_de_passe_actuel' => 'Faux',
            'mot_de_passe' => 'Nouveau456',
            'mot_de_passe_confirmation' => 'Nouveau456',
        ])->assertStatus(422)->assertJsonValidationErrors('mot_de_passe_actuel');

        $this->assertTrue(Hash::check('Ancien123', $u->fresh()->mot_de_passe));
    }

    public function test_confirmation_du_nouveau_mot_de_passe_exigee(): void
    {
        $this->actingAs($this->utilisateur(), 'sanctum')->putJson('/api/v1/profile/mot-de-passe', [
            'mot_de_passe_actuel' => 'Ancien123',
            'mot_de_passe' => 'Nouveau456',
            'mot_de_passe_confirmation' => 'Autre789',
        ])->assertStatus(422)->assertJsonValidationErrors('mot_de_passe');
    }

    public function test_changer_email_double_saisie_et_mot_de_passe(): void
    {
        $u = $this->utilisateur();
        $this->actingAs($u, 'sanctum')->postJson('/api/v1/profile/email', [
            'mot_de_passe_actuel' => 'Ancien123',
            'email' => 'awa.diop@example.sn',
            'email_confirmation' => 'awa.diop@example.sn',
        ])->assertOk()->assertJsonPath('data.email', 'awa.diop@example.sn');

        $this->assertSame('awa.diop@example.sn', $u->fresh()->email);
    }

    public function test_email_refuse_si_confirmation_differente_ou_deja_pris(): void
    {
        $u = $this->utilisateur();
        Utilisateur::factory()->create(['email' => 'pris@example.sn']);

        $this->actingAs($u, 'sanctum')->postJson('/api/v1/profile/email', [
            'mot_de_passe_actuel' => 'Ancien123',
            'email' => 'nouveau@example.sn',
            'email_confirmation' => 'autre@example.sn',
        ])->assertStatus(422)->assertJsonValidationErrors('email');

        $this->actingAs($u, 'sanctum')->postJson('/api/v1/profile/email', [
            'mot_de_passe_actuel' => 'Ancien123',
            'email' => 'pris@example.sn',
            'email_confirmation' => 'pris@example.sn',
        ])->assertStatus(422)->assertJsonValidationErrors('email');

        $this->actingAs($u, 'sanctum')->postJson('/api/v1/profile/email', [
            'mot_de_passe_actuel' => 'Faux',
            'email' => 'libre@example.sn',
            'email_confirmation' => 'libre@example.sn',
        ])->assertStatus(422)->assertJsonValidationErrors('mot_de_passe_actuel');

        $this->assertSame('awa@example.sn', $u->fresh()->email);
    }

    private function offre(array $champs): OffreEmploi
    {
        return OffreEmploi::create(array_merge([
            'intitule' => 'Offre', 'entreprise' => 'Entreprise', 'type' => 'emploi',
            'source_url' => 'https://exemple.sn/'.Str::random(8), 'statut' => 'active',
            'date_indexation' => now(),
        ], $champs));
    }

    public function test_filtres_recherche_region_partielle_et_date(): void
    {
        $this->offre(['intitule' => 'Comptable confirmé', 'region' => 'Dakar-Plateau', 'date_publication' => now()->subDays(2)]);
        $this->offre(['intitule' => 'Développeur web', 'region' => 'Thiès', 'date_publication' => now()->subDays(40)]);

        $this->getJson('/api/v1/jobs?q=comptable')->assertJsonPath('meta.total', 1);
        $this->getJson('/api/v1/jobs?region=Dakar')->assertJsonPath('meta.total', 1);
        $this->getJson('/api/v1/jobs?publie_depuis=7')->assertJsonPath('meta.total', 1)
            ->assertJsonPath('data.0.intitule', 'Comptable confirmé');
        $this->getJson('/api/v1/jobs?per_page=1&page=2')->assertJsonPath('meta.last_page', 2);
    }
}
