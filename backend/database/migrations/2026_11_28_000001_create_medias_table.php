<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

/**
 * Images (actualités, logos) stockées EN BASE pour la production : le disque de Render
 * (offre gratuite) est effacé à chaque redémarrage, les fichiers de storage/app/public y
 * disparaîtraient. La veille IA (PC) y publie les images qu'elle a téléchargées (voir
 * superapp_ia/veille/publication.py) ; MediaController les sert quand le fichier manque.
 */
return new class extends Migration
{
    public function up(): void
    {
        Schema::create('medias', function (Blueprint $table) {
            $table->string('chemin', 255)->primary(); // ex. "actualites/<hash>.jpg"
            $table->string('type_mime', 100);
            $table->binary('contenu');
            $table->timestamps();
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('medias');
    }
};
