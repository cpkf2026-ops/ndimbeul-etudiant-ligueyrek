"""
Publication EN LIGNE (base Neon de Render) de ce que la veille trouve sur ce PC.

La veille tourne sur le PC (Ollama local) et écrit dans la base MySQL locale. Le site en
ligne lit une AUTRE base (Neon, PostgreSQL) : sans cette publication, il ne voyait ni les
établissements trouvés par la veille, ni leurs formations, ni les actualités et offres.
Après chaque passage de veille (voir veille/tasks.py) — ou à la main :
`python manage.py publier_en_ligne [--essai]` — on copie dans Neon :
  - établissements (rapprochés par `code_unique`, le sigle : ceux déjà en ligne gardent
    leur identifiant), puis formations, logements, bourses, frais (rattachés au bon
    établissement en ligne) ;
  - actualités et offres (insertion ou mise à jour, par identifiant) ;
  - les images téléchargées (logos, images d'actualités) dans la table `medias`, car le
    disque de Render est effacé à chaque redémarrage.

Réglages (.env du PC, jamais dans le code) : NEON_DB_HOST, NEON_DB_NAME, NEON_DB_USER,
NEON_DB_PASSWORD (mêmes valeurs que DB_* du service Laravel sur Render). Sans NEON_DB_HOST,
la publication est simplement désactivée.
"""
import json
import logging
import mimetypes
import os
from pathlib import Path

from django.conf import settings
from django.db import connection

logger = logging.getLogger(__name__)

# Ordre important : les établissements d'abord (les autres tables y sont rattachées).
#   cle      : colonne de rapprochement (sinon l'identifiant `id`)
#   rattache : colonnes qui pointent vers un établissement (identifiant à traduire)
#   vide     : colonnes vidées (pointent vers des comptes du PC, absents en ligne)
TABLES = [
    ('universites', {'cle': 'code_unique'}),
    ('formations', {'rattache': {'universite_id'}}),
    ('logements', {'rattache': {'universite_id'}}),
    ('bourses', {'rattache': {'universite_id'}}),
    ('frais_scolarite', {'rattache': {'universite_id'}}),
    ('actualites', {'vide': {'auteur_id'}}),
    ('offres_emploi', {}),
]
TAILLE_LOT = 200
DOSSIER_PUBLIC = Path(settings.BASE_DIR).parent / 'backend' / 'storage' / 'app' / 'public'


def configuree():
    return bool(os.getenv('NEON_DB_HOST'))


def _connexion_neon():
    import psycopg

    return psycopg.connect(
        host=os.getenv('NEON_DB_HOST'), dbname=os.getenv('NEON_DB_NAME', 'neondb'),
        user=os.getenv('NEON_DB_USER', 'neondb_owner'), password=os.getenv('NEON_DB_PASSWORD', ''),
        port=os.getenv('NEON_DB_PORT', '5432'), sslmode='require', connect_timeout=15,
    )


def _colonnes_distantes(cur, table):
    cur.execute(
        "SELECT column_name, data_type FROM information_schema.columns "
        "WHERE table_schema = 'public' AND table_name = %s", (table,))
    return dict(cur.fetchall())


def _colonnes_locales(table):
    with connection.cursor() as cur:
        return [c.name for c in connection.introspection.get_table_description(cur, table)]


def _convertir(valeur, type_distant):
    if valeur is None:
        return None
    if type_distant == 'boolean':
        return bool(valeur)
    if type_distant in ('json', 'jsonb') and not isinstance(valeur, str):
        return json.dumps(valeur, ensure_ascii=False)
    return valeur


