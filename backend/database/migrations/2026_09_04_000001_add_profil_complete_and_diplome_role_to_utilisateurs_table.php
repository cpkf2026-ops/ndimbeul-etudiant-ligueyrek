<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        // `role` doit accepter le statut "diplome" et devenir optionnel : il n'est
        // plus fixé à l'inscription, seulement quand l'utilisateur complète son
        // profil (voir ProfileController::complete()). MySQL n'autorise pas de
        // MODIFY COLUMN portant à la fois sur l'ENUM et la nullabilité via le
        // blueprint Laravel courant ici (pas de doctrine/dbal) : on passe par du
        // SQL brut, cohérent avec le `enum()` d'origine de la migration
        // 2026_01_01_000001_create_utilisateurs_table.
        if (DB::getDriverName() === 'pgsql') {
            // PostgreSQL : l'enum() Laravel = varchar + contrainte CHECK "<table>_<col>_check".
            DB::statement('ALTER TABLE utilisateurs DROP CONSTRAINT IF EXISTS utilisateurs_role_check');
            DB::statement("ALTER TABLE utilisateurs ADD CONSTRAINT utilisateurs_role_check CHECK (role IN ('lyceen', 'etudiant', 'diplome', 'admin_etablissement', 'super_admin'))");
            DB::statement('ALTER TABLE utilisateurs ALTER COLUMN role DROP NOT NULL');
            DB::statement('ALTER TABLE utilisateurs ALTER COLUMN role DROP DEFAULT');
        } elseif (DB::getDriverName() === 'sqlite') {
            // Tests (SQLite en mémoire) : Laravel reconstruit la table.
            Schema::table('utilisateurs', function ($table) {
                $table->enum('role', ['lyceen', 'etudiant', 'diplome', 'admin_etablissement', 'super_admin'])->nullable()->default(null)->change();
            });
        } else {
            DB::statement(
                "ALTER TABLE utilisateurs MODIFY role ENUM('lyceen', 'etudiant', 'diplome', 'admin_etablissement', 'super_admin') NULL DEFAULT NULL"
            );
        }

        Schema::table('utilisateurs', function ($table) {
            $table->boolean('profil_complete')->default(false)->after('role');
        });
    }

    public function down(): void
    {
        Schema::table('utilisateurs', function ($table) {
            $table->dropColumn('profil_complete');
        });

        if (DB::getDriverName() === 'pgsql') {
            DB::statement('ALTER TABLE utilisateurs DROP CONSTRAINT IF EXISTS utilisateurs_role_check');
            DB::statement("ALTER TABLE utilisateurs ADD CONSTRAINT utilisateurs_role_check CHECK (role IN ('lyceen', 'etudiant', 'admin_etablissement', 'super_admin'))");
            DB::statement("ALTER TABLE utilisateurs ALTER COLUMN role SET DEFAULT 'lyceen'");
            DB::statement('ALTER TABLE utilisateurs ALTER COLUMN role SET NOT NULL');
        } elseif (DB::getDriverName() === 'sqlite') {
            Schema::table('utilisateurs', function ($table) {
                $table->enum('role', ['lyceen', 'etudiant', 'admin_etablissement', 'super_admin'])->default('lyceen')->change();
            });
        } else {
            DB::statement(
                "ALTER TABLE utilisateurs MODIFY role ENUM('lyceen', 'etudiant', 'admin_etablissement', 'super_admin') NOT NULL DEFAULT 'lyceen'"
            );
        }
    }
};
