# Relecture des textes tamouls et cingalais

Les textes de l'appli en தமிழ் et සිංහල ont été traduits par Claude (IA). Ils sont
techniquement vérifiés (rien ne manque, aucun texte français resté), mais **pas relus par
un locuteur natif**. Le vocabulaire du 304 (atout, enchère, pli…) peut être différent de
celui qu'on emploie à Jaffna ou à Colombo.

## Fichiers à relire

| Langue | Fichier | Lignes |
|---|---|---|
| Tamoul | `traductions_ta.csv` | 356 textes de l'appli + 7 sections du tutoriel |
| Cingalais | `traductions_si.csv` | idem |

Les deux fichiers s'ouvrent dans **Google Sheets** (Fichier → Importer) ou Excel.

## Comment relire (pour la personne qui relit)

1. Lire la colonne **français** ou **english** (le sens), puis la colonne du texte actuel.
2. Si le texte est faux, maladroit ou pas le mot habituel au 304 : écrire la bonne version dans
   **correction proposée**. Laisser vide si c'est bon.
3. Les repères entre accolades (`{n}`, `{name}`, `{code}`…) sont remplacés par l'appli
   (un nombre, un prénom…) : **les garder tels quels**, à la place qui convient dans la phrase.
4. Une question ou un doute : colonne **commentaire**.

Priorité : les mots du jeu (lignes `trump`, `bid`, `tricks`, `pass`, `closedGame`,
`openGame`, `redeal`) et le **tutoriel** (lignes `tutoriel_…`), puis les boutons de l'accueil.

## Après la relecture

Renvoyer le fichier rempli : Claude reporte les corrections dans `lib/l10n/app_ta.arb`,
`app_si.arb` et le tutoriel, puis relance les tests de traduction.

Les descriptions du Play Store en tamoul et cingalais sont dans `docs/STORE_LISTING.md`
(sections « தமிழ் » et « සිංහල ») : à relire aussi.

Pour régénérer les fichiers après un ajout de texte : `python3 tool/export_traductions.py`.
