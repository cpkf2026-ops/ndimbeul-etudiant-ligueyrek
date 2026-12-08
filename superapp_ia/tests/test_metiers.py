"""Pertinence par métier : « business analyst » ne doit plus ramener tout le domaine
Gestion / management / RH (retour du 08/12/2026)."""
import uuid

from django.core.cache import cache as cache_django
from django.test import SimpleTestCase, TestCase

from ia import agent, chatbot
from recommandations import metiers
from recommandations.models import Formation
from veille.models import Universite


class AnalyseDemandeTests(SimpleTestCase):
    def test_metier_connu(self):
        a = metiers.analyser('business analyst')
        self.assertEqual(a.mode, 'metier')
        self.assertTrue(metiers.correspond(a, 'Master en Informatique de gestion'))
        self.assertFalse(metiers.correspond(a, 'Master en Gestion des Ressources Humaines'))
        self.assertFalse(metiers.correspond(a, 'Management des organisations'))

    def test_debouches_qui_citent_le_metier(self):
        a = metiers.analyser('business analyst')
        self.assertTrue(metiers.correspond(a, 'Master Finance', 'Débouchés : business analyst, consultant'))

    def test_domaine_large_inchange(self):
        self.assertEqual(metiers.analyser('informatique').mode, 'domaine')
        self.assertEqual(metiers.analyser('droit').mode, 'domaine')

    def test_specialite_inconnue_tous_les_mots_requis(self):
        a = metiers.analyser('analyste qualité')
        self.assertEqual(a.mode, 'precis')
        self.assertFalse(metiers.correspond(a, 'Licence Qualité, Hygiène, Sécurité'))
        self.assertTrue(metiers.correspond(a, 'Analyse et contrôle qualité'))

    def test_phrase_entiere_seul_un_metier_connu_compte(self):
        self.assertEqual(metiers.analyser('je cherche une bonne école à Thiès', mode_precis=False).mode, 'domaine')
        self.assertEqual(metiers.analyser('formations pour business analyst', mode_precis=False).mode, 'metier')


class OutilsPrecisTests(TestCase):
    def setUp(self):
        cache_django.clear()
        self.isae = Universite.objects.create(nom='ISAE Thiès', code_unique='ISAE', type='prive', region='Thiès',
                                              commune='Thiès', statut_actif=True)
        self.rh = Universite.objects.create(nom='École RH Dakar', code_unique='ERH', type='prive', region='Dakar',
                                            commune='Dakar', statut_actif=True)
        for u, intitule, domaine in [
            (self.isae, 'Licence en Informatique de gestion', 'Informatique'),
            (self.rh, 'Master en Gestion des Ressources Humaines', 'Gestion'),
            (self.rh, 'Master Management et business', 'Gestion'),
        ]:
            Formation.objects.create(id=str(uuid.uuid4()), universite_id=u.id, intitule=intitule,
                                     domaine=domaine, niveau='master')

    def test_etablissements_business_analyst_sans_rh(self):
        r = agent.chercher_etablissements(domaine='business analyst')
        self.assertEqual([e['nom'] for e in r['etablissements']], ['ISAE Thiès'])
        self.assertIn('Licence en Informatique de gestion', r['etablissements'][0]['formations_en_lien'])

    def test_formations_business_analyst_sans_rh(self):
        r = agent.chercher_formations(mot_cle='business analyst')
        intitules = [f['intitule'] for f in r['formations_en_lien']]
        self.assertEqual(intitules, ['Licence en Informatique de gestion'])

    def test_aucune_correspondance_dite_honnetement(self):
        Formation.objects.filter(universite_id=self.isae.id).delete()
        r = agent.chercher_etablissements(domaine='business analyst')
        self.assertTrue(r['aucune_correspondance_directe'])
        self.assertEqual(r['total'], 0)
        self.assertIn('aucune formation en lien direct', r['message'])

    def test_chatbot_local_meme_precision(self):
        r = chatbot._etablissements_pour_un_domaine('formations pour devenir business analyst')
        self.assertIn('ISAE Thiès', r['reponse'])
        self.assertNotIn('École RH', r['reponse'])
