# Bêta de Prepared : quoi tester

Merci de tester ! L'addon fonctionne, mais il n'a été utilisé que par une seule personne. Le but
de la bêta : trouver ce qui casse ou ce qui n'est pas clair chez quelqu'un d'autre, surtout en
**client français**.

## Installer

1. Télécharge le zip de la dernière version (page *Releases* du dépôt GitHub).
2. Dézippe-le dans `World of Warcraft\_forever_\Interface\AddOns` : ça crée un dossier `Prepared`.
3. **Redémarre complètement le jeu** (un `/reload` ne suffit pas pour un nouvel addon).
4. Installe aussi **BugSack** et **BugGrabber** (CurseForge) : ils attrapent les erreurs Lua, que tu
   pourras copier dans ton rapport.
5. Conseillé : **Auctionator**, pour tester les listes d'achats.

Pour mettre à jour : supprime l'ancien dossier `Prepared`, dézippe le nouveau, redémarre le jeu.
Tes presets et réglages sont gardés (ils sont dans le dossier `WTF`, pas dans celui de l'addon).

## À tester

Coche ce que tu as essayé, note ce qui t'a surpris. Pas besoin de tout faire.

**1. Premier lancement**
- [ ] `/prep` ouvre la fenêtre. L'accueil propose de partir des presets WoWSims de ta classe.
- [ ] Crée un preset, ajoute quelques consommables (« Ajouter un consommable », ou glisse un
      objet de tes sacs sur la fenêtre), règle combien en garder.
- [ ] Les textes sont en français, rien ne déborde des boutons ou des listes.

**2. Le tracker**
- [ ] Il montre tes buffs avec le temps restant, ce qui manque, et combien tu en as dans tes sacs.
- [ ] Un buff passe en orange quand il faut le rebuff.
- [ ] Clic sur une ligne (hors combat) : utilise le consommable, au relâchement du clic. Hors instance, le
      premier clic demande une confirmation.
- [ ] Réglages : position (flottant, déplaçable une fois déverrouillé), échelle, couleurs.
- [ ] En combat : le tracker se masque, puis revient à jour à la fin du combat (Réglages > Masquer en
      combat). En préparation, il reste affiché.
- [ ] Clic droit sur le bouton de la minicarte : un menu (Réglages, tracker, Afficher le prochain
      consommable, Verrouiller le tracker, Cliquer à travers le tracker, mode light, Préparer). L'icône est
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
- [ ] Associe-lui une touche (Réglages > Bouton de rebuff > Raccourci).

**4. Les buffs de raid** (en groupe)
- [ ] Onglet « Buffs de raid » : les buffs que ton groupe peut donner, et ce qui te manque.
- [ ] En combat, si le tracker reste affiché : leur section disparaît, puis revient à la fin.
- [ ] Avec des paladins : les bénédictions attendues selon leur nombre.

**5. Préparer un raid** (en capitale ou banque ouverte, avec un preset actif)
- [ ] Le bouton « Préparer » en bas du tracker : un clic lance la préparation. Le tracker liste
      chaque consommable et où le trouver (banque, courrier, tes autres persos, à acheter).
- [ ] À l'hôtel des ventes avec Auctionator : bouton « Liste Auctionator », clic sur une ligne pour
      la chercher. Un achat doit être compté dans ta boîte aux lettres.
- [ ] Clic sur le même bouton en bas (« Arrêter la préparation ») : arrête la préparation.

**6. Préparer pour un autre perso** (si tu as un reroll)
- [ ] Menu des presets > « Préparer pour » : choisis un preset d'un autre de tes persos.
- [ ] À la boîte aux lettres : « Envoyer à… », dans la fenêtre Courrier, ouvre un résumé. Vérifie, puis
      clique sur Envoyer.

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
- [ ] Un destinataire qui n'est ni un de tes personnages ni un favori : une confirmation est demandée avant
      l'envoi. Un favori (un personnage d'un autre compte) : aucune.
- [ ] Reroll banque (rouage de la fenêtre, ou Réglages > Banque et courrier) : le destinataire est rempli.
- [ ] Le tiret en haut de la fenêtre la réduit en une icône sur le côté de la banque ou de la boîte aux
      lettres, un clic la déplie. Le choix est retenu séparément pour la banque et le courrier.
- [ ] Avec un addon de sacs ou de courrier : la fenêtre se place bien à côté de la sienne.

**8. Partager**
- [ ] Le bouton à côté du nom du preset met un lien dans le chat. Un ami avec l'addon clique
      dessus : il reçoit le preset à importer.

## Signaler un problème

Sur la page *Issues* du dépôt GitHub (ou directement à Malström). Indique :
- ce que tu faisais, ce que tu attendais, ce qui s'est passé ;
- ta classe, client français ou anglais ;
- l'erreur copiée depuis BugSack s'il y en a une ;
- une capture d'écran si c'est visuel.

Les idées et les « c'est pas clair » sont aussi utiles que les bugs.
