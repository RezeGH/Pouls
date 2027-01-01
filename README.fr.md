<img src="docs/icon.png" width="80" align="right" alt="">

# Pouls

[English version](README.md)

J'ai pris un Fitbit Air pour la salle. Il n'a pas d'écran, donc pour voir mon pouls entre deux séries il fallait déverrouiller le téléphone et aller chercher dans Google Health. Pouls, c'est l'app que je voulais à la place : elle lit le bracelet en Bluetooth et garde le chiffre sur l'écran verrouillé et dans la Dynamic Island.

<p align="center"><img src="docs/screenshots.png" width="720" alt="Pouls : app, Dynamic Island et écran verrouillé"></p>

Elle devrait marcher avec tout ce qui respecte le profil Bluetooth standard Heart Rate (ceintures cardio, montres qui diffusent le pouls), mais je ne l'ai testée qu'avec le Fitbit Air. L'app contient un guide pour activer la diffusion sur les montres Huawei, Garmin, Amazfit, Coros et Whoop, et une option « tous les appareils » pour les montres qui n'annoncent pas le service cardio. L'interface est en français ou en anglais selon la langue du téléphone.

## Ce qu'elle fait

- le pouls en direct, avec la zone et le % de FC max
- une Live Activity sur l'écran verrouillé et dans la Dynamic Island
- une courbe qu'on fait glisser entre les 2 dernières minutes, la dernière heure et les dernières 24 h (l'historique est gardé quand l'app est fermée)
- min / max / moyenne / durée et temps passé dans chaque zone pour la séance en cours
- elle se reconnecte toute seule et continue en arrière-plan

## Quelques détails

L'app s'abonne à la caractéristique Heart Rate Measurement (`0x2A37`) avec CoreBluetooth et gère les valeurs sur 8 et 16 bits. Le Fitbit est en général déjà connecté au téléphone via Google Health, donc il n'apparaît pas dans un scan classique ; Pouls regarde aussi les appareils déjà connectés au système.

La FC max utilise la formule de Tanaka (208 - 0,7 × âge) plutôt que 220 - âge, qui se trompe pas mal chez beaucoup de gens. L'âge vient de la date de naissance demandée au premier lancement, donc il se met à jour tout seul.

Les capteurs optiques au poignet deviennent imprécis quand on serre une barre. Les valeurs hors 30-230 sont ignorées, et un saut de plus de 25 bpm d'une mesure à l'autre est mis de côté jusqu'à ce que la mesure suivante le confirme. Les zones ont aussi une marge de 3 bpm, sinon le téléphone vibrait sans arrêt quand le pouls restait pile sur une limite.

iOS considère une Live Activity comme périmée si elle n'est pas mise à jour pendant un moment, donc quand le pouls ne bouge pas l'app le renvoie quand même toutes les 5 secondes. Sans ça, l'écran verrouillé affichait « signal perdu » alors que tout allait bien.

Le code est réparti entre l'app (`Pouls/`), l'extension pour la Live Activity (`PoulsWidget/`) et un petit dossier `Shared/` utilisé par les deux.

## Compiler

Xcode 15+, iOS 17+.

Ouvrir `Pouls.xcodeproj`, choisir son équipe dans Signing & Capabilities pour les deux cibles (Pouls et PoulsWidget) et lancer sur le téléphone. Si l'identifiant est déjà pris, changer `APP_BUNDLE_ID` dans les build settings du projet, les deux cibles l'utilisent.

Je ne paie pas de compte développeur, donc je l'installe avec SideStore. Les étapes (et la limite habituelle des 7 jours) sont dans [docs/INSTALLATION.fr.md](docs/INSTALLATION.fr.md). Sans Mac, il suffit de prendre le .ipa dans les [Releases](https://github.com/RezeGH/Pouls/releases) et de l'installer avec iloader (ça marche aussi sous Windows et Linux).

À savoir : depuis fin décembre 2026, Apple refuse la connexion de SideStore avec l'erreur -20970, même avec le bon mot de passe. En attendant un correctif de SideStore, passez par iloader. Les détails sont dans le guide d'installation.

Avec un Fitbit Air, il faut d'abord activer le partage du pouls dans Google Health (Connexions > votre Air > Partager la fréquence cardiaque). Sur une montre, il faut activer la diffusion du pouls (HR data broadcasts chez Huawei, Diffuser la fréquence cardiaque chez Garmin).

## Limites

- le profil Bluetooth ne transporte que le pouls, donc pas de SpO2, de pas ou de stress en direct
- une Live Activity ne peut pas durer plus de 8 heures environ
- les mesures au poignet sont moins fiables quand on serre fort

## Idées pour plus tard

- un minuteur de repos entre les séries basé sur la vitesse à laquelle le pouls redescend
- un résumé de chaque séance gardé dans un historique

---

Pas un dispositif médical. Projet perso, sans lien avec Google ni Fitbit.
Licence MIT.
