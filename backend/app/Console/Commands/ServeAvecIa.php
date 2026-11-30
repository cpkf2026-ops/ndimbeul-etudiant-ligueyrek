<?php

namespace App\Console\Commands;

use Illuminate\Foundation\Console\ServeCommand;
use Symfony\Component\Console\Attribute\AsCommand;
use Symfony\Component\Process\Process;

/**
 * `php artisan serve` sur le PC : démarre AUSSI le service IA Django (chat, recommandations)
 * s'il ne tourne pas déjà, puis lance Laravel comme d'habitude. Une seule commande pour avoir
 * le site complet sur http://localhost:8000/app/.
 *
 * Seulement en local (APP_ENV=local) : sur Render, le service IA est un service à part et
 * `php artisan serve` se comporte exactement comme la commande d'origine de Laravel.
 * La veille automatique (Celery + Ollama, lourde pour le PC) reste à part :
 * superapp_ia/demarrer_veille.bat.
 */
#[AsCommand(name: 'serve')]
class ServeAvecIa extends ServeCommand
{
    /** Garde le processus Django vivant tant que Laravel tourne. */
    private ?Process $serviceIa = null;

    public function handle()
    {
        if ($this->laravel->environment('local')) {
            $this->demarrerServiceIa();
        }

        return parent::handle();
    }

    private function demarrerServiceIa(): void
    {
        $url = parse_url((string) config('services.django_ia.base_url'));
        $hote = $url['host'] ?? '127.0.0.1';
        $port = (int) ($url['port'] ?? 8001);

        if (! in_array($hote, ['127.0.0.1', 'localhost'], true)) {
            return; // service IA distant (ex. Render) : rien à lancer sur ce PC
        }
        if ($this->portOuvert($hote, $port)) {
            $this->components->info("Service IA déjà lancé sur le port $port.");

            return;
        }

        $dossier = realpath(base_path('../superapp_ia'));
        $python = $dossier ? collect([
            $dossier.'/venv/Scripts/python.exe', // Windows
            $dossier.'/venv/bin/python',          // Linux / macOS
        ])->first(fn ($chemin) => is_file($chemin)) : null;

        if (! $python) {
            $this->components->warn('Service IA non lancé : superapp_ia/venv introuvable (chat et recommandations indisponibles).');

            return;
        }

        @mkdir($dossier.'/logs', 0775, true);
        $journal = $dossier.'/logs/django_serve.log';

        $this->serviceIa = new Process(
            [$python, 'manage.py', 'runserver', (string) $port, '--noreload'],
            $dossier,
            ['PYTHONIOENCODING' => 'utf-8'],
        );
        $this->serviceIa->setTimeout(null);
        $this->serviceIa->start(function ($type, $sortie) use ($journal) {
            file_put_contents($journal, $sortie, FILE_APPEND);
        });

        // Attente du démarrage (quelques secondes) pour que la 1re question au chat marche.
        for ($i = 0; $i < 40 && ! $this->portOuvert($hote, $port); $i++) {
            if (! $this->serviceIa->isRunning()) {
                $this->components->error("Le service IA s'est arrêté au démarrage : voir superapp_ia/logs/django_serve.log");

                return;
            }
            usleep(500_000);
        }

        $this->components->info($this->portOuvert($hote, $port)
            ? "Service IA lancé sur http://$hote:$port (journal : superapp_ia/logs/django_serve.log)."
            : 'Service IA en cours de démarrage (journal : superapp_ia/logs/django_serve.log).');
    }

    private function portOuvert(string $hote, int $port): bool
    {
        $connexion = @fsockopen($hote, $port, $code, $message, 0.5);
        if ($connexion) {
            fclose($connexion);

            return true;
        }

        return false;
    }
}
