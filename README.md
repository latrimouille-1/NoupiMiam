# NoupiMiam

Petit jeu 2D de quêtes : récolter des ingrédients pour cuisiner un plat.

## Version actuelle (v0.1)
- Un pré entouré d'arbres, une caméra qui suit le joueur.
- Déplacement : flèches du clavier, ou garder le doigt appuyé à l'endroit où aller.
- Le chef donne une quête : trouver la tomate (en bas à droite du pré) et la lui rapporter.

## Structure
- `scenes/` : main, player, chef, ingredient, tree
- `scripts/game.gd` : état global (inventaire, avancement des quêtes), chargé en autoload `Game`
- `assets/sprites/` : sprites provisoires 16x16, à remplacer par de vrais assets (Kenney Tiny Town / Tiny Dungeon)

Moteur : Godot 4.8, rendu Compatibility, export Android.
