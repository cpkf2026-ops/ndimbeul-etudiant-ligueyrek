<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

/**
 * Statut public/privé : NULL quand il n'a pas pu être vérifié (source officielle ANAQ-Sup / MESRI
 * ou mention explicite de l'établissement). On n'affiche jamais un statut deviné.
 */
return new class extends Migration
{
    public function up(): void
    {
        if (DB::getDriverName() === 'pgsql') {
            DB::statement('ALTER TABLE universites ALTER COLUMN type DROP NOT NULL');
        } elseif (DB::getDriverName() === 'sqlite') {
            Schema::table('universites', function ($table) {
                $table->enum('type', ['public', 'prive'])->nullable()->default(null)->change();
            });
        } else {
            DB::statement("ALTER TABLE universites MODIFY type ENUM('public','prive') NULL DEFAULT NULL");
        }
    }

    public function down(): void
    {
        DB::statement("UPDATE universites SET type='public' WHERE type IS NULL");
        if (DB::getDriverName() === 'pgsql') {
            DB::statement('ALTER TABLE universites ALTER COLUMN type SET NOT NULL');
        } elseif (DB::getDriverName() === 'sqlite') {
            Schema::table('universites', function ($table) {
                $table->enum('type', ['public', 'prive'])->change();
            });
        } else {
            DB::statement("ALTER TABLE universites MODIFY type ENUM('public','prive') NOT NULL");
        }
    }
};
