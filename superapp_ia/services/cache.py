"""
Cache Redis des réponses fréquentes (chatbot : 24 h, orientation : 7 jours).

Le cache est une OPTIMISATION, pas une dépendance : si Redis est arrêté, les
lectures renvoient None et les écritures sont ignorées (avec un avertissement
dans les logs), et le service continue de répondre normalement, juste moins vite.
"""
import hashlib
import logging
import re
import time
import unicodedata

from django.core.cache import cache

logger = logging.getLogger(__name__)


def normaliser_texte(texte):
    """'  Quelles sont les DATES du Bac ?! ' -> 'quelles sont les dates du bac'.
    Deux questions qui ne diffèrent que par la casse, les accents ou la ponctuation
    partagent ainsi la même entrée de cache."""
    texte = unicodedata.normalize('NFKD', str(texte or '')).encode('ascii', 'ignore').decode('ascii')
    texte = re.sub(r'[^\w\s]', ' ', texte.lower())
    return ' '.join(texte.split())


def cle(espace, *parties):
    """Clé courte et stable : 'ia:chat:<sha256 des parties normalisées>'."""
    brut = '|'.join(normaliser_texte(p) for p in parties)
    return f'ia:{espace}:{hashlib.sha256(brut.encode("utf-8")).hexdigest()}'


# Coupe-circuit : après un échec, Redis n'est plus interrogé pendant PAUSE_SECONDES. Sans
# cela, CHAQUE lecture attendait le délai de connexion (~2 s) : 4 à 8 s perdues par question
# du chat quand Redis est arrêté.
PAUSE_SECONDES = 60
_redis_en_pause_jusqu_a = 0.0


def _en_pause():
    return time.monotonic() < _redis_en_pause_jusqu_a


def _mettre_en_pause(exc, action):
    global _redis_en_pause_jusqu_a
    _redis_en_pause_jusqu_a = time.monotonic() + PAUSE_SECONDES
    logger.warning('Cache Redis indisponible (%s ignorée, pause de %d s) : %s', action, PAUSE_SECONDES, exc)


def lire(cle_cache):
    if _en_pause():
        return None
    try:
        return cache.get(cle_cache)
    except Exception as exc:  # Redis arrêté ou injoignable
        _mettre_en_pause(exc, 'lecture')
        return None


def ecrire(cle_cache, valeur, ttl_secondes):
    if _en_pause():
        return
    try:
        cache.set(cle_cache, valeur, ttl_secondes)
    except Exception as exc:
        _mettre_en_pause(exc, 'écriture')


def disponible():
    """Vrai si Redis répond (endpoint de santé)."""
    try:
        cache.set('ia:sante', 'ok', 10)
        return cache.get('ia:sante') == 'ok'
    except Exception:
        return False
