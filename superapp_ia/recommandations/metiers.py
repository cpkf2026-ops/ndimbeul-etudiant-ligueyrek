"""
Précision des recherches par MÉTIER (assistant IA).

Problème corrigé (retour du 08/12/2026) : « formations pour business analyst » renvoyait tout
le domaine « Gestion, management et RH » (le mot « business » y est rangé), donc des masters RH
et management sans lien avec le métier demandé.

Règle : une demande qui nomme un métier ou une spécialité PRÉCISE ne doit ramener que des
formations en lien direct. S'il n'y en a aucune, on le dit au lieu d'élargir en silence.

Trois cas (voir `analyser`) :
  - « metier »  : métier connu ci-dessous -> formations dont l'intitulé ou le domaine contient
                  un des mots-clés du métier (ou dont les débouchés citent le métier) ;
  - « precis »  : demande contenant des mots spécifiques absents du thésaurus des domaines
                  (ex. « génie logiciel ») -> TOUS ces mots doivent figurer dans la formation ;
  - « domaine » : demande large qui ne nomme qu'un domaine (« informatique », « santé ») ->
                  le comportement par domaine (thésaurus) reste valable.

Connaissance générale des filières (quelle formation mène à quel métier), jamais de donnée
sur un établissement : ce que propose une école vient toujours de sa fiche.
Mots-clés SANS accents, en minuscules ; un mot de 5 lettres ou plus vaut aussi comme début
de mot (« comptab » -> comptabilité, comptable).
"""
import re
from dataclasses import dataclass, field

from services.cache import normaliser_texte

from . import domaines as thesaurus

