<?php

namespace Tests\Feature;

use App\Models\Utilisateur;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\Hash;
use Laravel\Socialite\Facades\Socialite;
use Laravel\Socialite\Two\User as SocialiteUser;
use Mockery;
use Tests\TestCase;

class ConnexionSocialeTest extends TestCase
{
    use RefreshDatabase;

    protected function setUp(): void
    {
        parent::setUp();
        config([
            'services.google.client_id' => 'id-test',
            'services.google.client_secret' => 'secret-test',
            'services.frontend.url' => 'https://app.test/',
        ]);
    }

    private function simulerGoogle(string $email, array $brut = ['given_name' => 'Awa', 'family_name' => 'Diop']): void
    {
        $profil = (new SocialiteUser())->setRaw($brut)->map(['email' => $email, 'name' => 'Awa Diop']);
        $pilote = Mockery::mock();
        $pilote->shouldReceive('stateless')->andReturnSelf();
        $pilote->shouldReceive('user')->andReturn($profil);
        Socialite::shouldReceive('driver')->with('google')->andReturn($pilote);
    }

    private function codeDepuisRedirection($reponse): string
    {
        $reponse->assertRedirect();
        $url = $reponse->headers->get('Location');
        $this->assertStringStartsWith('https://app.test/#/connexion-sociale?', $url);
        parse_str(parse_url($url, PHP_URL_FRAGMENT) ? explode('?', $url, 2)[1] : '', $params);

        return $params['code'] ?? '';
    }

    public function test_seuls_les_services_configures_sont_proposes(): void
    {
        $this->getJson('/api/v1/auth/social/fournisseurs')->assertOk()->assertExactJson(['data' => ['google']]);
        $this->get('/api/v1/auth/social/facebook/redirection')->assertNotFound();
    }

    public function test_un_nouvel_utilisateur_google_obtient_un_compte_a_completer(): void
    {
        $this->simulerGoogle('awa.diop@gmail.com');

        $code = $this->codeDepuisRedirection($this->get('/api/v1/auth/social/google/retour?code=x'));
        $this->assertNotSame('', $code);

        $this->postJson('/api/v1/auth/social/echange', ['code' => $code])
            ->assertOk()
            ->assertJsonStructure(['access_token', 'utilisateur'])
            ->assertJsonPath('utilisateur.email', 'awa.diop@gmail.com');

        $u = Utilisateur::where('email', 'awa.diop@gmail.com')->firstOrFail();
        $this->assertSame(['Awa', 'Diop'], [$u->prenom, $u->nom]);
        $this->assertFalse((bool) $u->profil_complete);
        $this->assertNull($u->role);
    }

    public function test_un_compte_existant_est_retrouve_par_son_email(): void
    {
        $existant = Utilisateur::create([
            'prenom' => 'Awa', 'nom' => 'Diop', 'email' => 'awa.diop@gmail.com',
            'mot_de_passe' => Hash::make('Secret2026'), 'statut' => 'actif', 'profil_complete' => false,
        ]);
        $this->simulerGoogle('Awa.Diop@gmail.com');

        $code = $this->codeDepuisRedirection($this->get('/api/v1/auth/social/google/retour?code=x'));
        $this->postJson('/api/v1/auth/social/echange', ['code' => $code])->assertOk();

        $this->assertSame(1, Utilisateur::where('email', 'awa.diop@gmail.com')->count());
        $this->assertSame($existant->id, Utilisateur::where('email', 'awa.diop@gmail.com')->value('id'));
    }

    public function test_le_code_ne_sert_qu_une_fois(): void
    {
        $this->simulerGoogle('awa.diop@gmail.com');
        $code = $this->codeDepuisRedirection($this->get('/api/v1/auth/social/google/retour?code=x'));

        $this->postJson('/api/v1/auth/social/echange', ['code' => $code])->assertOk();
        $this->postJson('/api/v1/auth/social/echange', ['code' => $code])->assertUnauthorized();
    }

    public function test_apres_google_on_choisit_un_mot_de_passe_puis_on_se_connecte_avec(): void
    {
        $this->simulerGoogle('awa.diop@gmail.com');
        $code = $this->codeDepuisRedirection($this->get('/api/v1/auth/social/google/retour?code=x'));
        $reponse = $this->postJson('/api/v1/auth/social/echange', ['code' => $code])
            ->assertOk()
            ->assertJsonPath('doit_choisir_mot_de_passe', true);
        $token = $reponse->json('access_token');

        // N'importe quel format : ici des minuscules seulement.
        $this->withToken($token)->postJson('/api/v1/profile/mot-de-passe', [
            'mot_de_passe' => 'monsecret',
            'mot_de_passe_confirmation' => 'monsecret',
        ])->assertOk();

        $this->assertTrue((bool) Utilisateur::where('email', 'awa.diop@gmail.com')->value('mot_de_passe_choisi'));
        $this->app['auth']->forgetGuards();
        $this->postJson('/api/v1/auth/login', ['email' => 'awa.diop@gmail.com', 'mot_de_passe' => 'monsecret'])
            ->assertOk()->assertJsonStructure(['access_token']);
    }

    public function test_un_mot_de_passe_simple_est_accepte_a_l_inscription(): void
    {
        $this->postJson('/api/v1/auth/register', [
            'prenom' => 'Fatou', 'nom' => 'Sarr', 'email' => 'fatou@example.com',
            'mot_de_passe' => 'fatou12', 'mot_de_passe_confirmation' => 'fatou12',
        ])->assertCreated();

        $this->postJson('/api/v1/auth/register', [
            'prenom' => 'Khady', 'nom' => 'G', 'email' => 'khady@example.com',
            'mot_de_passe' => 'abc', 'mot_de_passe_confirmation' => 'abc',
        ])->assertStatus(422)->assertJsonPath('message', 'Le mot de passe doit contenir au moins 6 caractères.');
    }

    public function test_annulation_chez_le_service(): void
    {
        $url = $this->get('/api/v1/auth/social/google/retour?error=access_denied')->headers->get('Location');
        $this->assertStringContainsString('erreur=', $url);
    }
}
