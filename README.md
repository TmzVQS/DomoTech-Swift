# DomoTech-Swift

**Ta santé, ton sport, tes repas, ta musique et ton calendrier, dans une vraie appli Mac.**

Faite en SwiftUI pour macOS, avec Liquid Glass sur macOS 26 et plus récent. Les données viennent de ton **iPhone** et de ton
**Apple Watch**, par le Wi-Fi de la maison, chiffrées. Pas de compte, pas de cloud.

<p>
<img src="docs/captures/resume.png" width="49%" alt="Aujourd'hui">
<img src="docs/captures/bouger.png" width="49%" alt="Bouger">
<img src="docs/captures/bienetre.png" width="49%" alt="Bien-être">
<img src="docs/captures/sante.png" width="49%" alt="Santé">
<img src="docs/captures/analyses.png" width="49%" alt="Analyses">
<img src="docs/captures/categorie.png" width="49%" alt="Une catégorie : le sommeil">
<img src="docs/captures/sang.png" width="49%" alt="Prises de sang">
<img src="docs/captures/assistant.png" width="49%" alt="Assistant">
<img src="docs/captures/sport.png" width="49%" alt="Sport">
<img src="docs/captures/repas.png" width="49%" alt="Repas">
</p>

<img src="docs/captures/resume-sombre.png" width="49%" alt="Aujourd'hui, en sombre">
<img src="docs/captures/calendrier.png" width="49%" alt="Calendrier">

*(données inventées)*

> **Pas d'iPhone, ou un PC sous Windows ou Linux ?** Prends **[DomoTech](https://github.com/TmzVQS/DomoTech)**, qui reçoit les
> sauvegardes des téléphones Android. Sur un Mac, les deux se servent des mêmes sauvegardes, mais une seule peut tourner à la fois.

## Ce que ça fait

| | |
|---|---|
| 🏃‍♂️ **Aujourd'hui et Bouger** | Quoi faire aujourd'hui, d'après ta nuit, ta récupération et ta semaine : bouger plus, doucement, ou te reposer. Ta semaine par rapport à d'habitude, un seul petit objectif à choisir, tes heures sans bouger, et une petite fenêtre qui te propose de te lever quand tu restes longtemps devant le Mac (réglable ou à couper). |
| 🔋 **Réserve d'énergie** | Ce qu'il te reste aujourd'hui, depuis ton réveil : une estimation d'après ta nuit, ta récupération, ton sport et tes moments tendus. |
| 🌊 **Tension du corps** | Les heures où ton pouls reste plus haut que d'habitude alors que tu ne bouges pas. Le stress n'est qu'une des raisons possibles, et l'appli le dit. |
| 🔔 **Alertes** | Ce que la montre ou Santé a signalé (rythme du cœur, apnée du sommeil, chute, bruit…) et quoi faire. |
| 🏋️ **Musculation** | Note tes séries, retrouve tes charges de la dernière fois, vois tes progrès et les muscles travaillés dans la semaine. |
| 🥦 **Vitamines et minéraux** | Ceux de tes repas face aux apports conseillés, si ton appli de repas les écrit dans Santé. |
| 😌 **Bien-être** | Note comment ça va, et ce qui a marqué ta journée (café tard, écran au lit, nature…), seulement si tu en as envie, autant de fois que tu veux dans la journée. L'appli montre ce qui te réussit et ce qui te pèse, d'après tes mesures et ce que tu as noté. Respiration guidée. Il faut Moni-vie 2.5.0 pour recevoir ce que tu notes sur l'iPhone, et seulement si tu l'y autorises. |
| ✨ **Où tu en es et Analyses** | Où tu en es : récupération, sommeil, charge d'entraînement, énergie. Ce qui a changé cette semaine, et ce qui va ensemble dans tes habitudes. Tu es comparé à toi-même, et rien ne s'affiche sans assez de jours. Un « ? » explique chaque note en mots simples. |
| 🖌️ **À ta façon** | Le petit pinceau d'une carte change sa présentation : jauges, barres ou mots ; anneaux, barres ou chiffres ; cinq cartes en tout, aussi dans Réglages › Affichage. |
| ❤️ **Santé** | Anneaux, sommeil, cœur, poids, signes vitaux… : chaque mesure par jour, semaine, mois ou année, avec ce qu'elle veut dire. La même séance ou le même repas noté par deux applis ne compte qu'une fois. |
| 🩸 **Prises de sang** | Range tes comptes rendus (PDF, scan ou photo) dans le dossier « Prises de sang » : l'appli les lit et compare la dernière à celle d'avant, résultat par résultat, selon les valeurs de référence du laboratoire. Une photo est toujours à relire avant d'être ajoutée. |
| 🎯 **Être en forme** | Ce que tu peux viser d'après ton âge, ton sexe, ta taille et ton poids inscrits dans Santé : poids conseillé, pouls au repos et pendant l'effort, endurance, tension, pas, sommeil… Où tu en es, et la prochaine étape. Il faut Moni-vie 2.4.0 sur l'iPhone. |
| ⌚ **Apple Watch** | La variabilité du cœur et l'oxygène de la nuit sont suivis à part, et comparés seulement entre nuits avec la même montre : passer à une Series 12 ne ressemble pas à un problème de santé. Il faut Moni-vie 2.6.0 sur l'iPhone (2.7.0 pour les nouveautés ci-dessus). |
| 💡 **Conseils** | Quoi faire pour aller mieux, d'après tes mesures et chaque résultat de prise de sang en dehors des valeurs de référence, et quand en parler au médecin. Repères de l'Assurance maladie, de Santé publique France, de la HAS, de l'Anses et de l'OMS. |
| 💬 **Assistant** | Pose tes questions sur tes données, ou demande une explication simple d'une prise de sang. C'est l'IA d'Apple, sur ton Mac, sans Internet. Il faut macOS 26 et Apple Intelligence activé. Elle peut se tromper, et ne remplace pas un médecin. |
| 🏃 **Sport** | Séances, distances, dénivelé, records et tracés sur une carte. |
| 🍽️ **Repas** | Ceux de NutriFood, ou d'une appli qui écrit dans Santé, comme MyFitnessPal. |
| 📅 **Calendrier** | Les rendez-vous de Calendrimoi. Ajoute-les en une phrase (« Dentiste mardi à 8h ») : ils vont aussi dans l'app Calendrier de l'iPhone. |
| 🎵 **Musique** | Tes écoutes MéloDyx. |
| 🏠 **Toujours là** | Fermer la fenêtre (croix rouge ou ⌘W) ne quitte pas l'appli : elle continue de recevoir, avec une petite maison dans la barre des menus. Pour l'arrêter : **Quitter DomoTech** (⌘Q). |
| 🔄 **Demander à l'iPhone** | Un bouton (⌘R) réveille l'iPhone par Bluetooth pour avoir des données à jour. L'iPhone doit être déverrouillé. |