# libellé, déclencheurs (façons de nommer le métier), formations en lien direct, pistes.
METIERS = {
    'business_analyst': (
        'Business analyst',
        ['business analyst', 'business analyste', 'business analysis', 'analyste metier', 'analyste metiers',
         'analyste fonctionnel', 'analyste d affaires'],
        ['business analy', 'informatique de gestion', 'systemes d information', 'systeme d information',
         'systemes d informations', 'miage', 'business intelligence', 'analyse de donnees', 'data analy',
         'science des donnees', 'sciences des donnees', 'data science', 'gestion de projet',
         'management de projet', 'maitrise d ouvrage', 'organisation des systemes'],
        "informatique de gestion, systèmes d'information (MIAGE), business intelligence / analyse de "
        "données, gestion de projet"),
    'data_analyst': (
        'Data analyst / data scientist',
        ['data analyst', 'data analyste', 'data scientist', 'analyste de donnees', 'analyste data',
         'scientifique des donnees', 'data engineer', 'ingenieur data', 'ingenieur de donnees'],
        ['data', 'statisti', 'big data', 'analyse de donnees', 'business intelligence', 'intelligence artificielle',
         'apprentissage automatique', 'machine learning', 'mathematiques appliquees', 'econometr',
         'science des donnees', 'sciences des donnees'],
        "statistique, science des données, intelligence artificielle, mathématiques appliquées"),
    'developpeur': (
        'Développeur / ingénieur logiciel',
        ['developpeur', 'developpeuse', 'programmeur', 'programmeuse', 'ingenieur logiciel',
         'developpeur web', 'developpeur mobile', 'codeur', 'full stack', 'fullstack'],
        ['genie logiciel', 'developpement', 'programm', 'informati', 'logiciel', 'web', 'application',
         'mobile', 'systemes d information'],
        "informatique, génie logiciel, développement web et mobile"),
    'cybersecurite': (
        'Expert en cybersécurité',
        ['cybersecurite', 'pentesteur', 'pentester', 'hacker ethique', 'analyste soc', 'expert securite informatique'],
        ['cybersecur', 'securite informatique', 'securite des systemes', 'securite des reseaux', 'reseau',
         'reseaux', 'telecom'],
        "cybersécurité, réseaux et télécommunications, sécurité des systèmes d'information"),
    'administrateur_reseau': (
        'Administrateur systèmes et réseaux',
        ['administrateur reseau', 'administrateur systeme', 'administrateur systemes', 'technicien reseau',
         'ingenieur reseau', 'ingenieur telecom'],
        ['reseau', 'reseaux', 'telecom', 'systemes et reseaux', 'administration systeme', 'informati'],
        "réseaux et télécommunications, systèmes et réseaux"),
    'comptable': (
        'Comptable / auditeur',
        ['comptable', 'expert comptable', 'auditeur', 'auditrice', 'commissaire aux comptes', 'aide comptable'],
        ['comptab', 'audit', 'controle de gestion', 'expertise comptable', 'finance comptab', 'fiscal'],
        "comptabilité, audit et contrôle de gestion, finance-comptabilité"),
    'controleur_gestion': (
        'Contrôleur de gestion',
        ['controleur de gestion', 'controle de gestion'],
        ['controle de gestion', 'comptab', 'audit', 'finance'],
        "contrôle de gestion, comptabilité, audit, finance"),
    'banquier': (
        'Banque et finance',
        ['banquier', 'chargee de clientele', 'charge de clientele', 'conseiller bancaire', 'analyste financier',
         'trader', 'gestionnaire de patrimoine'],
        ['banque', 'bancaire', 'finance', 'financier', 'financiere', 'assurance', 'microfinance'],
        "banque, finance, assurance"),
    'rh': (
        'Ressources humaines',
        ['ressources humaines', 'gestionnaire rh', 'responsable rh', 'charge rh', 'chargee rh', 'drh',
         'recruteur', 'recruteuse', 'gestionnaire de paie'],
        ['ressources humaines', 'ressource humaine', 'grh', 'rh', 'paie'],
        "gestion des ressources humaines (GRH)"),
    'chef_projet': (
        'Chef de projet',
        ['chef de projet', 'cheffe de projet', 'project manager', 'gestionnaire de projet'],
        ['gestion de projet', 'management de projet', 'ingenierie de projet', 'projet', 'projets'],
        "gestion / management de projet"),
    'marketing_digital': (
        'Marketing digital / community manager',
        ['community manager', 'marketing digital', 'marketeur', 'growth hacker', 'traffic manager',
         'social media manager', 'webmarketeur', 'responsable marketing'],
        ['marketing', 'communication digitale', 'communication numerique', 'reseaux sociaux', 'webmarketing',
         'e marketing', 'digital', 'numerique'],
        "marketing digital, communication numérique"),
    'logisticien': (
        'Logistique / supply chain',
        ['logisticien', 'logisticienne', 'supply chain', 'gestionnaire de stock', 'responsable logistique'],
        ['logisti', 'supply chain', 'chaine logistique', 'transport'],
        "logistique, supply chain, transport"),
    'douanier': (
        'Douane et transit',
        ['douanier', 'douaniere', 'transitaire', 'declarant en douane'],
        ['douane', 'transit', 'commerce international', 'commerce exterieur'],
        "douane, transit, commerce international"),
    'infirmier': (
        'Infirmier / infirmière',
        ['infirmier', 'infirmiere', 'infirmiers', 'infirmieres'],
        ['infirmi', 'soins infirmiers'],
        "sciences infirmières, soins infirmiers"),
    'sage_femme': (
        'Sage-femme',
        ['sage femme', 'sages femmes', 'maieuticien'],
        ['sage femme', 'sages femmes', 'maieuti', 'obstetri'],
        "maïeutique (sage-femme)"),
    'medecin': (
        'Médecin',
        ['medecin', 'docteur en medecine', 'chirurgien', 'chirurgienne'],
        ['medecine', 'chirurg'],
        "médecine"),
    'pharmacien': (
        'Pharmacien',
        ['pharmacien', 'pharmacienne'],
        ['pharmac'],
        "pharmacie"),
    'juriste': (
        'Juriste / avocat',
        ['juriste', 'avocat', 'avocate', 'magistrat', 'notaire', 'huissier'],
        ['droit', 'juridique', 'sciences juridiques'],
        "droit, sciences juridiques"),
    'journaliste': (
        'Journaliste',
        ['journaliste', 'reporter', 'presentateur', 'presentatrice'],
        ['journalis', 'communication', 'media', 'audiovisuel'],
        "journalisme, communication, audiovisuel"),
    'architecte': (
        'Architecte',
        ['architecte'],
        ['architect', 'urbanis'],
        "architecture, urbanisme"),
    'ingenieur_genie_civil': (
        'Ingénieur en génie civil / BTP',
        ['ingenieur genie civil', 'ingenieur btp', 'conducteur de travaux', 'chef de chantier', 'geometre'],
        ['genie civil', 'btp', 'batiment', 'travaux publics', 'topograph', 'construction'],
        "génie civil, BTP, topographie"),
    'electricien': (
        'Électricien / électrotechnicien',
        ['electricien', 'electrotechnicien', 'ingenieur electricien', 'technicien en electricite'],
        ['electri', 'electrotech', 'energie', 'genie electrique'],
        "électrotechnique, génie électrique, énergie"),
    'enseignant': (
        'Enseignant',
        ['enseignant', 'enseignante', 'professeur', 'instituteur', 'institutrice'],
        ['enseign', 'education', 'pedagog', 'sciences de l education'],
        "sciences de l'éducation, enseignement"),
    'pilote': (
        'Pilote / métiers de l\'aviation',
        ['pilote de ligne', 'pilote d avion', 'hotesse de l air', 'steward', 'controleur aerien'],
        ['aeronauti', 'aviation', 'pilot', 'aerien', 'aeroport'],
        "aéronautique, aviation"),
    'graphiste': (
        'Graphiste / designer',
        ['graphiste', 'infographiste', 'designer', 'ux designer', 'ui designer', 'webdesigner'],
        ['graphis', 'infographi', 'design', 'multimedia'],
        "infographie, design, multimédia"),
    'agronome': (
        'Agronome',
        ['agronome', 'ingenieur agronome', 'technicien agricole'],
        ['agronom', 'agricult', 'agricole', 'agro'],
        "agronomie, agriculture"),
}

