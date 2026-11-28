<?php

use App\Http\Middleware\EnsureContentLength;
use App\Http\Middleware\EnsureProfileComplete;
use App\Http\Middleware\EnsureRole;
use Illuminate\Foundation\Application;
use Illuminate\Foundation\Configuration\Exceptions;
use Illuminate\Foundation\Configuration\Middleware;
use Illuminate\Http\Request;

return Application::configure(basePath: dirname(__DIR__))
    ->withRouting(
        web: __DIR__.'/../routes/web.php',
        api: __DIR__.'/../routes/api.php',
        commands: __DIR__.'/../routes/console.php',
        health: '/up',
    )
    ->withMiddleware(function (Middleware $middleware) {
        $middleware->alias([
            'role' => EnsureRole::class,
            'profil.complete' => EnsureProfileComplete::class,
        ]);
        
        $middleware->redirectGuestsTo(fn () => null);

        // Accès public via un tunnel HTTPS (Cloudflare) : on fait confiance à l'en-tête
        // X-Forwarded-Proto pour générer des URLs en https:// (images, médias), sinon le
        // navigateur les bloque (contenu mixte).
        $middleware->trustProxies(at: '*');

        // API stateless : pas de session/CSRF sur /api/* (auth via Sanctum Bearer token).
        $middleware->api(prepend: [
            \Illuminate\Http\Middleware\HandleCors::class,
        ]);
        $middleware->api(append: [
            EnsureContentLength::class,
        ]);
    })
    ->withExceptions(function (Exceptions $exceptions) {
        $exceptions->shouldRenderJsonWhen(function (Request $request, Throwable $e) {
            return $request->is('api/*') || $request->expectsJson();
        });

        $exceptions->render(function (\Illuminate\Validation\ValidationException $e, Request $request) {
            if ($request->is('api/*')) {
                // `message` = le premier motif réel (« Le mot de passe doit contenir… ») :
                // l'application l'affiche tel quel ; « Erreur de validation » seul ne disait
                // pas à l'utilisateur quoi corriger.
                $premier = collect($e->errors())->flatten()->first();

                return response()->json([
                    'message' => $premier ?: 'Erreur de validation.',
                    'errors' => $e->errors(),
                ], 422);
            }
        });

        $exceptions->render(function (\Illuminate\Auth\AuthenticationException $e, Request $request) {
            if ($request->is('api/*')) {
                return response()->json(['message' => 'Non authentifié.'], 401);
            }
        });

        $exceptions->render(function (\Illuminate\Database\Eloquent\ModelNotFoundException $e, Request $request) {
            if ($request->is('api/*')) {
                return response()->json(['message' => 'Ressource introuvable.'], 404);
            }
        });

        $exceptions->render(function (\Illuminate\Auth\Access\AuthorizationException $e, Request $request) {
            if ($request->is('api/*')) {
                return response()->json(['message' => 'Accès refusé.'], 403);
            }
        });
    })->create();
