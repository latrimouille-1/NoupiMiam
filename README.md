# NoupiMiam

Petit jeu 2D de quêtes : aider le chef à préparer un méchoui de cochon de lait.

## Version actuelle (v0.5)
- Un pré entouré d'arbres, le chef et un feu de camp, une caméra qui suit le joueur.
- Déplacement : flèches du clavier, ou garder le doigt appuyé à l'endroit où aller.
- Bouton d'action (ou Espace / Entrée) pour les gestes : construire, allumer, fouetter, tourner la broche...
- Sauvegarde automatique à chaque changement et quand Android met le jeu en pause : on reprend à la même étape,
  au même endroit, sans que les objets déjà ramassés réapparaissent. « Rejouer » (écran de fin) recommence à zéro.
- Effets sonores : pas dans l'herbe, ramassage, dépôt, chaque geste, fin d'étape, fanfare finale,
  grognements du cochon, crépitement du feu et grésillement de la graisse (plus forts quand on s'approche).
  Bouton « Son : oui / non » en haut à droite.
- Vibrations courtes avec les effets sonores (téléphone seulement), réglées dans `Sfx.HAPTICS`.
  Bouton « Vibreur : oui / non » sous celui du son.
- Animations du feu de camp : le cochon arrive sur la broche, tourne d'un quart de tour à chaque « Tourner »
  et dore, la graisse goutte, la fumée monte, le feu s'embrase ; éclats de marinade, de viande et gerbe dorée.
- La recette en 10 étapes :
  1. Construire le tourne-broche (2 trépieds de 3 branches chacun, soit 6 branches, + 1 tige de fer, au feu de camp)
  2. Faire un feu (3 bûches + 1 silex)
  3. Chasser le cochon de lait (il s'enfuit quand on approche) et le ramener au chef
  4. La marinade sèche : sel, poivre, poudre d'ail, paprika, origan, basilic et thym séchés,
     puis le mini-jeu **Doser** : arrêter chaque cuillère pile à ras bord (2 de sel, 2 de poivre…)
  5. La farce : tomate, oignon, pain, pomme (ingrédients provisoires), puis mélanger
  6. Fourrer le cochon avec la farce
  7. Masser le cochon : mini-jeu **Badigeonner**, couvrir tout le cochon du doigt avant la fin du temps
  8. Faire cuire le cochon : mini-jeu **Cuire**, chaque face a sa jauge ; tourner souvent (la face du bas
     cuit de plus en plus vite), remettre des bûches quand le feu baisse, et servir quand tout est doré
  9. Découper le cochon
  10. Déguster, puis écran de fin : les étoiles de chaque mini-jeu (1 à 3) et l'appréciation du méchoui
      (« Correct », « Délicieux ! », « Digne d'un grand chef ! »), avec « Rejouer »

## Structure
- `scripts/recipe.gd` : les données du jeu (objets et étapes de la recette). On modifie une étape ici, sans toucher au reste.
- `scripts/game.gd` : état global (sac, étape en cours, objets apportés, gestes faits) et sauvegarde
  (`user://save.json`), chargé en autoload `Game`.
- `scripts/sfx.gd` : effets sonores et vibrations, chargé en autoload `Sfx` (`Sfx.play("pickup")`).
- `scripts/main.gd` : le pré, l'apparition des objets de chaque étape, les dialogues et l'interface.
- `scripts/minigames/` : les mini-jeux. `minigame.gd` est la base commune (fond, consigne, boutons, écran
  d'étoiles) ; `dosage.gd`, `basting.gd`, `cooking.gd` en héritent. Une étape les lance avec la clé `minigame`.
- `scripts/station.gd` : zone d'interaction (le chef, le feu de camp).
- `scripts/camp.gd` : feu de camp (tourne-broche, feu, cochon) et ses animations.
- `scripts/pig.gd` : le cochon de lait qui se promène et s'enfuit.
- `scenes/` : main, player, chef, camp, pig, ingredient, tree
- `assets/sprites/` : sprites provisoires 16x16, à remplacer par de vrais assets (Kenney Tiny Town / Tiny Dungeon)
- `assets/sounds/` : sons provisoires synthétisés ; on peut remplacer un `.wav` par un vrai son du même nom
- `tests/test_recipe.gd` : joue toute la recette sans interface pour vérifier qu'aucune étape ne bloque :
  `godot --headless --path . -s tests/test_recipe.gd`
- `tests/test_save.gd` : sauvegarde et rechargement, recette modifiée, objets déjà ramassés.
- `tests/test_minigames.gd` : joue chaque mini-jeu avec des stratégies simples (parfaite, sans rien faire…)
  et vérifie les étoiles.
- `tests/test_borders.gd` : pousse le cochon contre chaque bord du pré et vérifie qu'il ne peut pas sortir.

Moteur : Godot 4.8, rendu Compatibility, export Android.