# Mots qui n'apportent pas de précision (ils n'obligent pas une formation à les contenir).
_MOTS_VIDES = {
    'le', 'la', 'les', 'l', 'un', 'une', 'des', 'de', 'du', 'd', 'en', 'et', 'ou', 'a', 'au', 'aux', 'pour',
    'par', 'sur', 'dans', 'avec', 'sans', 'mon', 'ma', 'mes', 'je', 'j', 'veux', 'voudrais', 'devenir',
    'etre', 'faire', 'metier', 'metiers', 'formation', 'formations', 'filiere', 'filieres', 'etudes',
    'etudier', 'ecole', 'ecoles', 'institut', 'instituts', 'universite', 'universites', 'licence', 'licences',
    'master', 'masters', 'bts', 'dut', 'doctorat', 'diplome', 'diplomes', 'cursus', 'option', 'specialite',
    'sciences', 'science', 'technique', 'techniques', 'technicien', 'ingenieur', 'ingenierie',
    'superieur', 'superieure', 'professionnel', 'professionnelle', 'domaine', 'secteur', 'senegal', 'dakar',
    'quelles', 'quels', 'quel', 'quelle', 'trouver', 'cherche', 'chercher', 'prive', 'public', 'privee',
    'publique', 'etablissement', 'etablissements', 'centre', 'centres',
}


@dataclass
class Analyse:
    mode: str                                 # 'metier' | 'precis' | 'domaine'
    libelle: str = ''                         # métier ou termes demandés, pour les messages
    cles: list = field(default_factory=list)  # mots-clés (metier : un seul suffit ; precis : tous requis)
    declencheurs: list = field(default_factory=list)
    pistes: str = ''                          # formations qui mènent au métier (connaissance générale)


def _mots(texte):
    return re.findall(r'[a-z0-9]+', normaliser_texte(texte or ''))


def _contient(cle, mots, texte_normalise):
    if ' ' in cle:
        return f' {cle} ' in texte_normalise
    if len(cle) >= 5:
        return any(m.startswith(cle) for m in mots)
    return cle in mots


def metier_du_texte(texte):
    """Clé du métier précis nommé dans `texte`, ou None. Le déclencheur le plus long gagne
    (« ingénieur genie civil » avant « génie civil »)."""
    mots = _mots(texte)
    t = f" {' '.join(mots)} "
    meilleur, longueur = None, 0
    for cle, (_, declencheurs, _, _) in METIERS.items():
        for d in declencheurs:
            if _contient(d, mots, t) and len(d) > longueur:
                meilleur, longueur = cle, len(d)
    return meilleur


def analyser(demande, *, mode_precis=True):
    """Analyse une demande courte (argument d'outil : « business analyst », « génie logiciel »).
    `mode_precis=False` pour une phrase entière (chatbot local) : seul un métier connu compte,
    les autres mots d'une phrase libre ne sont pas assez fiables pour filtrer."""
    m = metier_du_texte(demande)
    if m:
        libelle, declencheurs, cles, pistes = METIERS[m]
        return Analyse('metier', libelle, list(cles), list(declencheurs), pistes)
    if not mode_precis:
        return Analyse('domaine')
    specifiques = []
    for mot in _mots(demande):
        if mot in _MOTS_VIDES or len(mot) < 3 or mot.isdigit():
            continue
        if thesaurus.domaines_du_texte(mot):
            continue  # mot de domaine (« informatique », « droit ») : le thésaurus s'en charge
        specifiques.append(mot[:6] if len(mot) > 6 else mot)
    if not specifiques:
        return Analyse('domaine')
    # Les mots de domaine de la demande restent exigés aussi (« génie logiciel » : genie + logiciel).
    tous = [m[:6] if len(m) > 6 else m for m in _mots(demande)
            if m not in _MOTS_VIDES and len(m) >= 3 and not m.isdigit()]
    return Analyse('precis', (demande or '').strip(), tous)


def correspond(analyse, texte_formation, debouches=''):
    """Vrai si la formation (intitulé + domaine) est en lien DIRECT avec la demande analysée."""
    if analyse.mode == 'domaine':
        return True
    mots = _mots(texte_formation)
    t = f" {' '.join(mots)} "
    if analyse.mode == 'metier':
        if any(_contient(c, mots, t) for c in analyse.cles):
            return True
        # Débouchés qui citent explicitement le métier (« … débouchés : business analyst »).
        mots_d = _mots(debouches)
        td = f" {' '.join(mots_d)} "
        return any(_contient(d, mots_d, td) for d in analyse.declencheurs)
    # precis : tous les termes demandés sont présents (début de mot).
    return all(any(m.startswith(c) for m in mots) for c in analyse.cles)


def message_sans_correspondance(analyse, domaines_proches=()):
    """Phrase honnête quand aucune formation de la base n'est en lien direct."""
    base = (f"Je n'ai trouvé dans nos fiches aucune formation en lien direct avec « {analyse.libelle} ».")
    if analyse.pistes:
        base += f" Ce métier se prépare généralement par une formation en {analyse.pistes}."
    if domaines_proches:
        base += (" Je peux te lister les établissements du domaine plus large ("
                 + ', '.join(domaines_proches) + "), mais ils ne forment pas spécifiquement à ce métier.")
    return base
