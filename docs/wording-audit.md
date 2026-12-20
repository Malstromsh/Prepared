# Audit du wording de Prepared

Rapport du 2026-12-18, sur la version 0.6.0-beta.9 (commit 5c6d8db). Aucun fichier
de code ni de locale n'a été modifié : ce document propose, l'auteur tranche ligne par ligne.

Périmètre : les 831 clés `L["..."]` du code avec leur français de `Locales.lua`
(35 sans traduction), les deux raccourcis (`Rebuff.lua:1134-1136`, `Bindings.xml`),
le titre et les notes de `Prepared.toc`, les étapes de l'accueil (`Commands.lua:362`)
et les noms d'icônes de preset (`ConfigUI.lua:1066`).

Remarque sur l'exemple de départ : "Hide this icon" n'existe pas dans le code. Le
libellé actuel est la case "Show the minimap button" (`ConfigUI.lua:3202`), et la
convention des addons de référence donne "Show minimap button" (voir 4.1).

Les colonnes "Raison" utilisent ces abréviations : **REF** (usage d'un addon ou du
client cité), **INC** (incohérence interne), **LONG** (trop long pour sa place),
**TOUR** (tournure peu naturelle), **FORM** (forme de case à cocher).

---

## 1. Top 20 des changements les plus visibles

Classés par exposition : ce que le joueur voit à chaque session d'abord.

| # | Où | Actuel EN / FR | Proposé EN / FR | Raison |
|---|----|----------------|-----------------|--------|
| 1 | Réglages, Général | Show the minimap button / Afficher le bouton de la minicarte | **Show minimap button** / (inchangé) | REF DBM `L.EnableMiniMapIcon = "Show minimap button"`, EllesmereUI FR "Afficher le bouton de la minicarte" |
| 2 | Toutes les cases "Show the ..." (8 cases) | Show the tracker..., Show the title... | **Show tracker...**, **Show title...** (sans article) | FORM : 0 "Show the" sur 46 cases DBM, 0 sur 26 SUF, 1 sur 47 ElvUI |
| 3 | Éditeur, pastille et menu | Manual / Use manually ; FR Main / À la main | **Manual** partout / **Manuel** partout | INC : trois noms pour une notion, "Main" seul est ambigu (main droite, main gauche) |
| 4 | Éditeur, Activation | Auto / Off / Always ; FR Auto / Off / Toujours | **Auto / Never / Always** ; FR **Auto / Jamais / Toujours** | INC : "Off" mêlé à "manual only" (menu) et "forced by hand" (import) ; "Off" non traduit |
| 5 | Réglages, Tracker | Size (curseur en %) / Taille | **Scale** / **Échelle** | REF BT4, Quartz, SUF, Details, DBM : "Scale" / "Échelle" ; INC : l'aide dit déjà "scale" |
| 6 | Réglages, Craft or buy | Size (curseur en %) / Taille | **Scale** / **Échelle** | idem 5 |
| 7 | Fenêtre /prep, curseur | Window size / Taille de la fenêtre | **Window scale** / **Échelle de la fenêtre** | idem 5 ; son infobulle parle de "scale" |
| 8 | Réglages, sous-titres | Look / Apparence | **Appearance** / (inchangé) | REF EllesmereUI "Appearance" / "Apparence" ; "Look" n'apparaît dans aucune référence |
| 9 | Réglages, Tracker | Refresh a buff under / Rebuff sous | **Rebuff threshold** / **Seuil de rebuff** | INC : le menu Reset dit déjà "refresh threshold" / "seuil de rebuff" ; trois verbes (refresh, due, rebuff) |
| 10 | Réglages, Tracker | Show only what needs a refresh (hides when all is up) | **Only show missing buffs** / N'afficher que les buffs manquants (depuis la beta.13 ; avant : Show only rebuffs due) | INC (même notion que 9), TOUR |
| 11 | Réglages, Tracker | Floating tracker grows / Le tracker flottant s'agrandit | **Growth direction** / **Sens d'agrandissement** | REF ElvUI "Growth Direction", SUF "Growth", DBM FR "Direction de croissance" ; TOUR (phrase coupée par la liste) |
| 12 | Réglages, Tracker | Docked on the / Ancré du côté | **Side** / **Côté** | TOUR : début de phrase complété par la liste déroulante |
| 13 | Réglages, Tracker | Show the Prepare button outside capital cities too / Afficher aussi le bouton **Prepare** hors des capitales | Show Prepare button outside capitals / Afficher aussi le bouton **Préparer** hors des capitales | INC : le bouton s'appelle "Préparer" en français |
| 14 | Réglages, Rebuff button | Outside instances, ask before the first use (misclick protection) | **Confirm first use outside instances** / **Confirmer la première utilisation hors instance** | LONG (98 car. en FR), FORM |
| 15 | Réglages, Rebuff button | Show the header (drag, close); without it, right-drag moves it | **Show header (drag, close)** + la suite dans l'aide | LONG, FORM |
| 16 | Menu du bouton de rebuff | Turn it off on this character / Le désactiver sur ce personnage | **Hide on this character** / **Masquer sur ce personnage** | INC : la case des réglages dit "Show ... on this character" |
| 17 | Éditeur, mode light | Light mode / Mode light ; pastille Light / Light | (EN inchangé) / **Mode allégé**, pastille **Allégé** | TOUR : seul anglicisme non usuel du FR ; "Main" (pastille voisine) est, lui, traduit. Alternative : garder "light" |
| 18 | Raccourcis (Échap > Raccourcis) | Use the next consumable ; Light mode on or off | **Rebuff (next consumable)** ; **Toggle light mode** / **Rebuff (prochain consommable)** ; **Activer/désactiver le mode allégé** | REF Details `STRING_KEYBIND_TOGGLE_WINDOWS` "Toggle All", ElvUI "Toggle Bags" ; le nom doit dire ce que fait la touche, sous l'en-tête Prepared |
| 19 | Fenêtre Craft or buy, FR | Crafter ou acheter, crafter, craft, crafts | **Fabriquer ou acheter**, fabriquer, fabrication | REF Auctionator FR "Afficher les coûts de fabrication", client `PROFESSIONS_CRAFTING` "Artisanat". Nom publié : voir glossaire |
| 20 | Tiroir d'ordre, titre | Order of the rebuff button / Ordre du bouton de rebuff | **Rebuff order** / **Ordre de rebuff** | INC : le changelog publié dit "Rebuff order preview" |

---

## 2. Sources consultées

Priorité aux paquets réellement installés (ils contiennent les traductions frFR
injectées par CurseForge, absentes des dépôts GitHub).