## Installer

Il faut un Mac Apple Silicon (M1 ou plus récent) avec macOS 14 ou plus récent.

1. Télécharge **[DomoTech-Swift.zip](https://github.com/TmzVQS/DomoTech-Swift/releases/latest/download/DomoTech-Swift.zip)**, ouvre-le et glisse DomoTech dans Applications.
2. Elle n'est pas signée par Apple, donc macOS la bloque la première fois : va dans **Réglages Système › Confidentialité et
   sécurité** et choisis **Ouvrir quand même**.
3. Si tu as déjà DomoTech, quitte-la d'abord. Réglages, sauvegardes et téléphones reliés sont repris.
4. Si macOS demande l'accès au **trousseau**, choisis **Toujours autoriser** : la clé de tes données de santé y est rangée. Depuis
   la 2.3.2, il ne le redemande plus à chaque mise à jour.

Les mises à jour sont ensuite proposées dans l'appli. Elles sont signées : un fichier modifié est refusé.

## Relier l'iPhone

1. Installe **[Moni-vie](https://github.com/TmzVQS/Monivie/tree/iOS)** (1.7.0 ou plus récent) sur l'iPhone.
2. Sur le Mac : **Relier › Relier l'iPhone**.
3. Sur l'iPhone, même Wi-Fi : **Ajouter un appareil › DomoTech sur Mac**. Vérifie que les deux codes sont identiques.
4. Accepte le Bluetooth sur les deux appareils, pour **Demander à l'iPhone**.

Tu as deux Mac ? Recommence sur le deuxième : l'iPhone envoie aux deux. Ne ferme pas Moni-vie en la balayant vers le haut, sinon
elle n'envoie plus rien toute seule.

## Vie privée

La santé est rangée chiffrée sur le Mac et n'en sort jamais, ressentis, prises de sang et questions à l'assistant comprises. Tes comptes rendus restent
dans ton dossier, tels quels. L'appli ne contacte que GitHub (mises à jour), OpenStreetMap (adresses
et trajets du calendrier) et Apple Plans (fond de carte d'une séance).

## Pour les développeurs

- `mac/Sources` : l'appli, en SwiftUI. `mac/moteur` : santé, sport, liaison avec l'iPhone, en Rust. `bureau/` : le moteur commun avec DomoTech.
- Construire : Xcode 26 ou plus récent et Rust, puis `mac/build.sh release` → `mac/dist/DomoTech.app`.
- Conception et protocole : [docs/CONCEPTION.md](docs/CONCEPTION.md).

## Licence

GPL 3.0. La police Inter (`bureau/assets/fonts`) est sous licence SIL Open Font License 1.1.
