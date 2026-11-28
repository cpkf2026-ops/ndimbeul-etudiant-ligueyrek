"""
Copie établissements, formations, actualités, offres et images de la base du PC vers la
base en ligne (Neon) : `python manage.py publier_en_ligne`. `--essai` calcule tout sans
rien écrire. Fait aussi automatiquement après chaque passage de veille (veille/tasks.py).
"""
import time

from django.core.management.base import BaseCommand

from veille import publication


class Command(BaseCommand):
    help = 'Publie sur le site en ligne (Neon) les données et images de la veille.'

    def add_arguments(self, parser):
        parser.add_argument('--essai', action='store_true',
                            help='Tout calculer puis annuler : rien n\'est écrit en ligne.')

    def handle(self, *args, **options):
        debut = time.monotonic()
        stats = publication.publier_en_ligne(essai=options['essai'])
        for cle, valeur in stats.items():
            self.stdout.write(f'  {cle:16} {valeur}')
        self.stdout.write(self.style.SUCCESS(f'Terminé en {time.monotonic() - debut:.0f} s'))