| Addon | Fichiers lus | Statut |
|-------|--------------|--------|
| Bartender4 4.19.3 | `_forever_/Interface/AddOns/Bartender4/locale/enUS.lua`, `frFR.lua` | lu en entier. Le dépôt GitHub (`raw.githubusercontent.com/Nevcairiel/Bartender4/master/locale/*.lua`) ne contient qu'un marqueur `@localization@` |
| Quartz 3.8.0 | `_forever_/.../Quartz/locale/enUS.lua`, `frFR.lua` | lu en entier (même remarque GitHub) |
| Shadowed Unit Frames v4.6.18 | `_forever_/.../ShadowedUnitFrames/localization/enUS.lua`, `frFR.lua` | lu en entier (même remarque GitHub) |
| DBM 12.1.30 | GitHub `DeadlyBossMods/DeadlyBossMods/master/DBM-GUI/localization.en.lua`, `.fr.lua`, `DBM-Core/localization.en.lua`, `.fr.lua` | lu en entier ; le FR de DBM-Core est marqué "AI translated (check me)" par ses auteurs |
| Details! | `_anniversary_/.../Details/locales/Details-enUS.lua`, `Details-frFR.lua` | lu en entier (absent de `_forever_`) |
| WeakAuras | `_anniversary_/.../WeakAuras/Locales/frFR.lua`, `WeakAurasOptions/Locales/enUS.lua`, `frFR.lua` | lu en entier (absent de `_forever_`) |
| ElvUI | GitHub `tukui-org/ElvUI/main/ElvUI_Options/Locales/enUS.lua`, `frFR.lua`, `ElvUI/Locales/frFR.lua` | lu en entier |
| EllesmereUI 10.2 | GitHub `EllesmereGaming/EllesmereUI/main/EllesmereUILocales/frFR.lua` | lu en entier (le paquet installé n'a pas de fichier frFR séparé) |
| Auctionator 360 | `_forever_/.../Auctionator/Locales/enUS.lua`, `frFR.lua` | lu en entier (le dépôt GitHub cité dans la demande renvoie 404) |
| LibDBIcon-1.0 | https://www.wowace.com/projects/libdbicon-1-0 | lu : aucune chaîne localisée. La doc dit "create a minimap icon" ; le libellé visible est laissé à chaque addon |
| Client WoW | GitHub `Ketho/BlizzardInterfaceResources`, branches `classic_era` et `live`, `Resources/GlobalStrings/enUS.lua`, `frFR.lua` | lu (recherche par clé). townlong-yak.com : 404 |
| Baganator, Syndicator | installés, mais sans fichier de locale lisible séparément | non utilisés |

Toutes les citations ci-dessous sont recopiées de ces fichiers. Termes du client
(branche `classic_era`, sauf mention) :

| Clé | EN | FR |
|-----|----|----|
| `SETTINGS` | Settings | Réglages |
| `KEY_BINDINGS` / `KEY_BINDING` | Key Bindings / Key Binding | Raccourcis / Raccourci |
| `NOT_BOUND` | Not Bound | Pas d'association |
| `SHOW` / `HIDE` | Show / Hide | Afficher / Cacher |
| `LOCK_FRAME` | Lock Frame | Verrouiller le cadre |
| `RESET` | Reset | Réinitialiser |
| `RELOADUI` | Reload UI | Recharger |
| `MINIMAP_LABEL` | Minimap | Minicarte |
| `BANK`, `MAIL_LABEL`, `BUTTON_LAG_AUCTIONHOUSE` | Bank, Mail, Auction House | Banque, Courrier, Hôtel des ventes |
| `BAG_FILTER_CONSUMABLES` | Consumables | Consommables |
| `PROFESSIONS_CRAFTING` (live seulement) / `CREATE_ALL` | Crafting / Create All | Artisanat / Tout créer |
| `BUFFOPTIONS_LABEL` | Buffs and Debuffs | Améliorations et affaiblissements |
| `PARTY`, `RAID`, `SOLO` | Party, Raid, Solo | Groupe, Raid, Solo |
| `MAINHANDSLOT` / `SECONDARYHANDSLOT` | Main Hand / Off Hand | Main droite / Main gauche |
| `ERR_NOT_IN_COMBAT` | You can't do that while in combat | Impossible de faire ceci tout en combattant. |

---

## 3. Glossaire proposé

### 3.1 Noms publiés dans le changelog de la beta.9

| Nom publié | Décision proposée | Raison |
|------------|-------------------|--------|
| **Light mode** | EN : **garder**. FR : passer de "Mode light" à **"Mode allégé"** (pastille "Allégé") | L'anglais est court et clair. En français, aucune référence ne laisse un adjectif anglais dans un libellé (WA FR, EllesmereUI FR traduisent tout sauf les noms propres), et "Main", sa voisine, est traduite. À mesurer : "Allégé" est plus large que "Light" dans la pastille (`GetStringWidth`). Si le terme "light" est déjà ancré chez les joueurs FR, le garder reste défendable. |
| **Manual consumables** | EN : **garder "Manual"**, et l'utiliser aussi pour l'entrée de menu ("Use manually" devient "Manual"). FR : **"Manuel"** partout (pastille, menu, infobulles) | EllesmereUI FR traduit "Manual" par "Manuelle". "Main" seul se lit comme "main droite / main gauche", deux mots déjà sur la même ligne (pastilles MD / MG). |
| **Rebuff order preview** | EN : **garder** ; le titre du tiroir devient "Rebuff order" et /prep perf dit "rebuff order preview" au lieu de "Order drawer". FR : **"Aperçu de l'ordre de rebuff"**, titre "Ordre de rebuff" | Aujourd'hui trois noms : changelog "Rebuff order preview", titre "Order of the rebuff button", /prep perf "Order drawer". |
| **Craft or buy** | EN : **garder**. FR : **"Fabriquer ou acheter"** au lieu de "Crafter ou acheter" | REF Auctionator FR "coûts de fabrication", "Informations sur la fabrication" ; client "Artisanat", "Tout créer". "Crafter" est du jargon de joueur, pas d'interface. Changement de nom publié en FR : à décider (le changelog CurseForge est en anglais, donc aucune note publiée ne change). |

### 3.2 Un terme par notion

| Notion | EN | FR | Référence |
|--------|----|----|-----------|
| la liste des buffs à l'écran | tracker | tracker | Details FR garde "Tracker de niveau d'objet" ; ElvUI FR traduit "Totem Tracker" par "Suivi des totems". "tracker" est déjà partout dans Prepared : garder |
| le bouton unique | rebuff button | bouton de rebuff | interne ; "rebuff" n'est dans aucune référence, mais "buff" est gardé en FR par Quartz ("Couleur du buff") |
| remettre un buff | rebuff (verbe et nom), pour le bouton et le seuil ; un réglage parle de "missing buffs" | rebuff ; "à rebuff" | interne. À la place de "refresh" et "needs a refresh" (voir 5.1) |
| seuil d'alerte | rebuff threshold | seuil de rebuff | interne (déjà dans l'aide du Reset) |
| bouton de la minicarte | minimap button | bouton de la minicarte | REF DBM "Show minimap button", EllesmereUI "Show Minimap Button" / "Afficher le bouton de la minicarte". Details et WA disent "icon" : "button" est majoritaire chez les références qui l'affichent dans une case |
| preset | preset | preset | Details FR "préréglage", WA FR "Préréglé", BT4 FR "Préétablis" : aucun accord entre références. "preset" est le nom de l'addon dans tous ses textes : garder |
| consommable | consumable | consommable (jamais "conso") | client `BAG_FILTER_CONSUMABLES` "Consommables" ; DBM FR "Vérification des consommables" |
| préparer (avant le raid) | Prepare / preparing | Préparer / en préparation | interne ; le FR doit dire "Préparer" partout, bouton compris |
| mode light | light mode | mode allégé | voir 3.1 |
| consommable manuel | Manual | Manuel | voir 3.1 |
| activation d'un preset | Auto / Never / Always | Auto / Jamais / Toujours | voir 5.3 |
| buffs de groupe | raid buffs | buffs de raid | EllesmereUI FR "améliorations de raid" (terme du client) ; les joueurs et Quartz FR disent "buff". Garder "buffs de raid" |
| réglages | Settings | Réglages | client `SETTINGS` "Réglages" ; DBM FR "Réglages" 16 fois. Déjà cohérent dans Prepared |
| raccourci clavier | key binding (libellé court : Key) | raccourci (dans une phrase : touche) | client `KEY_BINDINGS` "Raccourcis" ; ElvUI FR "Mode raccourcis" |
| liste d'achats | shopping list | liste d'achats | Auctionator `SHOPPING_LIST` "Shopping List" / "Liste d'achats" |
| ligne d'achats (tracker) | shopping line | ligne d'achats | interne |
| hôtel des ventes | auction house (AH en court) | hôtel des ventes (HV en court) | client |
| fabriquer | craft (verbe), craft (nom : une fabrication) | fabriquer, fabrication | Auctionator FR, client "Artisanat" |
| composant | reagent | composant | Prepared dit déjà "composant" ; cohérent |
| sacs, banque, courrier | bags, bank, mail | sacs, banque, courrier | client |
| autres personnages | alts (court), other characters | rerolls (court), autres personnages | "reroll" est l'usage FR des joueurs ; garder |
| ancré / flottant | docked / floating | ancré / flottant | Details "Attach" ; ElvUI "Movers" ; aucun terme commun. Garder, cohérent dans Prepared |
| verrouiller | lock | verrouiller | client `LOCK_FRAME` ; Quartz, Details, WA FR |
| échelle | scale | échelle | BT4, Quartz, SUF, Details, WA, DBM |
| apparence | appearance | apparence | EllesmereUI |
| disposition compacte | compact layout | disposition compacte | BT4 FR "Layout" / "Disposition" |
| masquer | hide | masquer | ElvUI FR 28 "Masquer" contre 1 "Cacher", EllesmereUI 91 contre 5. Le client dit "Cacher", BT4 aussi ; Prepared dit "Masquer" : garder |
| afficher | show | afficher | toutes les références FR |

