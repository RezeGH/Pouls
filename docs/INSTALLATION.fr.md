# Installer Pouls

[English](INSTALLATION.md) · **Français**

Il faut un iPhone sous iOS 17 ou plus récent et un Mac avec Xcode 15 ou plus récent. L'app s'affiche en français ou en anglais selon la langue de l'iPhone.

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

## 3. Utiliser
1. Au premier lancement, indiquez votre **date de naissance** : elle sert à calculer votre FC max et vos zones. Elle reste modifiable dans les réglages (roue dentée en haut à droite).
2. Dans **Google Health**, activez **Connexions → votre Air → Partager la fréquence cardiaque**.
3. Dans Pouls, touchez **Connecter un capteur**, puis votre bracelet ou votre montre.
4. Verrouillez l'iPhone : le pouls reste affiché sur l'écran verrouillé et dans la Dynamic Island. Il disparaît quand vous touchez **Déconnecter**. Si rien ne s'affiche, vérifiez **Réglages → Pouls → Activités en direct**.
5. Après la séance, coupez le partage dans Google Health pour économiser la batterie.