def _publier_table(cur, table, options, ids_etablissements):
    """Insère ou met à jour les lignes de `table`. Retourne (publiées, ignorées, colonnes)."""
    distantes = _colonnes_distantes(cur, table)
    if not distantes:
        raise RuntimeError(f'table {table} absente en ligne (migrations Laravel pas encore passées ?)')
    colonnes = [c for c in _colonnes_locales(table) if c in distantes]
    cle = options.get('cle', 'id')
    rattache, vide = options.get('rattache', set()), options.get('vide', set())
    liste = ', '.join(f'"{c}"' for c in colonnes)
    marques = ', '.join(['%s'] * len(colonnes))
    # L'identifiant d'une ligne déjà en ligne ne change jamais (favoris, profils admins…).
    maj = ', '.join(f'"{c}" = EXCLUDED."{c}"' for c in colonnes if c not in ('id', cle))
    requete = (f'INSERT INTO {table} ({liste}) VALUES ({marques}) '
               f'ON CONFLICT ("{cle}") DO UPDATE SET {maj}')

    with connection.cursor() as local:
        local.execute(f'SELECT {", ".join(colonnes)} FROM {table}')
        lignes = local.fetchall()
    i_id = colonnes.index('id')

    def preparer(ligne):
        valeurs = []
        for c, v in zip(colonnes, ligne):
            if c in vide:
                v = None
            elif c in rattache and v is not None:
                v = ids_etablissements.get(str(v), v)
            valeurs.append(_convertir(v, distantes[c]))
        return valeurs

    publiees, ignorees = 0, 0
    # Par lots (un seul aller-retour réseau pour TAILLE_LOT lignes) ; si un lot échoue,
    # on le rejoue ligne par ligne pour n'écarter que la ligne fautive.
    for debut in range(0, len(lignes), TAILLE_LOT):
        lot = lignes[debut:debut + TAILLE_LOT]
        cur.execute('SAVEPOINT lot')
        try:
            cur.executemany(requete, [preparer(l) for l in lot])
            publiees += len(lot)
            continue
        except Exception:  # noqa: BLE001
            cur.execute('ROLLBACK TO SAVEPOINT lot')
        for ligne in lot:
            cur.execute('SAVEPOINT ligne')
            try:
                cur.execute(requete, preparer(ligne))
                publiees += 1
            except Exception as exc:  # noqa: BLE001 — doublon d'une autre ligne, valeur refusée…
                cur.execute('ROLLBACK TO SAVEPOINT ligne')
                ignorees += 1
                logger.info('Publication %s : ligne %s ignorée (%s)', table, ligne[i_id], exc)

    if table == 'universites':
        # Identifiant EN LIGNE de chaque établissement (ceux qui y étaient déjà gardent le
        # leur), pour y rattacher formations, logements, bourses et frais.
        locaux = {str(l[colonnes.index(cle)]): str(l[i_id]) for l in lignes}
        cur.execute(f'SELECT "{cle}", id FROM universites')
        for code, id_en_ligne in cur.fetchall():
            if code in locaux:
                ids_etablissements[locaux[code]] = str(id_en_ligne)
    return publiees, ignorees, colonnes


def _images_a_publier(table):
    with connection.cursor() as local:
        local.execute(f"SELECT DISTINCT image_url FROM {table} WHERE image_url LIKE '/storage/%%'")
        return [r[0][len('/storage/'):] for r in local.fetchall()]


def _publier_images(cur, chemins):
    if not chemins:
        return 0
    cur.execute('SELECT chemin FROM medias WHERE chemin = ANY(%s)', (chemins,))
    deja = {r[0] for r in cur.fetchall()}
    envoyees = 0
    for chemin in chemins:
        fichier = DOSSIER_PUBLIC / chemin
        if chemin in deja or not fichier.is_file():
            continue
        type_mime = mimetypes.guess_type(fichier.name)[0] or 'application/octet-stream'
        cur.execute(
            'INSERT INTO medias (chemin, type_mime, contenu, created_at, updated_at) '
            'VALUES (%s, %s, %s, NOW(), NOW()) ON CONFLICT (chemin) DO NOTHING',
            (chemin, type_mime, fichier.read_bytes()))
        envoyees += 1
    return envoyees


def publier_en_ligne(essai=False):
    """Copie établissements, formations, actualités, offres et images vers Neon.
    `essai=True` : tout est calculé puis ANNULÉ (rien n'est écrit en ligne)."""
    if not configuree():
        return {'mode': 'desactive', 'raison': 'NEON_DB_HOST absent du .env'}
    stats = {'mode': 'essai (rien écrit)' if essai else 'publie'}
    ids_etablissements = {}
    with _connexion_neon() as neon, neon.cursor() as cur:
        cur.execute("SELECT to_regclass('public.medias') IS NOT NULL")
        medias_ok = cur.fetchone()[0]
        for table, options in TABLES:
            publiees, ignorees, colonnes = _publier_table(cur, table, options, ids_etablissements)
            stats[table] = {'publiees': publiees, 'ignorees': ignorees}
            if 'image_url' in colonnes:
                chemins = _images_a_publier(table)
                stats[table]['images'] = (_publier_images(cur, chemins) if medias_ok
                                          else f'{len(chemins)} en attente (table medias pas encore en ligne)')
        if essai:
            neon.rollback()
        else:
            neon.commit()
    logger.info('Publication en ligne : %s', stats)
    return stats