---

## 4. Conventions observées chez les références

### 4.1 Cases à cocher (EN)

- **"Show X" sans article** domine nettement. Comptage des libellés commençant par
  "Show the" sur tous les "Show ..." : DBM-GUI 0/46, SUF 0/26, WeakAurasOptions 0/20,
  Quartz 1/26, ElvUI Options 1/47, Bartender4 3/6. Exemples : "Show minimap button",
  "Show spell targets" (DBM) ; "Hide in Combat", "Hide Border" (BT4) ; "Show Border",
  "Show Status Bar" (Details).
- Majuscules : Title Case chez BT4, ElvUI, Details, EllesmereUI ; casse de phrase chez
  DBM ("Show minimap button") et une partie de SUF ("Lock frames"). Prepared est
  entièrement en casse de phrase : **garder la casse de phrase** (DBM), le changement de
  casse coûterait toutes les clés pour un gain faible.
- Verbes en tête : Show, Hide, Enable, Lock. Les noms seuls existent pour les états
  ("Rounded Corners", "Compact Mode") : acceptables pour "Compact layout".
- Les explications vont dans l'infobulle (BT4 : "Hide the Hotkey on the buttons of this
  bar." en description), pas entre parenthèses dans la case.

### 4.2 Cases à cocher (FR)

- Infinitif, casse de phrase : "Afficher le bouton de la minicarte" (EllesmereUI),
  "Afficher les annonces dans la fenêtre de discussion" (DBM), "Masquer en combat"
  (ElvUI). Article gardé en français. Prepared suit déjà cette forme.
- Personne : jamais "tu" dans aucune référence (0 occurrence dans les 9 fichiers FR) ;
  "vous" dans les descriptions. Prepared, impersonnel, est conforme.

### 4.3 Indications de clic

- Details : "left click: open options panel" ; BT4 "Right-click to open the options
  menu" / "Clic droit pour ouvrir le menu des options". Prepared écrit "Click: X" /
  "Clic : X", la forme de Details : **garder**, en séparant chaque clic sur sa ligne
  (minicarte, voir 7.10).

### 4.4 Messages du chat et aide des commandes

- DBM : une ligne par commande, "/dbm unlock: Shows a movable status bar timer (alias:
  move)." Prepared imprime une seule ligne de 16 commandes sans description, et sans
  français. Proposition en 8.
- Combat : SUF "Unit frames cannot be unlocked while in combat." /
  "Les cadres d'unité ne peuvent pas être déverrouillés en combat." Prepared :
  "key bindings cannot change in combat" / "les raccourcis ne peuvent pas changer en
  combat" : conforme.

---

## 5. Incohérences internes

1. **refresh / due / rebuff** pour "un buff à refaire" : "Show only what needs a
   refresh", "Refresh a buff under", "A buff turns orange when it needs a refresh",
   "Due again (orange, rebuff button) under", "the next consumable due", "nothing due",
   et "refresh threshold" dans le Reset. Le français dit déjà "rebuff" partout.
   Proposition : EN "rebuff" ("to rebuff"), jamais "due" ; un réglage dit "missing buffs".
2. **Prepare / Préparer** : le bouton s'appelle "Préparer" en français, mais la case des
   réglages dit "le bouton Prepare" (`ConfigUI.lua:3269`).
3. **Manual** : pastille "Manual" / "Main", menu "Use manually" / "À la main",
   infobulle "mark it Manual" / "la marquer À la main", et, pour un preset,
   "manual only" / "manuel uniquement" qui désigne autre chose (Activation Off).
4. **Activation Off** : liste déroulante "Off" (sans FR), menu des presets
   "manual only", import "Not automatic (forced by hand)" / "Pas automatique (forcé à la
   main)", infobulle "Never activates by itself". Quatre formulations.
5. **Size / scale** : les curseurs du tracker et de Craft or buy s'appellent "Size" et
   affichent un pourcentage (échelle) ; celui du bouton de rebuff aussi "Size", en
   pixels (vraie taille) ; l'aide du Reset dit "scale" ; le curseur de la fenêtre /prep
   dit "Window size" et son infobulle "its own scale".
6. **Look / Appearance** : EN "Look" (section, ligne, menu Reset "Look and position"),
   FR déjà "Apparence".
7. **conso / consommable** en FR : "consos" dans 12 textes (aide de Craft or buy,
   bannière bêta, Place dans les sacs, Réinitialiser...) contre "consommable" ailleurs.
8. **perso / personnage** en FR : "Ce perso", "Aucun sur les persos", "compte aussi les
   autres persos" (CraftUI) contre "personnage" partout ailleurs.
9. **crafter / fabriquer** en FR : "à fabriquer" dans l'infobulle de "Keep in bags",
   "crafter" ailleurs.
10. **Ordre du bouton de rebuff** : trois noms (5.1 du glossaire).
11. **Fill mail / Fill the mail** : bouton "Fill mail", titre de son infobulle
    "Fill the mail" (même FR "Remplir le courrier" : seul l'anglais diffère).
12. **Rebuff button off** : menu "Turn it off on this character", réglage "Show the
    rebuff button on this character", infobulle de retour "Back with /prep button".
13. **Key / Rebuff key / key binding** : ligne "Key", titre du capteur "Rebuff key",
    infobulle "Click or key binding"; FR "Touche" et "raccourci" mêlés.
14. **Enabled / Disable** pour un consommable : case "Enabled" dans le menu, légende
    "Disable" dans l'aide des lignes (`ConfigUI.lua:1381`), "disabled (right-click to
    enable)" sur la ligne. Le verbe de la légende devrait être le nom de la case :
    "Enabled".
