# NoupiMiam

Petit jeu 2D de quêtes : aider le chef à préparer un méchoui de cochon de lait.

Installer le jeu sur un téléphone : voir [INSTALL.md](INSTALL.md).

## Version actuelle (v0.18)
- Au lancement, un **menu** présente les niveaux : touche une carte pour jouer. Chaque carte montre où l'on en est
  (étape en cours, ou étoiles si c'est fini). Un bouton « Menu » (en haut à droite) ramène au menu ; chaque niveau
  garde sa sauvegarde.
- **Effacer la partie** (en haut à droite du menu, avec confirmation) : les deux niveaux recommencent à zéro,
  peluches et Barbu compris ; la difficulté et le son sont gardés.
- Fin du méchoui : après le dernier mot du chef, un petit train de nuit emmène l'héroïne et sa bande à Berlin
  (« Méchoui terminé ! », les étoiles, « Direction Berlin… » ; toucher l'écran passe l'animation). L'écran de fin
  du méchoui garde un bouton « Direction Berlin ».
- **Sa propre musique dans le club** (usage privé) : poser un fichier `club.ogg` (ou `.mp3`, `.wav`) dans
  `assets/music/`, puis exporter l'APK. Il remplace la techno du club et joue en boucle ; régler son tempo
  avec `CUSTOM_BPM` en haut de `scripts/club.gd` pour que les danseurs suivent. Ce dossier n'est pas envoyé
  sur GitHub.
- **Difficulté**, en bas du menu : Très facile, Facile, Normal (le jeu tel qu'il a été réglé jusqu'à la v0.16.1)
  ou Difficile. Le choix est sauvegardé et vaut pour les deux niveaux ; on peut en changer à tout moment.
  - Mini-jeux : fenêtres de rythme et zones de précision plus larges, plus de temps, curseurs et mélodies plus
    lents (ou l'inverse en Difficile).
  - Combats : pigeons et vampires moins nombreux, plus lents, moins voraces et moins solides ; l'œuf d'or éclot
    plus tôt, le Barbu se recharge plus vite ; le sabre porte un peu plus loin ; le cochon court moins vite.
  - En Facile, un joueur maladroit gagne les deux combats (testé par des robots) ; Très facile est fait pour
    jouer l'histoire sans difficulté.

### Niveau 1 : Le Méchoui (le pré)
- L'héroïne : une archère aux cheveux roses et lunettes rondes, t-shirt rouge.
- Un pré entouré d'arbres, le chef, une table à côté de lui et un feu de camp, une caméra qui suit le joueur.
- Déplacement : joystick à l'écran, en bas à gauche, à moitié transparent (au PC : les flèches du clavier).
  On ne marche plus en touchant le pré. Les boutons du combat marchent avec un autre doigt pendant qu'on tient le joystick.
- Bouton d'action (ou Espace / Entrée) pour les gestes : construire, allumer, fouetter, tourner la broche...
- Sauvegarde automatique à chaque changement et quand Android met le jeu en pause : on reprend à la même étape,
  au même endroit, sans que les objets déjà ramassés réapparaissent. « Rejouer » (écran de fin) recommence à zéro.
- Effets sonores : pas dans l'herbe, ramassage, dépôt, chaque geste, fin d'étape, fanfare finale,
  vrais grognements du cochon (« groin », reniflements, cris de panique quand il fuit, couinement quand on
  l'attrape) avec de petits « groin groin » roses qui s'envolent au-dessus de lui, crépitement du feu et grésillement de la graisse (plus forts quand on s'approche).
  Bouton « Son : oui / non » en haut à droite.
- Vibrations courtes avec les effets sonores (téléphone seulement), réglées dans `Sfx.HAPTICS`.
  Bouton « Vibreur : oui / non » sous celui du son.
- Le numéro de version s'affiche en haut à droite, sous les boutons du son et du vibreur.
- La table du chef : le cochon, les pots d'épices et les ingrédients qu'on lui apporte y sont posés ;
  une fois la marinade ou la farce préparée, les ingrédients disparaissent et le saladier apparaît.
  Le cochon farci part à la broche une fois recousu, la marinade quand on l'a badigeonné.
- Animations du feu de camp : le cochon arrive sur la broche, tourne d'un quart de tour à chaque « Tourner »
  et dore, la graisse goutte, la fumée monte, le feu s'embrase ; éclats de marinade, de viande et gerbe dorée.
- La recette en 14 étapes (15 avec l'œuf d'or ; l'invasion, n° 13 ci-dessous, est une cinématique) :
  1. Construire le tourne-broche (2 trépieds de 3 branches chacun, soit 6 branches, + 1 tige de fer, au feu de camp),
     puis le mini-jeu **Trépieds** : taper quand le curseur passe dans la zone verte pour enfoncer chaque branche
     (le curseur accélère à chaque branche)
  2. Faire un feu (3 bûches + 1 silex), puis le mini-jeu **Feu** : frotter le silex en glissant le doigt de gauche
     à droite pour faire des étincelles, puis garder « Souffler » appuyé pour tenir la flamme dans la zone.
     Pendant la collecte des branches, de la tige, des bûches et du silex, les pièces de l'arc jaillissent de
     certains objets ramassés (bois d'if, corde, paquets de flèches) : il faut les ramasser aussi.
  3. Fabriquer un arc (au feu de camp) : bois d'if, corde et 5 paquets de flèches donnent un arc et 15 flèches ;
     l'héroïne porte ensuite l'arc (il ne sert pas pour le cochon, qu'on veut entier !). Si une pièce manque,
     elle réapparaît près du feu de camp.
  4. Chasser le cochon de lait (il s'enfuit quand on approche, en grognant de plus belle) et le ramener au chef
  5. La marinade sèche : sel, poivre, poudre d'ail, paprika, origan, basilic et thym séchés,
     puis le mini-jeu **Doser** : arrêter chaque cuillère pile à ras bord (2 de sel, 2 de poivre…)
  6. La farce : tomate, oignon, pain, pomme (ingrédients provisoires), puis le mini-jeu **Farce** : retenir l'ordre
     montré par le chef (3, puis 4, puis 5 ingrédients) et le refaire
  7. Fourrer le cochon, sur la table à côté du chef (le cochon y est posé, pas au feu) : mini-jeu **Fourrer**,
     faire glisser 6 cuillerées de farce du saladier dans le ventre du cochon (sur le dos, pattes en l'air), puis
     le recoudre en touchant les 6 points de couture dans l'ordre. Farce renversée à côté ou mauvais point de
     couture : une erreur ; noté sur les erreurs et le temps. Le cochon farci part ensuite à la broche.
  8. Masser le cochon : mini-jeu **Badigeonner**, couvrir tout le cochon du doigt avant la fin du temps
  9. Faire cuire le cochon : mini-jeu **Cuire**, chaque face a sa jauge ; tourner souvent (la face du bas
     cuit de plus en plus vite), remettre des bûches quand le feu baisse, et servir quand tout est doré
  10. Découper le cochon : mini-jeu **Découpe**, trancher d'un trait de haut en bas pile sur les 4 pointillés ;
     la tranche est notée sur l'écart moyen et le pire écart, il faut aller jusqu'en bas, et chaque
     entaille à côté des pointillés coûte un point
  11. Mettre la table, à côté du chef : mini-jeu **Table**, faire glisser assiettes, fourchettes, couteaux et verres
      sur les deux sets (assiette au milieu, fourchette à gauche, couteau à droite, verre en haut à droite) ;
      un objet mal placé revient sur le plateau, et plus il est posé près de sa place, plus il rapporte.
      Le méchoui quitte la broche et arrive dans un plat sur la table.
  12. Gagner des peluches : en arrivant à cette étape, les étoiles des mini-jeux deviennent des jetons
      (2, plus 1 toutes les 6 étoiles, donc 6 pour un sans-faute). Mini-jeu **Pince à peluches**, à la machine
      à côté du chef : la pince va et vient, on la lâche pile au-dessus d'une peluche pour l'attraper (un peu à
      côté, elle glisse en remontant). Trois peluches, d'après de vraies peluches : le Panda, le Vieux nounours
      et l'Ourson en pyjama. « Plus tard » ferme la pince sans finir l'étape. Pas d'étoiles pour ce mini-jeu.
      Plus de jetons sans aucune peluche : la machine en lâche une toute seule. Si la partie a été quittée
      pendant le dernier essai, rouvrir la pince termine l'étape (plus de blocage).
      Pièce cachée : un **Œuf d'or**, un seul dans la vitrine, plus petit, qui roule d'un côté à l'autre et qu'il
      faut attraper presque au pixel près. Attrapé, il se dévoile (« PIÈCE CACHÉE ! ») et va dans le sac.
      Étape cachée **Couver l'œuf d'or** (seulement si on l'a attrapé) : le poser près du feu de camp.
      Les peluches gagnées repartent à zéro à chaque partie.
  13. L'invasion : cinématique façon dialogues Game Boy (texte qui s'affiche lettre par lettre, on touche pour
      avancer). Le ciel s'assombrit, une soucoupe arrive, le Capitaine Roucoule et ses pigeons pirates de l'espace
      annoncent qu'ils vont conquérir le monde, en commençant par le méchoui. L'héroïne appelle ses peluches,
      qui viennent garder la table.
  14. Défendre le repas : les pigeons (corsaires, astronautes) volent vers le méchoui en battant des ailes ;
      certains se posent et finissent à pied, la tête qui va et vient comme de vrais pigeons, puis picorent
      le méchoui (jauge « Méchoui »). Des nids dans les arbres en font naître d'autres ; une flèche indique les nids hors écran.
      « Tirer » vise le pigeon ou le nid le plus proche à portée ; les flèches tombent au sol et se ramassent.
      Les peluches font fuir les pigeons qui approchent.
      « Coup de boobs » : l'héroïne soulève sa poitrine à deux mains, se cambre, puis l'abat sur les pigeons
      tout proches (« BOING ! », onde de choc, pigeons écrasés puis éjectés en vrille).
      Une fois tous les nids détruits, le Capitaine arrive en personne : les flèches le sonnent (il lui reste
      1 point, il arrête de manger quelques secondes), et seul un coup de boobs l'achève (« K.O. ! ») :
      il s'envole en vrille et la flotte bat en retraite.
      Avec l'œuf d'or : l'œuf éclot pendant le combat (au bout de 35 s) et le **Barbu** en sort, batteries à plat.
      Il se recharge avec des câlins (s'approcher de lui, bouton « Câlin », 4 câlins), puis chasse les pigeons
      près du méchoui jusqu'à ce que ses batteries soient vides : il faut alors le recâliner. Et entre les nids et
      le capitaine, trois vagues : les Rase-Mottes (très rapides), les Blindés (3 flèches, les peluches n'en ont
      pas peur) et les Voltigeurs (ils zigzaguent et esquivent une flèche sur trois). Si le méchoui est entièrement mangé, scène de défaite façon
      Vice City (« MÉCHOUI DÉVORÉ ») avec « Réessayer le combat » ou « Rejouer depuis le début ».
      Les peluches gardiennes s'assoient ensuite à table.
  15. Déguster, à table : pendant le repas, mini-jeu **Noupi Quizz**, le grand quiz télé du soir (une émission
      inventée : plateau violet, projecteurs, logo néon avec un groin). Le chef présente ; l'équipe des Méchouis
      (l'héroïne, et le Barbu s'il est né) affronte les Roucouleurs (le capitaine et un pigeon corsaire).
      Trois manches : « Questions croustillantes » (questions loufoques, 3 réponses, 10 s), « Cochon ou Pigeon ? »
      (à qui ça correspond, 4 s) et « Le Grand Final » (questions sur la partie : branches d'un trépied, sel de la
      marinade, flèches, peluches… et, avec l'œuf d'or, sur l'œuf ou le Barbu). Étoiles selon les bonnes réponses.
      Avec l'œuf d'or, le Barbu reste après la victoire : il s'attable, prend une bouchée (« Miam ! ») à la fin
      du quiz et apparaît sur l'écran de fin à côté des peluches.
      Écran de fin : les étoiles des 10 mini-jeux (1 à 3 chacun, 30 au total) et l'appréciation du méchoui
      (« Correct », « Délicieux ! », « Digne d'un grand chef ! »), avec « Rejouer » et « Direction Berlin »

### Niveau 2 : Nuit techno (Berlin)
- Berlin la nuit : béton, deux rues qui se croisent (lignes blanches, passages piétons, feu piéton à petit
  bonhomme vert), trottoirs, lampadaires qui éclairent la nuit, immeubles (Plattenbau, Altbau), un Späti,
  l'entrée du métro « U », un mur tagué, des voitures garées, des vélos et des barrières de chantier.
- Le thème est la musique : le club techno « le Bunker », un bunker de béton sans enseigne, fait trembler le
  quartier. On entend sa techno (128 BPM) étouffée à travers les murs, de plus en plus fort en s'approchant ; la
  file d'attente hoche la tête en rythme, des notes s'échappent du toit, le néon de la porte bat sur le kick.
- Les pas sonnent sur le béton (bruits de pas différents du pré).
- La bande suit l'héroïne à la file : les peluches gagnées et le Barbu (s'il est né) de la dernière partie du
  méchoui terminée. Près du club, ils dansent sur place.
- Le videur fait son travail : toutes les 9 s il refoule le premier de la file (« Heute nicht. »), qui repart en
  contournant la barrière ; un nouveau fêtard prend place au bout de la file.
- L'histoire en 7 étapes ; l'objectif (en haut) dit toujours quoi faire, et un bouton d'action apparaît sur place.
  Chaque mini-jeu musical donne 1 à 3 étoiles (18 au total).
  1. **Le musicien du métro** (« Écouter ») : l'accordéoniste joue une mélodie, on la rejoue sur 4 touches
     (3 manches de 3, 4 et 5 notes ; une fausse note, il rejoue).
  2. **Le mur tagué** (« Taguer ») : 12 points dessinent un « N » ; on les touche en rythme (100 BPM). Ensuite
     un « NOUPI » rose orne le mur.
  3. **Passer le videur** (« Tenter ») : choisir sa tenue (noir, lunettes noires, bottes) et répondre à ses
     questions (« Qui joue ce soir ? »). Il s'écarte : « Rein. » L'objectif montre la porte d'acier, juste à côté
     du videur, et un bouton « Entrer » y apparaît.
- Le club (le Bunker, `scenes/club.tscn`) : piste à dalles lumineuses qui changent au rythme, lasers, lumières
  colorées qui tournent, cabine du DJ sur la scène, enceintes, bar, vestiaire ; dix fêtards dansent, la bande aussi.
  4. **La piste de danse** (« Danser ») : jeu de rythme à 3 couloirs sur la techno du club (128 BPM).
  5. **Les platines** (« Mixer ») : le DJ te laisse les platines ; caler la vitesse du disque de droite sur celui
     de gauche (curseur de pitch), puis « Enchaîner », trois disques.
  - L'invasion : la lumière vire au rouge, la musique ralentit, **Thibo**, le raver mordu (cheveux en bataille, barbe,
    veste noire à col en mouton, signe de paix) tombe du plafond et mord le DJ : « Peace, love… and BITES ! »
  6. **Le vestiaire** (« Se changer ») : glisser lunettes noires, manteau de cuir et bottes au bon endroit, puis le
     sabre dans le dos, en dernier (pas de sabre avant d'être changée),
     vite. L'héroïne porte ensuite la tenue de chasseuse de vampires.
  7. **La nuit des vampires** : bouton « Sabre » ; un coup guérit les fêtards mordus tout près et frappe les
     méchants. Les fêtards mordus mordent les autres. Si tous sont mordus : écran « NUIT ÉTERNELLE »
     (« Réessayer le combat » ou « Rejouer Berlin »).
     - Thibo mord les fêtards ; touché, il se change en chauve-souris et file mordre plus loin.
     - Vaincu, il laisse la place à **Alex der Apotheker** (chemise à carreaux rouges, culotte de peau, chaussettes
       blanches) qui lance de loin des pilules de nuit éternelle aux fêtards et recule quand on approche.
     - Presque vaincu, il appelle sa femme **Nouknouk** (carré blond cendré, lunettes ovales) : tant qu'elle est
       là, il est protégé ; elle avance vers l'héroïne et crie « Bretagne indépendante ! » (sur un air de
       biniou), une onde qui repousse et étourdit.
     - Le Barbu (toutes les 5 s) et les peluches (toutes les 9 s) guérissent les fêtards mordus près d'eux.
     - Victoire : Alex s'enfuit (« Meine Pillen ! »), la fête reprend, tableau des étoiles des 6
       mini-jeux, avec « Continuer la fête », « Rejouer Berlin » et « Menu ». C'est la fin du niveau 2 : le
       niveau 3 n'existe pas encore.
- Le menu montre l'étape de Berlin (ou les étoiles) et reprend au club si l'on y est déjà entré.

## Structure
- `scripts/recipe.gd` : les données du jeu (objets et étapes de la recette). On modifie une étape ici, sans toucher au reste.
- `scripts/game.gd` : état global (sac, étape en cours, objets apportés, gestes faits) et sauvegarde
  (`user://save.json`), chargé en autoload `Game`. Les niveaux de difficulté sont réglés dans
  `DIFFICULTY_TUNING` (multiplicateurs : tolérance, rythme, menace, solidité) ; les mini-jeux et les combats
  utilisent `Game.tolerance()`, `Game.pace()`, `Game.threat()` et `Game.tough()`.
- `scripts/sfx.gd` : effets sonores et vibrations, chargé en autoload `Sfx` (`Sfx.play("pickup")`).
- `scripts/menu.gd` (`scenes/menu.tscn`, la scène de départ) : le menu des niveaux.
- `scripts/berlin_story.gd` : les 7 étapes de Berlin (lieu, mini-jeu, textes) ; on modifie l'histoire ici.
- `scripts/berlin_stage.gd` : ce que la rue et le club ont en commun (joystick, bande, objectif, bouton
  d'action, mini-jeux, dialogues).
- `scripts/berlin.gd` (`scenes/berlin.tscn`) : la rue de Berlin ; `scripts/berlin_city.gd` dessine la ville
  (sol, immeubles, club) ; `scripts/follower.gd` : un compagnon qui suit l'héroïne à la trace.
- `scripts/club.gd` (`scenes/club.tscn`) : l'intérieur du club, l'invasion et la fin ; `scripts/club_battle.gd` :
  la nuit des vampires (réglages de difficulté en constantes en haut du fichier).
- `scripts/main.gd` : le pré, l'apparition des objets de chaque étape, les dialogues et l'interface.
- `scripts/minigames/` : les mini-jeux. `minigame.gd` est la base commune (fond, consigne, boutons, écran
  d'étoiles) ; `tripods.gd`, `fire.gd`, `dosage.gd`, `stuffing.gd`, `basting.gd`,
  `stuff_pig.gd` (fourrer le cochon), `cooking.gd`, `cutting.gd`, `table_setting.gd`, `quiz.gd` (le Noupi Quizz) et `claw.gd` (la pince, sans étoiles) en héritent, ainsi que ceux de Berlin : `busker.gd`, `graffiti.gd`, `bouncer.gd`, `dance.gd`, `dj.gd`, `cloakroom.gd` ; les réglages de difficulté sont en constantes en haut de chaque fichier. Une étape les lance avec la clé `minigame`.
- `scripts/battle.gd` : le combat contre les pigeons ; les réglages de difficulté (vitesse, appétit, nids,
  flèches, peluches, vagues, éclosion, batteries du Barbu) sont en constantes en haut du fichier.
- `scripts/invasion.gd` : les cinématiques de l'invasion, de l'éclosion de l'œuf d'or et de la victoire (textes modifiables dans le fichier).
- `scripts/joystick.gd` : le joystick à l'écran ; `scripts/touch_button.gd` : bouton qui marche avec plusieurs doigts.
- `scripts/gb_dialogue.gd` : la boîte de dialogue façon Game Boy.
- `scripts/game_over.gd` : l'écran de défaite façon Vice City.
- `scripts/plushies.gd` : les peluches à gagner et le nombre de jetons donnés selon les étoiles.
- `scripts/station.gd` : zone d'interaction (le chef, le feu de camp, la table).
- `scripts/table.gd` : la table. Ce qu'on apporte au chef y est posé ; après la marinade et la farce, les ingrédients
  laissent place au saladier préparé (`product` dans la recette) ; ce qui part au feu quitte la table (`uses`).
  Puis la table est mise, avec le plat du méchoui qui se vide quand on déguste.
- `scripts/camp.gd` : feu de camp (tourne-broche, feu, cochon) et ses animations.
- `scripts/pig.gd` : le cochon de lait qui se promène et s'enfuit.
- `scenes/` : main, player, chef, camp, table, claw_machine, pig, ingredient, tree
- `assets/sprites/` : sprites provisoires 16x16, à remplacer par de vrais assets (Kenney Tiny Town / Tiny Dungeon)
- `assets/sprites/pigeon_*_anim.png` : animations des pigeons (vol, marche, picore), 8 images de 16x16 par bande.
- `assets/sounds/` : sons provisoires synthétisés ; on peut remplacer un `.wav` par un vrai son du même nom
- `tests/test_recipe.gd` : joue toute la recette sans interface pour vérifier qu'aucune étape ne bloque :
  `godot --headless --path . -s tests/test_recipe.gd`
- `tests/test_save.gd` : sauvegarde et rechargement, recette modifiée, objets déjà ramassés.
- `tests/test_minigames.gd` : joue chaque mini-jeu avec des stratégies simples (parfaite, sans rien faire…)
  et vérifie les étoiles.
- `tests/test_berlin.gd` : le menu, toute l'histoire de Berlin (rue, club, invasion, vestiaire), un combat gagné
  par un robot puis un combat perdu, la bande qui suit l'héroïne, les sauvegardes des deux niveaux.
- `tests/test_berlin_minigames.gd` : les six mini-jeux de Berlin joués bien, moyennement et mal.
- `tests/test_flow.gd` : les enchaînements et les blocages : la pince sans jeton, « Effacer la partie », le train
  du méchoui vers Berlin, la porte du club, la fin de Berlin.
- `scripts/stage_transition.gd` : le petit train de nuit d'un niveau à l'autre.
- `tests/test_difficulty.gd` : le choix de la difficulté (menu, sauvegarde), puis le niveau Facile (et Très facile)
  joué par des robots maladroits : plus d'étoiles aux mini-jeux, combats des pigeons et des vampires gagnés.
  Les autres tests vérifient le niveau Normal.
- `tests/test_borders.gd` : pousse le cochon contre chaque bord du pré et vérifie qu'il ne peut pas sortir.
- `tests/test_battle.gd` : défaite, peluches gardiennes, tirs, nids, ramassage des flèches, victoire,
  dialogue Game Boy et écran de défaite.
- `assets/fonts/` : DejaVu Sans Mono (licence libre Bitstream Vera / DejaVu), pour les dialogues et la défaite.

Moteur : Godot 4.8, rendu Compatibility, export Android.
