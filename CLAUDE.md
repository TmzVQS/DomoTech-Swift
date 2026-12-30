# DomoTech-Swift : notes pour Claude

- Lire d'abord `docs/CONCEPTION.md` (dernière section pour cette appli) : décisions validées par l'utilisateur.
- Appli Mac native (SwiftUI, `mac/Sources`) sur un moteur Rust (`mac/moteur`, qui s'appuie sur `bureau/`), pour Mac et iPhone (Moni-vie).
  L'appli Rust pour Mac, Linux et Windows et le téléphone Android sont dans TmzVQS/DomoTech.
- `bureau/` est commun avec TmzVQS/DomoTech : reporter chaque correction dans les deux projets.
- Construire : `mac/build.sh release` ; essais : `ESSAI=1 mac/build.sh release`, toujours avec un `HOME` à part, jamais publié.
  Les préférences (`UserDefaults`) ne suivent pas `HOME` : les imposer en arguments (`-vueCalendrier mois`).
- Signature : certificat « TmzVQS Local Signing » obligatoire pour publier (sinon macOS redemande tous les accords aux utilisateurs).
- Prises de sang : essayer avec des comptes rendus inventés seulement ; lecteur commun avec Médifiche (`labs/`), corriger les deux.
- Publier : `mac/release.sh x.y.z "notes"`. Ne jamais committer `mac/*.cle` ni de vraie sauvegarde.
- Ne jamais publier de capture du QR code de jumelage. Captures avec des données inventées seulement.
- Textes en français clair, pour débutants ; parcours de premier lancement vérifié avant chaque version.
- Identifiants internes inchangés (`app.entrepot.mac`, dossiers, trousseau) pour ne rien perdre.