15. **Light non traduit, Main traduit** (pastilles voisines de l'éditeur).

---

## 6. Libellés trop longs pour leur place

Cases à cocher et lignes des Réglages (largeur fixe d'une colonne). Longueur en
caractères, FR entre parenthèses.

| Libellé | Long. | Proposition |
|---------|-------|-------------|
| Outside instances, ask before the first use (misclick protection) | 66 (98) | Confirm first use outside instances / Confirmer la première utilisation hors instance |
| Hide the tracker and the rebuff button when no preset is active | 63 (73) | Hide tracker and rebuff button without an active preset / Masquer le tracker et le bouton de rebuff sans preset actif |
| The flask after the meal (else with the elixirs, while eating) | 62 (65) | Flask after the meal (else while eating) / Flacon après le repas (sinon pendant) |
| Show the header (drag, close); without it, right-drag moves it | 61 (84) | Show header (drag, close) / Afficher l'en-tête (glisser, fermer) ; la suite dans l'aide de la section |
| Show all consumables (every class, role, rank and level) | 56 (67) | Show all consumables (no filter) / Afficher tous les consommables (sans filtre) ; le détail est déjà dans l'aide |
| Show only what needs a refresh (hides when all is up) | 53 (64) | Only show missing buffs / N'afficher que les buffs manquants |
| Show the Prepare button outside capital cities too | 50 (53) | Show Prepare button outside capitals / Afficher aussi le bouton Préparer hors des capitales |
| Use the compact layout (icons and times only) | 45 (56) | Compact layout (icons and timers only) / Disposition compacte (icônes et durées seulement) |

Ailleurs :

- Infobulle de la minicarte : "Click: presets. Right-click: hide the tracker and the
  button." sur une ligne : deux lignes (7.10).
- Ligne d'aide /prep : 230 caractères sur une ligne de chat (8).

---

## 7. Tableaux par zone

Seules les lignes à changer sont listées. Dans chaque zone : libellés permanents,
puis infobulles et bulles d'aide, puis phrases explicatives. Une ligne "Inchangés"
dit combien de libellés de la zone ont été jugés corrects.

### 7.1 Réglages : section Général

| Fichier:ligne | EN actuel | EN proposé | FR actuel | FR proposé | Raison |
|---|---|---|---|---|---|
| ConfigUI.lua:3195 | Look | Appearance | Apparence | (inchangé) | REF EllesmereUI ; INC 6 |
| ConfigUI.lua:3202 | Show the minimap button | Show minimap button | Afficher le bouton de la minicarte | (inchangé) | REF DBM, EllesmereUI ; FORM |
| ConfigUI.lua:3207 | For the roles | Roles | Pour les rôles | Rôles | TOUR (ligne de formulaire : un nom) ; client `ROLE` "Rôle" |
| ConfigUI.lua:3208 | Show all consumables (every class, role, rank and level) | Show all consumables (no filter) | Afficher tous les consommables (toute classe, rôle, rang et niveau) | Afficher tous les consommables (sans filtre) | LONG |
| ConfigUI.lua:3216 | Look: the classic look, or EllesmereUI's for its users. | Appearance: the classic one, or EllesmereUI's for its users. | Apparence : l'apparence classique, ou celle d'EllesmereUI pour ses utilisateurs. | (inchangé) | INC 6 |
| ConfigUI.lua:3217 | ...Show all lifts every filter. | ...Show all consumables lifts every filter. | ...Afficher tous lève tous les filtres. | ...Afficher tous les consommables lève tous les filtres. | renvoi au libellé exact de la case |
| ConfigUI.lua:3218 | Minimap button: also in minimap button collectors and info bars (Titan Panel...). | Minimap button: also in button bags and broker bars (Titan Panel, ChocolateBar...). | Bouton de la minicarte : aussi dans les collecteurs de boutons et les barres d'infos (Titan Panel...). | (inchangé) | TOUR ; "broker" est le terme LibDataBroker des addons d'infos (le commentaire de Minimap.lua cite déjà ChocolateBar) |
| ConfigUI.lua:3196 | Reload UI | (inchangé) | Recharger l'interface | (inchangé) | conforme : client `RELOADUI`, EllesmereUI FR |

Inchangés (compte approximatif) : environ 6 (Settings, General, Classic, Consumables offered, Show lower ranks, Reload UI).

### 7.2 Réglages : section Tracker

| Fichier:ligne | EN actuel | EN proposé | FR actuel | FR proposé | Raison |
|---|---|---|---|---|---|
| ConfigUI.lua:3224 | Show the tracker on this character | Show tracker on this character | Afficher le tracker sur ce personnage | (inchangé) | FORM |
| ConfigUI.lua:3227 | Hide the tracker and the rebuff button when no preset is active | Hide tracker and rebuff button without an active preset | Masquer le tracker et le bouton de rebuff quand aucun preset n'est actif | Masquer le tracker et le bouton de rebuff sans preset actif | LONG, FORM |
| ConfigUI.lua:3238 | Docked on the | Side | Ancré du côté | Côté | TOUR |
| ConfigUI.lua:2872 | Right of the character sheet / Left of the character sheet | Right of character sheet / Left of character sheet | À droite de la fiche du personnage / À gauche... | (inchangé) | allège la liste une fois le libellé "Side" posé |
| ConfigUI.lua:3248 | Floating tracker grows | Growth direction | Le tracker flottant s'agrandit | Sens d'agrandissement | REF ElvUI, SUF ; TOUR. Le "floating" peut passer dans l'infobulle |
| ConfigUI.lua:3240 | Downward / Upward | Down / Up | Vers le bas / Vers le haut | (inchangé) | REF BT4 "Up" / "Down" |
| ConfigUI.lua:3249 | Lock the floating tracker | Lock tracker (beta.13) | Verrouiller le tracker flottant | Verrouiller le tracker | FORM |
| ConfigUI.lua:3253 | Hide the floating tracker in combat | Hide floating tracker in combat | Masquer le tracker flottant en combat | (inchangé) | FORM ; REF BT4 "Hide in Combat" |
| ConfigUI.lua:3256 | Show only what needs a refresh (hides when all is up) | Only show missing buffs | N'afficher que les rebuffs à faire (masqué quand tout est actif) | N'afficher que les buffs manquants | INC 1 |
| ConfigUI.lua:3258 | Refresh a buff under | Rebuff threshold | Rebuff sous | Seuil de rebuff | INC 1 |
| ConfigUI.lua:2833 | Due again (orange, rebuff button) under | Rebuff when under (orange, rebuff button) | À rebuff (orange, bouton de rebuff) sous | (inchangé) | INC 1 |
| ConfigUI.lua:3259 | Show the title (preset name, settings button) | Show title (preset name, settings button) | Afficher le titre (nom du preset, bouton des réglages) | (inchangé) | FORM |
| ConfigUI.lua:3269 | Show the Prepare button outside capital cities too | Show Prepare button outside capitals | Afficher aussi le bouton Prepare hors des capitales | Afficher aussi le bouton Préparer hors des capitales | INC 2, LONG |
| ConfigUI.lua:3276 | Light mode key | (inchangé) | Touche du mode light | Raccourci du mode allégé | glossaire (raccourci, allégé) |
| ConfigUI.lua:3280 | Look | Appearance | Apparence | (inchangé) | INC 6 |
| ConfigUI.lua:3281 | Use the compact layout (icons and times only) | Compact layout (icons and timers only) | Utiliser la disposition compacte (icônes et durées seulement) | Disposition compacte (icônes et durées seulement) | FORM, LONG ; REF EllesmereUI "Compact Mode" |
| ConfigUI.lua:3283 | Size | Scale | Taille | Échelle | REF (curseur en %) ; INC 5 |
| ConfigUI.lua:3292 | shown | Show | affichée | Afficher | FORM (case à côté de "Border color") |
| ConfigUI.lua:2947 | Look and position | Appearance and position | Apparence et position | (inchangé) | INC 6 |
| ConfigUI.lua:3296 | Colors, border, scale, width, docked side, growth, title, compact layout, floating position. | (inchangé) | ...côté d'ancrage, sens d'agrandissement... | (inchangé) | déjà aligné sur les noms proposés |
| ConfigUI.lua:3297 | ...refresh threshold, only what needs a refresh, hiding in combat... | ...rebuff threshold, only missing buffs, hiding in combat... | ...rebuffs à faire seulement... | ...buffs manquants seulement... | INC 1 |
| ConfigUI.lua:3300 | A buff turns orange when it needs a refresh (Refresh a buff under). | A buff turns orange when it is about to fade (Rebuff threshold). | Un buff devient orange quand il faut le rebuff (Rebuff sous). | Un buff devient orange quand il va tomber (Seuil de rebuff). | INC 1 |
| ConfigUI.lua:3299 | Docked to the character sheet (shown with it) or floating anywhere. A missing consumable stays greyed... | (inchangé) | ...grisé avec le nombre dans les sacs... | (inchangé) | correct |

Inchangés : environ 10 (Tracker, Position, Placement, Content, Lines while preparing,
Width, Background color, Background while preparing, Border color, Always shown while preparing).

### 7.3 Réglages : section Rebuff button

| Fichier:ligne | EN actuel | EN proposé | FR actuel | FR proposé | Raison |
|---|---|---|---|---|---|
| ConfigUI.lua:3305 | Show the rebuff button on this character | Show rebuff button on this character | Afficher le bouton de rebuff sur ce personnage | (inchangé) | FORM |
| ConfigUI.lua:3309 | Key | (inchangé) | Touche | Raccourci | client `KEY_BINDING` "Raccourci" ; INC 13 |
| ConfigUI.lua:3308 | Rebuff key | Rebuff key binding | Touche de rebuff | Raccourci de rebuff | INC 13 |
| ConfigUI.lua:3310 | Outside instances, ask before the first use (misclick protection) | Confirm first use outside instances | Hors instance, demander avant la première utilisation (protection contre les clics par erreur) | Confirmer la première utilisation hors instance | LONG, FORM. "misclick protection" peut aller dans l'infobulle "Not in an instance" qui l'explique déjà |
| ConfigUI.lua:3313 | The flask after the meal (else with the elixirs, while eating) | Flask after the meal (else while eating) | Le flacon après le repas (sinon avec les élixirs, pendant le repas) | Flacon après le repas (sinon pendant) | LONG, FORM |
| ConfigUI.lua:3322 | Lock the position | Lock position | Verrouiller la position | (inchangé) | REF EllesmereUI "Lock Position" / "Verrouiller la position" ; FORM |
| ConfigUI.lua:3327 | Size | (inchangé, en px) | Taille | (inchangé) | vraie taille : garder |
| ConfigUI.lua:3329 | Show the header (drag, close); without it, right-drag moves it | Show header (drag, close) | Afficher l'en-tête (glisser, fermer) ; sans lui, glisser avec le clic droit le déplace | Afficher l'en-tête (glisser, fermer) | LONG ; "Without it, right-drag moves the button." passe dans l'aide de la section |
| ConfigUI.lua:3330 | Show the consumable after it too (small icon) | Show next consumable (small icon) | Afficher aussi le consommable d'après (petite icône) | Afficher le consommable suivant (petite icône) | FORM ; INC avec l'infobulle "Next: %s" / "Suivant : %s" |
| ConfigUI.lua:3332 | ...header, icon of the one after, floating position. | ...header, next consumable icon, floating position. | ...icône du consommable d'après... | ...icône du consommable suivant... | INC |
| ConfigUI.lua:3145 | Not bound | (inchangé) | Non associée | Pas d'association | client `NOT_BOUND` |
| ConfigUI.lua:3138 | Escape: cancel. Right-click: unbind. | (inchangé) | Échap : annuler. Clic droit : désassocier. | Échap : annuler. Clic droit : effacer le raccourci. | TOUR ("désassocier" absent du client et des références) |
| ConfigUI.lua:3083 | %s was bound to %s, now to the light mode | %s was bound to %s, now to light mode | ...maintenant au mode light | ...maintenant au mode allégé | glossaire |

Inchangés : environ 8 (Rebuff button, Position, Placement, Side of the tracker, Reset position,
Press a key..., Click, then press a key..., et l'aide d'ordre de la section).

### 7.4 Réglages : section Craft or buy et en-tête

| Fichier:ligne | EN actuel | EN proposé | FR actuel | FR proposé | Raison |
|---|---|---|---|---|---|
| ConfigUI.lua:3346 | Size | Scale | Taille | Échelle | REF ; INC 5 |
| ConfigUI.lua:3340 et partout ailleurs | Craft or buy | (inchangé) | Crafter ou acheter | Fabriquer ou acheter | glossaire 3.1 |
| ConfigUI.lua:3159 | General, tracker, rebuff button and Craft or buy | (inchangé) | Général, tracker, bouton de rebuff et Crafter ou acheter | Général, tracker, bouton de rebuff et Fabriquer ou acheter | glossaire |
| ConfigUI.lua:3348 | Buy a consumable or craft it: what each costs... | (inchangé) | Acheter une conso ou la crafter : ... | Acheter un consommable ou le fabriquer : ce que coûte chacun, ce qui est faisable avec le stock, les composants à acheter. | INC 7, 9 |
| ConfigUI.lua:3349 | A click on the price of buying or crafting it chooses... | (inchangé) | Un clic sur le prix d'achat ou de craft choisit, conso par conso. ...le marteau (crafté)... | Un clic sur le prix d'achat ou de fabrication choisit, consommable par consommable. ...le marteau (fabriqué)... | INC 7, 9 |
| ConfigUI.lua:3350 | ...or from a consumable's menu in the Presets tab. | (inchangé) | ...ou depuis le menu d'une conso dans l'onglet Presets. | ...ou depuis le menu d'un consommable dans l'onglet Presets. | INC 7 |
| ConfigUI.lua:2946 | Kept: the General section (look, minimap button, consumables offered)... | Kept: the General section (appearance, minimap button, consumables offered)... | ...(apparence, bouton de la minicarte, consos proposées)... | ...(apparence, bouton de la minicarte, consommables proposés)... | INC 6, 7 |

Inchangés : environ 11 (Reset all, Reset, Everything, Everything in this section et les
questions de confirmation, qui suivent la forme de DBM "Are you sure you want to reset
all settings for %s?" en plus court).

### 7.5 Fenêtre /prep : en-tête, menus des presets, Activation

| Fichier:ligne | EN actuel | EN proposé | FR actuel | FR proposé | Raison |
|---|---|---|---|---|---|
| ConfigUI.lua:797 et 3 autres | Off | Never | (sans FR) | Jamais | INC 4 ; "Auto / Never / Always" se lit d'un coup d'œil, et libère "Manual" pour les consommables |
| ConfigUI.lua:796 et 7 autres | Auto | (inchangé) | (sans FR) | Auto | à ajouter explicitement aux locales (aujourd'hui l'anglais s'affiche par défaut, même mot) |
| ConfigUI.lua:1038 | manual only | never auto | manuel uniquement | jamais auto | INC 3, 4 |
| ImportUI.lua:133 | Not automatic (forced by hand), | Never automatic, | Pas automatique (forcé à la main), | Jamais automatique, | INC 4 |
| ConfigUI.lua:2162 | Never activates by itself (Always still works). | Never activates by itself; Always turns it on anywhere. | Ne s'active jamais tout seul (Toujours fonctionne quand même). | Ne s'active jamais tout seul ; Toujours l'active partout. | TOUR |
| ConfigUI.lua:2164 | Used everywhere, whatever the conditions, until you pick Auto or Off. | ...until you pick Auto or Never. | ...jusqu'au choix d'Auto ou Off. | ...jusqu'au choix d'Auto ou Jamais. | INC 4 |
| ConfigUI.lua:2078 | Window size | Window scale | Taille de la fenêtre | Échelle de la fenêtre | REF ; INC 5 |
| ConfigUI.lua:1246 | Move up (checked first) | (inchangé) | Monter (vérifié en premier) | (inchangé) | correct |
| ConfigUI.lua:1104 | Themes | Icons | Thèmes | Icônes | TOUR : le sous-menu choisit l'icône du preset (titre "Preset icon") |
| ConfigUI.lua:1192 | Made by %s: only %s changes who sees it. Duplicate it for a copy of your own. | (inchangé) | Créé par %s : seul %s choisit qui le voit. Le dupliquer pour en avoir sa propre copie. | (inchangé) | correct |
| ConfigUI.lua:2203 | Switch preset, new, rename, duplicate, order, delete. | (inchangé) | Changer de preset, nouveau, renommer, dupliquer, ordre, supprimer. | (inchangé) | correct |

Inchangés : environ 31 (onglets Presets, Raid buffs, Settings ; New preset, Rename...,
Duplicate, Export..., Delete..., Import..., Empty preset..., Prepare for, Stop
preparing, Shared with, Activation, Where, Group, Instance type, Raid size, Places,
Talent spec, états Active / Preparing / Not here...).

### 7.6 Éditeur de preset : lignes, pastilles, menu d'une ligne

| Fichier:ligne | EN actuel | EN proposé | FR actuel | FR proposé | Raison |
|---|---|---|---|---|---|
| ConfigUI.lua:1380 (pastille) | Manual | (inchangé) | Main | Manuel | glossaire 3.1 ; INC 3 |
| ConfigUI.lua:1723 (menu) | Use manually | Manual | À la main | Manuel | INC 3 : l'entrée de menu porte le nom de la pastille, comme "Light" |
| ConfigUI.lua:1724 | Click: mark it Manual | (inchangé) | Clic : la marquer À la main | Clic : le marquer Manuel | INC 3 ; accord : "le" consommable (la ligne 1721 dit déjà "le marquer Light") |
| ConfigUI.lua:1379 (pastille) | Light | (inchangé) | Light | Allégé | glossaire 3.1 (à mesurer) |
| ConfigUI.lua:1721 | Click: mark it Light | (inchangé) | Clic : le marquer Light | Clic : le marquer Allégé | glossaire |
| ConfigUI.lua:1379 | in light mode, the rebuff button uses only these | (inchangé) | en mode light, le bouton de rebuff n'utilise que celles-là | en mode allégé, le bouton de rebuff n'utilise que ceux-là | glossaire ; accord avec "consommables" |
| ConfigUI.lua:1380 | the rebuff button skips it, you use it yourself | the rebuff button skips it: use it yourself | le bouton de rebuff la saute, à utiliser soi-même | le bouton de rebuff le saute, à utiliser soi-même | accord ("le" consommable) |
| ConfigUI.lua:1381 | Disable | Enabled | Désactiver | Activé | INC 14 : la légende nomme la case du menu |
| ConfigUI.lua:1720 | Part of the light mode: ...a key or /prep light limits the rebuff button to the consumables marked Light. | (inchangé) | Fait partie du mode light : ... marqués Light. | Fait partie du mode allégé : ... marqués Allégé. | glossaire |
| ConfigUI.lua:1521, 1522 | Move to the top / Move to the bottom | Move to top / Move to bottom | Placer en premier / Placer en dernier | (inchangé) | FORM (menus : pas d'article) |
| ConfigUI.lua:1407 | How many to have on you. ...(from the bank, to buy or craft). | (inchangé) | ...(à la banque, à acheter ou à fabriquer). | (inchangé, déjà "fabriquer") | référence pour INC 9 |
| ConfigUI.lua:1483 | Craft or buy... | (inchangé) | Crafter ou acheter... | Fabriquer ou acheter... | glossaire |
| ConfigUI.lua:2567, 2569, 2571 | ...to carry every consumable in your bags. | (inchangé) | ...toutes les consos dans les sacs... | ...tous les consommables dans les sacs... | INC 7 |
| ConfigUI.lua:885 | Add its consumables: ... | (inchangé) | Ajouter ses consos : ... | Ajouter ses consommables : ... | INC 7 |
| ConfigUI.lua:670 | If something looks off, turn that consumable off in the preset and let us know. | (inchangé) | Un comportement étrange ? Il suffit de désactiver la conso dans le preset et de le signaler. | ...de désactiver le consommable dans le preset et de le signaler. | INC 7 |
| ConfigUI.lua:2612 | Prices come from Auctionator's last scan, or from the vendor once you open its window. | (inchangé) | (correct) | (inchangé) | correct |
| ConfigUI.lua:2724 | disabled (right-click to enable) | (inchangé) | désactivé (clic droit pour activer) | (inchangé) | correct |

Inchangés : environ 40 (Keep in bags, Stack: %s, Main hand, Off hand, Replace with,
Add similar, Wowhead link, Link in chat, Remove, Search, Add consumable, Bag room,
What this preset costs, Full buff, A death, An hour...).

### 7.7 Tiroir d'ordre (Rebuff order preview)

| Fichier:ligne | EN actuel | EN proposé | FR actuel | FR proposé | Raison |
|---|---|---|---|---|---|
| OrderUI.lua:462 | Order of the rebuff button | Rebuff order | Ordre du bouton de rebuff | Ordre de rebuff | INC 10 |
| OrderUI.lua:463 | What each press uses, from the first to the last, for a full rebuff with no buff on. | (inchangé) | Ce qu'utilise chaque pression... | Ce qu'utilise chaque appui... | INC : "appui" partout ailleurs (Rebuff.lua, /prep perf) |
| OrderUI.lua:57 | Not marked Light: the rebuff button skips it in light mode. | (inchangé) | Pas marqué Light : ...en mode light. | Pas marqué Allégé : ...en mode allégé. | glossaire |
| Commands.lua:106 | Order drawer (a preset changed) | Rebuff order preview (a preset changed) | tiroir d'ordre (preset modifié) | aperçu de l'ordre de rebuff (preset modifié) | INC 10 |

Inchangés : environ 10 (les étapes Instant, Standing still, Seated, After the meal, Flask, Not during a fight...).

### 7.8 Tracker

| Fichier:ligne | EN actuel | EN proposé | FR actuel | FR proposé | Raison |
|---|---|---|---|---|---|
| TrackerUI.lua:995 | No preset for here | No active preset here | Aucun preset pour ici | Aucun preset actif ici | TOUR |
| TrackerUI.lua:957 | %d not in light mode | (inchangé) | %d hors du mode light | %d hors du mode allégé | glossaire |
| TrackerUI.lua:961 | The rebuff button leaves them until you are back in normal mode. | (inchangé) | (correct) | (inchangé) | correct |
| TrackerUI.lua:293 / Stock.lua:768 | Fill mail / Fill the mail | Fill mail (les deux) | Remplir le courrier | (inchangé) | INC 11 |
| TrackerUI.lua:187 | %d out of stock | (inchangé) | %d en rupture | %d épuisés | TOUR (vocabulaire de magasin) |
| TrackerUI.lua:106 | Click: search it and its reagents at the auction house, craft or buy | Click: Craft or buy, and search at the auction house | Clic : le chercher avec ses composants à l'hôtel des ventes, crafter ou acheter | Clic : Fabriquer ou acheter, et chercher à l'hôtel des ventes | glossaire ; nomme la fenêtre ouverte |
| TrackerUI.lua:348 | What is left to buy, with the counts: Auctionator's Shopping tab. One list, removed when you stop preparing. | (inchangé) | (correct, "Shopping" = nom de l'onglet Auctionator) | ...l'onglet Achats d'Auctionator... | REF Auctionator FR `CONFIG_SHOPPING_CATEGORY` "Achats" (nom affiché en FR) |
| TrackerUI.lua:1489 | Neither in the bags nor in the bank: ask Witch Doctor Mau'ari, in Everlook (Winterspring). | (inchangé) | ...à demander à Witch Doctor Mau'ari, à Everlook (Winterspring). | ...à Long-guet (Berceau-de-l'Hiver), nom du PNJ à relever en jeu | noms propres restés en anglais dans le texte FR ; Long-guet et Berceau-de-l'Hiver sont les noms usuels du client FR, non vérifiés dans une source lue ici |

Inchangés : environ 55 (All buffs up, All ready, Shopping: %s, bank?, OH/MH, Covered
by %s, Not active, In bags: %d (keep %d), Click: stop preparing...).

### 7.9 Bouton de rebuff (infobulle, menu, en-tête)

| Fichier:ligne | EN actuel | EN proposé | FR actuel | FR proposé | Raison |
|---|---|---|---|---|---|
| Rebuff.lua:862 | Turn it off on this character | Hide on this character | Le désactiver sur ce personnage | Masquer sur ce personnage | INC 12 |
| Rebuff.lua:868 | Back with /prep button, or in the Settings tab (Show the rebuff button on this character). | Back with /prep button, or in Settings (Show rebuff button on this character). | ...ou dans l'onglet Réglages (Afficher le bouton de rebuff sur ce personnage). | (inchangé) | suit le libellé proposé |
| Rebuff.lua:798 | Click or key binding: use the next consumable. | (inchangé) | Clic ou raccourci : utiliser le prochain consommable. | (inchangé) | correct, conforme au glossaire |
| Rebuff.lua:773 | Cooldown: %ds | (inchangé) | Recharge : %ds | Recharge : %d s | typographie FR (espace avant l'unité, comme "pendant %d s" de Core.lua) |
| Rebuff.lua:795 | Light mode | (inchangé) | Mode light | Mode allégé | glossaire |
| Rebuff.lua:680 | Buffs | (inchangé) | (sans FR) | Buffs | à ajouter explicitement |
| Rebuff.lua:477 | So that a click in town does not waste a flask. Settings: Rebuff button, to turn it off. | (inchangé) | (correct) | (inchangé) | correct |
| Rebuff.lua:716 | The cog: its settings. | (inchangé) | La roue dentée : ses réglages. | (inchangé) | correct |

Inchangés : environ 38.

### 7.10 Bouton de la minicarte

| Fichier:ligne | EN actuel | EN proposé | FR actuel | FR proposé | Raison |
|---|---|---|---|---|---|
| Minimap.lua:25 | Click: presets. Right-click: show the tracker and the button. | deux lignes : "Click: open presets" / "Right-click: show tracker and rebuff button" | Clic : presets. Clic droit : afficher le tracker et le bouton. | "Clic : ouvrir les presets" / "Clic droit : afficher le tracker et le bouton de rebuff" | REF Details (une ligne par clic : "left click: open options panel", "right click: quick menu") ; LONG |
| Minimap.lua:26 | Click: presets. Right-click: hide the tracker and the button. | idem, "hide" | idem | idem, "masquer" | idem |

Inchangés : environ 2 (no preset, Tracker and rebuff button hidden).

### 7.11 Craft or buy (fenêtre)

| Fichier:ligne | EN actuel | EN proposé | FR actuel | FR proposé | Raison |
|---|---|---|---|---|---|
| CraftUI.lua:698, 709 | All I can make / All I can make (%d) | Make all / Make all (%d) | Le maximum faisable | Tout fabriquer / Tout fabriquer (%d) | REF client `CREATE_ALL` "Create All" / "Tout créer" ; TOUR (première personne) |
| CraftUI.lua:659 | You can make | Can make | Faisables | (inchangé) | TOUR (en-tête de colonne) |
| CraftUI.lua:715 | You spend | Total cost | Dépense | Coût total | TOUR ; client `TOTAL` |
| CraftUI.lua:740 | Search it | Search | Chercher | Rechercher | FORM ; FR aligné sur "Rechercher" de l'éditeur (ConfigUI.lua:2285) |
| CraftUI.lua:742 | Search reagents | (inchangé) | Chercher les composants | Rechercher les composants | idem |
| CraftUI.lua:101 | This character | (inchangé) | Ce perso | Ce personnage | INC 8 (à mesurer : colonne étroite) |
| CraftUI.lua:104 | None on your characters. | (inchangé) | Aucun sur les persos. | Aucun sur les personnages. | INC 8 |
| CraftUI.lua:136 | Syndicator (with Baganator) counts your other characters too. | (inchangé) | ...compte aussi les autres persos. | ...compte aussi les autres personnages. | INC 8 |
| CraftUI.lua:507 | 1 craft / %d crafts | (inchangé) | 1 craft / %d crafts | 1 fabrication / %d fabrications | glossaire |
| CraftUI.lua:526 | Buy it ready made / Craft it | (inchangé) | L'acheter toute faite / La crafter | L'acheter tout fait / Le fabriquer | glossaire ; accord ("le" consommable, comme CraftUI.lua:565) |
| CraftUI.lua:530, 532 | Chosen for this consumable. / Kept for this consumable. | (inchangé) | ...pour cette conso. | ...pour ce consommable. | INC 7 |
| CraftUI.lua:556 | Made (the hammer) | (inchangé) | Crafté (le marteau) | Fabriqué (le marteau) | glossaire |
| CraftUI.lua:560 | Bought: 1 craft less / %d crafts less | (inchangé) | Acheté : 1 craft de moins | Acheté : 1 fabrication de moins | glossaire |
| CraftUI.lua:565 | Click: make it. | (inchangé) | Clic : le crafter. | Clic : le fabriquer. | glossaire |
| CraftUI.lua:694 | Mouse wheel: a craft more or less, 10 with Shift. | (inchangé) | Molette : un craft de plus ou de moins, 10 avec Maj. | Molette : une fabrication de plus ou de moins, 10 avec Maj. | glossaire |
| CraftUI.lua:926 | %d per craft | (inchangé) | %d par craft | %d par fabrication | glossaire |
| Auction.lua:466 | Craft / Craft (%d per craft) | (inchangé) | Crafter / Crafter (%d par craft) | Fabriquer / Fabriquer (%d par fabrication) | glossaire |
| Auction.lua:479 | Crafting saves %s each | (inchangé) | Crafter fait gagner %s par unité | Fabriquer fait gagner %s par unité | glossaire |
| Auction.lua:494 | craft %s / buy %s | (inchangé) | craft %s / achat %s | fabrication %s / achat %s | glossaire |
| Auction.lua:471 | , made | (inchangé) | , à crafter | , à fabriquer | glossaire |
| CraftUI.lua:564 | The cheaper, until you choose. | The cheaper one, until you choose. | Le moins cher, sans choix de votre part. | (inchangé) | TOUR (EN) |

Inchangés : environ 40 (Each, Quantity, Same buff, Max, prices from today, %d to
make, have %d, Made, each, Bought, each...).

### 7.12 Onglet Raid buffs

| Fichier:ligne | EN actuel | EN proposé | FR actuel | FR proposé | Raison |
|---|---|---|---|---|---|
| RaidUI.lua:132 | Show the raid buffs in the tracker | Show raid buffs in tracker | Afficher les buffs de raid dans le tracker | (inchangé) | FORM |
| RaidUI.lua:179, 180 | ...untick a buff you do not want asked for. / ...untick it if you do not use them. | (inchangé) | ...décocher un buff à ne pas réclamer. / ...décocher si elle ne sert pas. | (inchangé) | correct |
| RaidUI.lua:424 | compact | (inchangé) | (sans FR) | compacte | à ajouter (s'affiche dans une phrase FR : "Disposition du tracker... : compact") |
| RaidUI.lua:425 | only what needs a refresh | only missing buffs | seulement les rebuffs à faire | seulement les buffs manquants | INC 1 |
| RaidUI.lua:37, 38 | , %d min / , %d s | (inchangé) | (sans FR) | (même texte) | volontairement absent : identique |

Inchangés : environ 36.

### 7.13 Raccourcis (Échap > Raccourcis > Prepared)

| Fichier:ligne | EN actuel | EN proposé | FR actuel | FR proposé | Raison |
|---|---|---|---|---|---|
| Rebuff.lua:1135 | Use the next consumable | Rebuff (next consumable) | Utiliser le prochain consommable | Rebuff (prochain consommable) | le nom de la touche dit sa fonction ; même mot que le bouton |
| Rebuff.lua:1136 | Light mode on or off | Toggle light mode | Activer ou arrêter le mode light | Activer/désactiver le mode allégé | REF Details `STRING_KEYBIND_TOGGLE_WINDOWS` "Toggle All", ElvUI "Toggle Bags" ; WA FR "activer ou désactiver l'icône de la mini-carte" |

`BINDING_HEADER_SHCONSUMS` = nom de l'addon : conforme.

### 7.14 Chat et commandes

| Fichier:ligne | EN actuel | EN proposé | FR actuel | FR proposé | Raison |
|---|---|---|---|---|---|
| Commands.lua:351 | /prep, /prep shop, /prep list, ... /prep about (une ligne) | une ligne par commande, voir 8 | (sans FR) | voir 8 | REF DBM (une ligne par commande) ; LONG ; FR manquant |
| Commands.lua:36 | usage: /prep force <preset name> | Usage: /prep force <preset name> | usage : /prep force <nom du preset> | Utilisation : /prep force <nom du preset> | TOUR (FR) ; majuscule de début de message |
| Presets.lua:484 | no consumable of %s is marked Light: click Light on its line in the preset (/prep). | (inchangé) | ...n'est marqué Light : cliquer sur Light... | ...n'est marqué Allégé : cliquer sur Allégé... | glossaire |
| Commands.lua:103 | rebuff button, a press in light mode | (inchangé) | bouton de rebuff, un appui en mode light | ...en mode allégé | glossaire |
| Commands.lua:108 | Craft or buy window | (inchangé) | fenêtre Crafter ou acheter | fenêtre Fabriquer ou acheter | glossaire |

Inchangés : environ 60. Les messages de chat existants restent dans le périmètre
décidé (échecs, réponses aux commandes, informations montrées nulle part ailleurs) :
aucun message n'est ajouté par ce rapport, la proposition 8 remplace une ligne
existante par plusieurs.

### 7.15 Accueil, bêta, import, divers

| Fichier:ligne | EN actuel | EN proposé | FR actuel | FR proposé | Raison |
|---|---|---|---|---|---|
| Prepared.toc:3 / Commands.lua:400 | Consumables checklist & one-button rebuff | (inchangé) | Checklist des consommables et rebuff en un bouton | Liste des consommables et rebuff en un bouton | TOUR (anglicisme évitable dans le titre de la liste des addons) |
| Commands.lua:453 | Consumable presets per activity, buff timers and shopping list. Command: /prep | (inchangé) | (correct) | (inchangé) | correct |
| ImportUI.lua:210 | ...or a WoWSims export: Export, JSON, with Consumables. | (inchangé) | (correct : noms des menus de WoWSims) | (inchangé) | correct |
| Skin.lua:123 | Turned off in EllesmereUI's options (Window Skins > Third-Party Addons) | (inchangé) | Désactivé dans les options d'EllesmereUI (Window Skins > Third-Party Addons) | (à vérifier en jeu : EllesmereUI FR affiche peut-être ces menus traduits) | REF EllesmereUI frFR.lua traduit ses menus |

Inchangés : le reste de l'accueil, de la bêta et de l'import.

---

## 8. Commandes /prep

Aucune commande existante n'est modifiée.

**Aide** : proposer, à la place de la ligne unique (`Commands.lua:351`), une ligne par
commande sur le modèle DBM ("/dbm unlock: Shows a movable status bar timer (alias: move)."),
en français aussi :

```
/prep : ouvre la fenêtre des presets
/prep shop : liste d'achats du preset actif
/prep list : ...
/prep light : active ou désactive le mode allégé
/prep reset : remet le bouton de rebuff à sa place
...
```

Texte exact à écrire au moment de l'application, commande par commande.

**Alias qui mériteraient d'exister** (les trois slashs `/prep`, `/prepared`, `/cons`
existent déjà) :

| Alias proposé | Pour | Raison |
|---------------|------|--------|
| `/prep help` | l'aide | aujourd'hui une commande inconnue affiche l'aide ; `help` est l'usage DBM ("/dbm help2") |
| `/prep minimap` | afficher ou masquer le bouton de la minicarte | REF WeakAuras "/wa minimap - Toggle the minimap icon" ; seul moyen de le retrouver sans ouvrir les réglages |
| `/prep options` | ouvrir la fenêtre (comme `config`) | usage courant des addons ; DBM, Details, BT4 ouvrent leurs options par le slash nu |

---

## 9. Hors wording, relevé en passant

- 35 clés sans français. La plupart sont volontaires (mot identique : Potions,
  Bandages, Tank, Raids, Zones, Solo, noms de donjons, "1 min"). À traiter : la ligne
  d'aide /prep (8), "Off" si conservé, "compact" (7.12).
- Environ 120 clés de `Locales.lua` ne sont plus référencées en littéral dans le code.
  Une partie est lue par variable (`L[label]` : statistiques, spécialisations, icônes
  de preset), une autre semble morte (anciens textes de Craft or buy : "Buy, each",
  "Craft %d, at market prices", "Auction price: today's scan."...). Un nettoyage
  séparé est possible.
- Le changelog CurseForge publié dit "Craft or buy", "Light mode", "Manual
  consumables" : les changements EN proposés ici ne contredisent aucun nom publié.
