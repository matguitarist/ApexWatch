# ApexWatch

> [English version](README.md)

Une app Mac, une app Android et un outil en ligne de commande pour la montre **Apex Fit PLUS** (East Apex, puce Zhuhai Jieli JL). Vos données de santé restent sur vos appareils : aucun compte, aucun nuage.

- **Santé :** résumé du jour avec anneaux d’objectifs, activité, fréquence cardiaque, phases de sommeil, oxygène sanguin, stress et entraînements, par jour, semaine, mois ou année. Exportation en JSON ou en feuille de calcul.
- **Montre :** objectifs, suivi toute la journée, luminosité, vibration, heure, alarmes et rappels, localisation de la montre.
- **Cadrans :** 24 cadrans, numériques et analogiques, avec les jours et les libellés en français ou en anglais, un éditeur, et l’envoi vers la montre.

L’app Android fait la même chose sur un téléphone et remplace ApexWear : elle reste connectée en arrière-plan, synchronise la santé, affiche les notifications et les appels sur la montre, fait sonner le téléphone quand la montre le cherche, offre un widget, envoie la météo et peut copier les données dans Health Connect. L’éditeur de cadrans est sur le Mac seulement. Chaque app lit les exportations de l’autre.

Ces mesures servent au bien-être, pas à un usage médical.

## Télécharger

- **Mac :** [ApexWatch.dmg](https://github.com/matguitarist/ApexWatch/releases/latest/download/ApexWatch.dmg), pour macOS 26 ou plus récent.
- **Android :** [ApexWatch.apk](https://github.com/matguitarist/ApexWatch/releases/latest/download/ApexWatch.apk), pour Android 14 ou plus récent.

La montre parle à un seul appareil à la fois : déconnectez-la d’ApexWear, ou de l’autre app, avant de la connecter.

## Compiler

```zsh
./build.sh                                                            # l’app Mac
swift build --scratch-path ~/Library/Developer/ApexWatch/build        # la ligne de commande
tools/gen-android-dials.sh && (cd android && ./gradlew :app:assembleDebug)   # l’app Android
```

Le protocole de la montre et les commandes sont décrits dans le [README anglais](README.md#usage).

## Licence

MIT. Voir [LICENSE](LICENSE).
