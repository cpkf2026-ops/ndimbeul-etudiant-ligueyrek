<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

/**
 * Comptes créés par « Continuer avec Google / Facebook / Microsoft » : le service ne nous
 * transmet jamais le mot de passe de l'utilisateur. Le compte reçoit un mot de passe
 * aléatoire et `mot_de_passe_choisi = false` ; l'application lui propose alors d'en choisir
 * un, pour pouvoir aussi se connecter avec son email et ce mot de passe.
 * Comptes existants : true (ils ont choisi leur mot de passe à l'inscription).
 */
return new class extends Migration
{
    public function up(): void
    {
        Schema::table('utilisateurs', function (Blueprint $table) {
            $table->boolean('mot_de_passe_choisi')->default(true);
        });
    }

    public function down(): void
    {
        Schema::table('utilisateurs', function (Blueprint $table) {
            $table->dropColumn('mot_de_passe_choisi');
        });
    }
};
