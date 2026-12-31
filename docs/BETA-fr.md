# Bêta de Prepared : quoi tester

Merci de tester ! L'addon fonctionne, mais il n'a été utilisé que par une seule personne. Le but
de la bêta : trouver ce qui casse ou ce qui n'est pas clair chez quelqu'un d'autre, surtout en
**client français**.

## Installer

1. Télécharger le zip de la dernière version (page *Releases* du dépôt GitHub).
2. Le dézipper dans `World of Warcraft\_forever_\Interface\AddOns` : ça crée un dossier `Prepared`.
3. **Redémarrer complètement le jeu** (un `/reload` ne suffit pas pour un nouvel addon).
4. Installer aussi **BugSack** et **BugGrabber** (CurseForge) : ils attrapent les erreurs Lua, à
   copier dans le rapport.
5. Conseillé : **Auctionator**, pour tester les listes d'achats.

Pour mettre à jour : supprimer l'ancien dossier `Prepared`, dézipper le nouveau, redémarrer le jeu.
Les presets et réglages sont gardés (ils sont dans le dossier `WTF`, pas dans celui de l'addon).

## À tester

Cochez ce que vous avez essayé, notez ce qui vous a surpris. Pas besoin de tout faire.

**1. Premier lancement**
- [ ] `/prep` ouvre la fenêtre. L'accueil propose de partir des presets WoWSims de la classe du personnage.
- [ ] Créer un preset, ajouter quelques consommables (« Ajouter un consommable », ou glisser un
      objet des sacs sur la fenêtre), régler combien en garder.
- [ ] Les textes sont en français, rien ne déborde des boutons ou des listes.

**2. Le tracker**
- [ ] Il montre les buffs avec le temps restant, ce qui manque, et combien il en reste dans les sacs.
- [ ] Un buff passe en orange quand il faut le rebuff.
- [ ] Clic sur une ligne (hors combat) : utilise le consommable, au relâchement du clic. Hors instance, le
      premier clic demande une confirmation.
- [ ] Réglages : position (flottant, déplaçable une fois déverrouillé), échelle, couleurs.
- [ ] L'onglet Réglages, allégé : un seul verrou, un seuil de rebuff en « min par heure de buff », une
      échelle commune aux fenêtres. Rôles, « Afficher tous les consommables » et rangs inférieurs sont
      dans le menu « Ajouter un consommable ». Rien ne manque ?
- [ ] Clic droit sur le tracker (verrouillé ou non) : son menu s'ouvre à côté, pas par-dessus.
- [ ] Mettre le tracker dans un coin de l'écran, puis en mode compact (« Centrer à l'écran » dans son
      rouage) : chaque forme garde sa propre place.
- [ ] En combat : le tracker se masque, puis revient à jour à la fin du combat (Réglages > Masquer en
      combat). En préparation, il reste affiché.
- [ ] Clic droit sur le bouton de la minicarte : un menu (Réglages, Afficher le tracker, Verrouiller le
      tracker, Cliquer à travers le tracker, mode light, Préparer). L'icône est
      grisée quand le tracker est masqué.
- [ ] `/prep minimap` affiche ou masque le bouton de la minicarte, `/prep help` liste les commandes.

**3. Le bouton de rebuff**
- [ ] Chaque appui utilise le consommable suivant. Ordre attendu : parchemins / rhums,
      puis pierres et huiles d'arme, puis la nourriture, puis les élixirs pendant le repas, puis le
      chili après le repas, et le **flacon en dernier** (s'il n'est pas marqué « Manuel »).
- [ ] Dans l'éditeur, la petite flèche en bas ouvre le tiroir d'ordre : les icônes suivent l'ordre
      réel des appuis.
