<?php

return [

    /*
    |--------------------------------------------------------------------------
    | Service Django IA (interne, jamais exposé à Flutter — CDC §9)
    |--------------------------------------------------------------------------
    */
    'django_ia' => [
        'base_url' => env('DJANGO_IA_BASE_URL', 'http://django-ia:8000'),
        'internal_key' => env('DJANGO_IA_INTERNAL_KEY'),
        'timeout' => env('DJANGO_IA_TIMEOUT', 30),
    ],

    /*
    |--------------------------------------------------------------------------
    | Frontend Flutter (pour les deep-links, ex. réinitialisation mot de passe)
    |--------------------------------------------------------------------------
    */
    'frontend' => [
        'reset_password_url' => env('FRONTEND_RESET_PASSWORD_URL', 'https://app.superapp.sn/reset-password'),
        // Adresse de l'application Flutter : retour après « Continuer avec Google… ».
        'url' => env('FRONTEND_URL', 'http://localhost:8000/app/'),
    ],

    /*
    |--------------------------------------------------------------------------
    | Connexion avec Google / Facebook / Microsoft (Laravel Socialite)
    |--------------------------------------------------------------------------
    | Un service sans identifiant (CLIENT_ID vide) est simplement désactivé : son bouton
    | n'apparaît pas dans l'application (voir SocialAuthController::fournisseurs).
    | Adresse de retour à déclarer chez chaque service :
    |   {APP_URL}/api/v1/auth/social/{google|facebook|microsoft}/retour
    */
    'google' => [
        'client_id' => env('GOOGLE_CLIENT_ID'),
        'client_secret' => env('GOOGLE_CLIENT_SECRET'),
        'redirect' => env('APP_URL').'/api/v1/auth/social/google/retour',
    ],

    'facebook' => [
        'client_id' => env('FACEBOOK_CLIENT_ID'),
        'client_secret' => env('FACEBOOK_CLIENT_SECRET'),
        'redirect' => env('APP_URL').'/api/v1/auth/social/facebook/retour',
    ],

    'microsoft' => [
        'client_id' => env('MICROSOFT_CLIENT_ID'),
        'client_secret' => env('MICROSOFT_CLIENT_SECRET'),
        'redirect' => env('APP_URL').'/api/v1/auth/social/microsoft/retour',
        // « common » : comptes personnels (Outlook, Hotmail, Live) ET comptes d'école/d'entreprise.
        'tenant' => env('MICROSOFT_TENANT', 'common'),
    ],

    'postmark' => [
        'token' => env('POSTMARK_TOKEN'),
    ],

    'resend' => [
        'key' => env('RESEND_KEY'),
    ],

    'ses' => [
        'key' => env('AWS_ACCESS_KEY_ID'),
        'secret' => env('AWS_SECRET_ACCESS_KEY'),
        'region' => env('AWS_DEFAULT_REGION', 'us-east-1'),
    ],

];
