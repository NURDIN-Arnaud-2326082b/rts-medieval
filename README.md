# Royaumes de Fer

Jeu de stratégie médiévale en temps réel, en vue isométrique, réalisé avec **Godot 4.8**.
Mécaniques inspirées des grands RTS : récolte de quatre ressources, passage des âges, bâtiments de production, technologies et combats à contres.

## Lancer le jeu

1. Ouvrir le dossier dans Godot 4.8 (`project.godot`).
2. Appuyer sur **F5** (ou « Lancer le projet »).

Dans le menu principal, configurez jusqu'à 4 joueurs (Humain / IA d'un niveau au choix / Fermé), puis **Lancer la partie**.

- **1 humain + IA** : partie en temps réel classique contre l'ordinateur.
- **2 à 4 humains (hot-seat)** : chacun joue à son tour sur le même ordinateur. Le temps de jeu ne s'écoule que pendant un tour (30 s à 120 s, ou illimité). Entre deux tours, un écran neutre masque la carte et affiche un rapport (attaques subies, pertes).
- **1 humain seul** : mode bac à sable.

Options : ressources de départ, brouillard de guerre ou carte révélée, vitesse du jeu.

## Contenu

- **Carte unique** « Vallée des Quatre Couronnes » (96×96) : lac central, étangs, forêts, quatre positions de départ symétriques avec baies, or et pierre.
- **Ressources** : nourriture (baies, fermes), bois, or, pierre.
- **3 âges** : Âge sombre → Âge féodal → Âge des châteaux.
- **Bâtiments** : hôtel de ville, maison, moulin, camps de bûcherons et de mineurs, ferme, caserne, camp de tir à l'arc, écurie, forge, palissade, tour de guet, atelier de siège, château.
- **Unités** : villageois, homme d'armes, piquier, archer, éclaireur, chevalier, garde royale, bélier, mangonneau.
- **Technologies** : métier à tisser, brouette, hache à double tranchant, scie à archet, collier de cheval, extraction de l'or et de la pierre, forge des lames, armure d'écailles, empennage, barde d'écailles.
- **Contres** : piquiers > cavalerie > archers > infanterie ; les béliers rasent les bâtiments ; le mangonneau inflige des dégâts de zone.
- **Victoire** : détruire toutes les unités et tous les bâtiments adverses.

### Niveaux de l'IA

Chaque joueur IA a son propre niveau (survolez le choix dans le menu pour une description) :

| Niveau | Comportement |
|---|---|
| Débutant | Réagit lentement, oublie des villageois inactifs, aucune amélioration, reste à l'Âge féodal, petites attaques après ~20 min, récolte à 75 % |
| Facile | Quelques améliorations économiques, attaque vers 13 min avec de petites armées, récolte à 90 % |
| Normale | Économie et armée équilibrées, toutes les technologies, attaques régulières vers 8 min |
| Difficile | Réagit vite, continue de former des villageois en économisant pour l'âge suivant, 2e hôtel de ville, adapte son armée à la vôtre, concentre ses tirs |
| Expert | Comme Difficile en plus rapide et agressif, harcèle vos villageois avec sa cavalerie, attaque dès ~5 min ; seul niveau avec un bonus (+10 % de récolte) |

Sur des parties tests de 20 minutes entre IA : ~20 villageois pour Débutant, ~24 pour Facile, 30 à 40 pour Normale, ~52 pour Difficile, ~62 pour Expert.

## Commandes

