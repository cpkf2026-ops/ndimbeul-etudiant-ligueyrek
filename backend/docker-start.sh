#!/bin/sh
# Démarrage du conteneur Render.
set -e

# Les variables viennent de Render : pas de config mise en cache.
php artisan config:clear

# Crée / met à jour les tables sur Neon (PostgreSQL).
php artisan migrate --force

# Remplissage initial : seulement si RUN_SEEDERS=true dans Render.
# (Ces deux seeders sont idempotents ; remettre RUN_SEEDERS=false ensuite.)
if [ "$RUN_SEEDERS" = "true" ]; then
    php artisan db:seed --class=EtablissementsSeeder --force
    php artisan db:seed --class=AdminUsersSeeder --force
fi

exec php artisan serve --host=0.0.0.0 --port="${PORT:-10000}"
