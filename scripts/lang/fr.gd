extends RefCounted
## Français : langue source. Les phrases courtes servent directement de clés dans le code ;
## seuls les textes longs (clés « @… ») sont définis ici.

const T := {
	"@tips": """Clic gauche : sélectionner  •  Glisser : sélection multiple
Clic droit : déplacer, récolter, attaquer, construire
Double-clic : toutes les unités du même type à l'écran
Ctrl+1..9 : créer un groupe  •  « . » : villageois inactif  •  H : hôtel de ville
Flèches / bords de l'écran : caméra  •  Molette : zoom  •  F1 : aide""",
	"@help_game": """Souris
  Clic gauche : sélectionner  •  Glisser : sélection par rectangle  •  Maj+clic : ajouter/retirer
  Double-clic (ou Ctrl+clic) : toutes les unités du même type à l'écran
  Clic droit : déplacer / récolter / attaquer / construire / réparer / point de ralliement
  Molette : zoom  •  Clic molette maintenu : déplacer la vue  •  Bords de l'écran : défilement

Clavier
  Flèches : déplacer la caméra  •  Q W E R T / A S D F G / Z X C V B : grille de commandes
  Ctrl+1..9 : créer un groupe  •  1..9 : rappeler (deux fois = centrer la vue)
  H : hôtel de ville  •  « . » : villageois inactif  •  Espace : aller à la dernière alerte
  Suppr : supprimer la sélection  •  Maj en construisant : poser plusieurs bâtiments
  Entrée : fin du tour (multijoueur)  •  Échap : annuler / pause  •  F1 : cette aide

Conseils
  Formez des villageois en continu, construisez des maisons avant d'être bloqué.
  Placez camps de bûcherons et de mineurs près des ressources pour gagner du temps.
  Piquiers > cavalerie > archers > infanterie. Les béliers détruisent les bâtiments.
  Victoire : détruire toutes les unités et tous les bâtiments adverses.""",
	"@help_menu": """But du jeu : développez votre économie, levez une armée et détruisez
toutes les unités et tous les bâtiments adverses.

• Villageois : récoltent nourriture, bois, or et pierre, et construisent.
• Maisons : +5 population.  Hôtel de ville : forme les villageois, fait passer les âges.
• Âge féodal puis Âge des châteaux : nouveaux bâtiments, unités et technologies.

Clic gauche : sélectionner (glisser pour plusieurs)  •  Clic droit : agir
Flèches / bords de l'écran / clic molette : caméra  •  Molette : zoom
Q…B : grille de commandes  •  Ctrl+1..9 : groupes  •  « . » : villageois inactif
H : hôtel de ville  •  Entrée : fin du tour  •  Échap : pause  •  F1 : aide

(cliquez pour fermer)""",
	"@help_more": """Garnison, murs et sauvegardes
  Clic droit sur une tour, un château ou l'hôtel de ville : mettre en garnison (soin + flèches en plus)
  Palissades : maintenir le clic gauche et glisser pour tracer un mur  •  Hôtel de ville : cloche d'alerte
  Moulin : réensemencement automatique des fermes  •  F5 : sauvegarde rapide  •  F9 : chargement rapide""",
}