| Action | Contrôle |
|---|---|
| Sélectionner / sélection multiple | Clic gauche / glisser |
| Ajouter ou retirer de la sélection | Maj + clic |
| Toutes les unités du même type à l'écran | Double-clic (ou Ctrl + clic) |
| Déplacer, récolter, attaquer, construire, réparer, ralliement | Clic droit |
| Grille de commandes | Q W E R T / A S D F G / Z X C V B |
| Poser plusieurs bâtiments | Maj en cliquant |
| Former 5 unités | Maj + clic sur le bouton |
| Groupes | Ctrl + 1..9 pour créer, 1..9 pour rappeler (deux fois : centrer) |
| Caméra | Flèches, bords de l'écran, clic molette maintenu |
| Zoom | Molette, + / − |
| Hôtel de ville / villageois inactif / dernière alerte | H / « . » / Espace |
| Fin du tour (hot-seat) | Entrée |
| Annuler / pause | Échap (ou F10) |
| Aide | F1 |

## Langues

Le jeu est traduit en 11 langues : français, anglais, allemand, espagnol, italien,
portugais (Brésil), polonais, russe, chinois simplifié, japonais et coréen.
La langue se choisit en haut à droite du menu principal ; elle est mémorisée
(`user://settings.cfg`). Au premier lancement, la langue du système est utilisée
(anglais si elle n'est pas disponible). Les polices chinoise, japonaise et coréenne
sont celles de Windows (Microsoft YaHei, Yu Gothic, Malgun Gothic).

- Le texte français sert de clé : `L.t("Fin du tour")` dans le code (`scripts/i18n.gd`).
- Une langue = un fichier `scripts/lang/<code>.gd` (dictionnaire français → traduction).
  Les textes longs (aide) ont des clés `@…`, dont la version française est dans `lang/fr.gd`.
- `python tools/check_i18n.py` vérifie que chaque langue contient toutes les phrases
  du jeu avec les mêmes marqueurs `%d` / `%s`.
- Ajouter une langue : copier `lang/en.gd`, traduire, puis l'ajouter à `LANGS` dans `i18n.gd`
  et à `LANGS` dans `tools/check_i18n.py`.

## Graphismes et sons

Aucun asset externe n'est utilisé. Tous les visuels (terrain via shader, unités, bâtiments, arbres, icônes) sont dessinés de façon procédurale par le code (`scripts/art.gd`, `shaders/terrain.gdshader`). Les effets sonores sont synthétisés au lancement (`scripts/sfx.gd`). Il n'y a donc aucune contrainte de licence.

## Structure

```
scenes/main.tscn          Scène d'entrée
scripts/main.gd           Menu ↔ partie, gestion des tours hot-seat, pause, tests automatiques
scripts/data.gd           Données : unités, bâtiments, technologies, équilibrage
scripts/map_gen.gd        Génération de la carte (graine fixe → carte unique)
scripts/game.gd           Simulation : entités, pathfinding (AStarGrid2D), combat, brouillard, victoire
scripts/unit.gd           Unités (machine à états : déplacement, récolte, construction, combat)
scripts/building.gd       Bâtiments (production, recherche, tirs défensifs)
scripts/resource_node.gd  Ressources naturelles
scripts/ai.gd             IA (économie, construction, recherche, armée, vagues d'attaque)
scripts/controller.gd     Contrôles joueur (caméra, sélection, ordres, placement)
scripts/layers.gd         Calques de rendu (cadavres, ruines, projectiles, fantôme de placement)
scripts/art.gd            Graphismes vectoriels procéduraux
scripts/sfx.gd            Sons synthétisés
scripts/ui/*.gd           Interface : HUD, menu, minimap, panneau d'info, thème
```

## Tests automatiques (développement)

Les arguments se passent après `--` en ligne de commande :

```
godot --headless --path . -- --autotest --until=900      # 3 IA jouent 15 min de jeu, rapport chaque minute
godot --path . -- --autotest --shots=<dossier>           # idem avec captures d'écran
godot --headless --path . -- --autotest --ailevels=0,2,4  # niveaux des 3 IA (0 = débutant … 4 = expert)
godot --path . -- --uitest=<dossier>                     # parcours d'interface simulé + captures
godot --path . -- --menushot=<fichier.png>               # capture du menu
godot --path . -- --lang=ja ...                          # forcer une langue (sans l'enregistrer)
```
