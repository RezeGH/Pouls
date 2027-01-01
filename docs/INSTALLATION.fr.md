# Installer Pouls

[English](INSTALLATION.md) · **Français**

Il faut un iPhone sous iOS 17 ou plus récent. Pour compiler l'app soi-même, il faut aussi un Mac avec Xcode 15 ou plus récent. Pas de Mac ? Passez directement à la partie [2c](#2c-sans-mac--installer-lipa-avec-iloader) et prenez le .ipa dans les [Releases](https://github.com/RezeGH/Pouls/releases). L'app s'affiche en français ou en anglais selon la langue de l'iPhone.

## 1. Ouvrir et signer (une seule fois)
1. Double-cliquez sur **Pouls.xcodeproj**.
2. Cliquez sur **Pouls** tout en haut de la colonne de gauche. Au centre, il y a deux cibles : **Pouls** et **PoulsWidget**.
3. Cible **Pouls** → onglet **Signing & Capabilities** → **Team** → **Add an Account…** → connectez-vous avec votre identifiant Apple → choisissez **(Personal Team)**.
4. Cible **PoulsWidget** → même onglet → **Team** → la même **(Personal Team)**.
5. Si Xcode affiche une erreur sur le *Bundle Identifier* (déjà pris), ne le modifiez pas dans cet onglet : cliquez sur le projet **Pouls** (au-dessus des cibles) → onglet **Build Settings** → cherchez **APP_BUNDLE_ID** → remplacez `fr.pouls.live.app` par quelque chose d'unique, par ex. `fr.votreprenom.pouls`. Les deux cibles suivent automatiquement.

Tout le reste (Bluetooth, arrière-plan, écran verrouillé, icône, mode sombre, langues) est déjà réglé.

## 2a. Installer directement depuis Xcode (valable 7 jours)
1. Branchez l'iPhone et touchez **Se fier**. Activez **Réglages → Confidentialité et sécurité → Mode développeur**.
2. En haut de Xcode, choisissez votre iPhone, puis **▶**.
3. Si l'iPhone refuse l'app : **Réglages → Général → VPN et gestion de l'appareil** → votre identifiant → **Faire confiance**.

## 2b. Créer le fichier .ipa pour SideStore
1. En haut de Xcode, choisissez la destination **Any iOS Device (arm64)**.
2. Menu **Product → Build** (⌘B).
3. Menu **Product → Show Build Folder in Finder**, puis ouvrez `Products/Debug-iphoneos`.
4. Créez un dossier **`Payload`** (P majuscule) et copiez-y **Pouls.app**.
5. Clic droit sur `Payload` → **Compresser**, puis renommez `Payload.zip` en **`Pouls.ipa`**.
6. Mettez `Pouls.ipa` dans l'app Fichiers de l'iPhone, par iCloud Drive par exemple. Évitez AirDrop : l'iPhone essaie alors d'installer l'app lui-même et échoue.
7. Si Pouls est déjà installé par Xcode, supprimez-le d'abord.
8. Dans SideStore (LocalDevVPN activé) : **My Apps → +** → `Pouls.ipa`. Si SideStore demande s'il faut garder les extensions, répondez **oui** : c'est l'écran verrouillé.

Pouls utilise 2 « App IDs » (l'app + l'écran verrouillé) sur les 10 par semaine du compte gratuit, et 1 seule des 3 places d'app.

> **La connexion à SideStore est cassée en ce moment (janvier 2027).** Depuis fin décembre 2026, Apple refuse la connexion de SideStore avec l'erreur **-20970** (« Your account information was entered incorrectly »), même avec le bon mot de passe. Toutes les versions de SideStore sont touchées et il n'y a pas encore de correctif. Si vous êtes déjà connecté, ne vous déconnectez pas : l'installation et le renouvellement marchent encore. Sinon, passez par iloader (2c) en attendant. Le suivi se fait sur [SideStore#1882](https://github.com/SideStore/SideStore/issues/1882).

## 2c. Sans Mac : installer l'.ipa avec iloader
iloader tourne sur macOS, Windows et Linux, et sa connexion marche (le correctif du -20970 est arrivé dans la 2.4.8).
1. Téléchargez **Pouls.ipa** dans les [Releases](https://github.com/RezeGH/Pouls/releases).
2. Installez la dernière version d'[iloader](https://github.com/nab138/iloader/releases) (2.4.8 ou plus récente) sur votre ordinateur.
3. Branchez l'iPhone avec un câble et touchez **Se fier**.
4. Ouvrez iloader, connectez-vous avec votre compte Apple (un compte gratuit suffit), puis installez `Pouls.ipa`.
5. Sur l'iPhone : **Réglages → Général → VPN et gestion de l'appareil** → votre compte Apple → **Se fier**.

L'app est signée pour 7 jours. Ensuite, réinstallez le même .ipa avec iloader ; si vous ne supprimez pas l'app avant, l'historique est conservé.

## 3. Utiliser
1. Au premier lancement, indiquez votre **date de naissance** : elle sert à calculer votre FC max et vos zones. Elle reste modifiable dans les réglages (roue dentée en haut à droite).
2. Activez le partage du pouls sur votre appareil. Fitbit Air : dans **Google Health**, **Connexions → votre Air → Partager la fréquence cardiaque**. Huawei, Garmin, Amazfit, Coros, Whoop : voir **Réglages → Activer la diffusion selon ma montre** dans Pouls. Les ceintures cardio n'ont besoin de rien.
3. Dans Pouls, touchez **Connecter un capteur**, puis votre bracelet ou votre montre.
4. Verrouillez l'iPhone : le pouls reste affiché sur l'écran verrouillé et dans la Dynamic Island. Il disparaît quand vous touchez **Déconnecter**. Si rien ne s'affiche, vérifiez **Réglages → Pouls → Activités en direct**.
5. Après la séance, coupez le partage pour économiser la batterie.