- [ ] Mode light : marquer des consommables « Light » (sur leur ligne dans l'éditeur), puis cliquer
      sur la plume dans l'en-tête du tracker. Le bouton n'utilise plus que ceux-là, les autres
      qui donnent un buff passent dans une ligne « hors du mode light » (les potions, explosifs,
      bandages... gardent leur propre ligne).
- [ ] Un consommable marqué « Manuel » : le bouton le saute, un clic sur sa ligne dans le tracker
      l'utilise. Les flacons et les buffs des Terres foudroyées le sont dès leur ajout ; un clic sur
      « Manuel » (sur leur ligne dans l'éditeur) l'enlève.
- [ ] En marchant : la nourriture et les pierres / huiles attendent (icône grisée « à l'arrêt »).
- [ ] Hors instance : le premier appui demande une confirmation (protection contre les clics par
      erreur).
- [ ] Lui associer une touche (Réglages > Bouton de rebuff > Raccourci). Puis « Afficher le prochain
      consommable » > « Touche seule (contour du tracker) » : le bouton disparaît, la touche marche
      toujours. Grisé sans touche.
- [ ] Le déverrouiller (clic droit dessus > « Verrouiller le bouton de rebuff ») : voile vert et
      cadenas ouvert, un clic ne lance rien. Le faire glisser près du tracker : des emplacements
      s'allument, il s'ancre au plus proche. Lâché loin, il reste flottant ; clic droit > « Ancrer au
      tracker » le ramène. Le reverrouiller : il relance les consommables.
- [ ] Tracker dans un coin de l'écran : le bouton ancré passe du côté où il a la place, et revient
      quand le tracker s'éloigne du bord.
- [ ] En combat : le bouton se masque, ancré ou flottant.

**4. Les buffs de raid** (en groupe)
- [ ] Onglet « Buffs de raid » : les buffs que le groupe peut donner, et ce qui manque.
- [ ] En combat, si le tracker reste affiché : leur section disparaît, puis revient à la fin.
- [ ] Avec des paladins : les bénédictions attendues selon leur nombre.

**5. Préparer un raid** (en capitale ou banque ouverte, avec un preset actif)
- [ ] Le bouton « Préparer » en bas du tracker : un clic lance la préparation. Le tracker liste
      chaque consommable et où le trouver (banque, courrier, autres personnages, à acheter).
- [ ] À l'hôtel des ventes avec Auctionator : bouton « Liste Auctionator », clic sur une ligne pour
      la chercher. Un achat doit être compté dans la boîte aux lettres.
- [ ] Clic sur le même bouton en bas (« Arrêter la préparation ») : arrête la préparation.

**6. Préparer pour un autre personnage** (avec un reroll)
- [ ] Menu des presets > « Préparer pour » : choisir le preset d'un autre de vos personnages.
- [ ] À la boîte aux lettres : « Envoyer à… », dans la fenêtre Courrier, ouvre un résumé. Le vérifier, puis
      cliquer sur Envoyer.

**7. La banque et le courrier**
- [ ] À l'ouverture de la banque ou de la boîte aux lettres, une fenêtre s'affiche à côté, toujours,
      avec ou sans preset actif. Le preset se choisit en haut.
- [ ] « Prendre ce qui manque » : le compte exact à la banque. Au courrier, les pièces jointes se
      prennent en entier : un éventuel surplus est annoncé sur le bouton.
- [ ] « Déposer le surplus » et « Tout déposer » à la banque, « Envoyer le surplus » et « Tout
      envoyer » au courrier. En préparation, « Tout déposer » et « Tout envoyer » sont grisés
      (leur info-bulle dit pourquoi) et « Préparer » devient « Arrêter la préparation ».
- [ ] Le résumé avant l'envoi : destinataire, objets, port. Un seul clic envoie tous les courriers ;
      « Arrêter » s'arrête au courrier en cours.
- [ ] Un destinataire qui n'est ni un de vos personnages ni un favori : une confirmation est demandée avant
      l'envoi. Un favori (un personnage d'un autre compte) : aucune.
- [ ] Reroll banque (rouage de la fenêtre, ou Réglages > Banque et courrier) : le destinataire est rempli.
- [ ] Le tiret en haut de la fenêtre la réduit en une icône sur le côté de la banque ou de la boîte aux
      lettres, un clic la déplie. Le choix est retenu séparément pour la banque et le courrier.
- [ ] Avec un addon de sacs ou de courrier : la fenêtre se place bien à côté de la sienne.

**8. Partager**
- [ ] Le bouton à côté du nom du preset met un lien dans le chat. Un ami avec l'addon clique
      dessus : il reçoit le preset à importer.

## Signaler un problème

Sur la page *Issues* du dépôt GitHub (ou directement à Malström). Indiquez :
- ce que vous faisiez, ce que vous attendiez, ce qui s'est passé ;
- votre classe, client français ou anglais ;
- l'erreur copiée depuis BugSack s'il y en a une ;
- une capture d'écran si c'est visuel.

Les idées et les « c'est pas clair » sont aussi utiles que les bugs.
