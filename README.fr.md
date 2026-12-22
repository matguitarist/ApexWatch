# ApexWatch

> [English version](README.md)

Une app Mac, une app Android et un outil en ligne de commande `CoreBluetooth` pour la montre **Apex Fit PLUS** (East Apex / puce Zhuhai Jieli JL). Vos données de santé restent sur vos propres appareils : aucun compte, aucun nuage.

- **Santé :** résumé du jour avec anneaux d’objectifs, activité, fréquence cardiaque, phases de sommeil, oxygène sanguin, stress et entraînements, par jour, semaine, mois ou année. Exportation en JSON ou en feuille de calcul.
- **Montre :** objectifs, suivi toute la journée, luminosité, vibration, heure, alarmes et rappels, localisation de la montre.
- **Cadrans :** 24 cadrans, numériques et analogiques, avec les jours et les libellés en français ou en anglais, un éditeur, et l’envoi vers la montre.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/screenshots/summary-dark.webp">
  <img src="docs/screenshots/summary-light.webp" alt="Résumé de santé quotidien dans ApexWatch avec anneaux d’objectifs, fréquence cardiaque, sommeil et activité">
</picture>

<p>
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/screenshots/gallery-dark.webp">
    <img src="docs/screenshots/gallery-light.webp" width="49%" alt="Galerie de cadrans d’ApexWatch">
  </picture>
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/screenshots/designer-dark.webp">
    <img src="docs/screenshots/designer-light.webp" width="49%" alt="Éditeur de cadrans d’ApexWatch">
  </picture>
</p>

L’app Android dans `android/` fait la même chose sur un téléphone et remplace ApexWear : elle reste connectée en arrière-plan, synchronise la santé, affiche les notifications et les appels sur la montre, fait sonner le téléphone quand la montre le cherche, règle les alarmes et rappels, offre un widget d’écran d’accueil, envoie la météo et peut copier les données dans Health Connect. Chaque app lit les exportations de l’autre.

Ces mesures sont à titre indicatif pour le bien-être et ne remplacent pas un avis médical.

## Téléchargement

- **Mac :** [ApexWatch.dmg](https://github.com/matguitarist/ApexWatch/releases/latest/download/ApexWatch.dmg), pour macOS 26 ou plus récent.
- **Android :** [ApexWatch.apk](https://github.com/matguitarist/ApexWatch/releases/latest/download/ApexWatch.apk), pour Android 14 ou plus récent.

La montre ne se connecte qu’à un seul appareil à la fois : déconnectez-la d’ApexWear ou de l’autre app avant de vous connecter.

## Compiler

```zsh
./build.sh                                                            # l’app Mac
swift build --scratch-path ~/Library/Developer/ApexWatch/build        # la ligne de commande
tools/gen-android-dials.sh && (cd android && ./gradlew :app:assembleDebug)   # l’app Android
```

Consultez la [version anglaise](README.md) pour la référence complète de la ligne de commande, du protocole Bluetooth et du format `.bin` des cadrans.

## Remerciements

Les messages de santé ont été élucidés grâce à [blerivo](https://github.com/Vestcodes/blerivo) (Apache-2.0) et aux en-têtes publics du SDK d’East Apex. Aucun code n’a été copié.

## Licence

MIT — voir [LICENSE](LICENSE).
