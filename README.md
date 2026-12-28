<div align="center">

<img src="sk_preview.png" width="120" alt="SK Optimizer">

# SK Optimizer

**Optimisation, nettoyage et analyse pour Windows 10 / 11**

</div>

---

Salut 👋 SK Optimizer c'est un petit outil que j'ai codé pour booster et nettoyer
Windows, avec une interface console animée (et des thèmes, parce que pourquoi pas).
Tout tient dans **un seul fichier `.bat`** : pas d'install chelou, tu le lances et c'est parti.

## Aperçu

<div align="center">

<img src="apercu-sakura.png" width="100%" alt="SK Optimizer — thème Sakura">

<sub>🌸 thème <b>SAKURA</b></sub>

<br><br>

<img src="apercu-glace.png" width="100%" alt="SK Optimizer — thème Glace">

<sub>❄️ thème <b>GLACE</b></sub>

<br><br>

<img src="apercu-themes.png" width="100%" alt="SK Optimizer — choix du thème">

<sub>🎨 le menu des <b>10 thèmes</b></sub>

</div>

> Et y'a **10 thèmes** en tout, chacun avec son fond animé. Change avec la touche **[T]**.

## Ce que ça fait

- **Analyse PC** — cherche les virus, trojans, RAT, trucs louches au démarrage, services
  et pilotes suspects, fichiers Windows abîmés, état des disques / RAM / pilotes. Ça te
  sort un rapport à la fin.
- **Analyse hors ligne** — anti-rootkit : Defender scanne le PC au redémarrage.
- **Optimisation complète** — point de restauration + nettoyage + boost FPS / RAM / réseau d'un coup.
- **Boost FPS / Gaming** — plan d'alim, Mode Jeu, priorités GPU/CPU.
- **Nettoyage** — fichiers temp, cache, corbeille (et il te dit l'espace récupéré).
- **Réseau** — DNS rapides, réglages TCP, test de ping en direct.
- **Réparation Windows** (DISM + SFC), disque, confidentialité, et d'autres trucs.
- **10 thèmes** avec fond animé (ma partie préférée jvais pas mentir).
- **Vérif des mises à jour** — au lancement il regarde si une version plus récente existe sur GitHub (ou touche **[M]** pour vérifier à la main). Il ne se remplace pas tout seul, il te file juste le lien.
- **Plus d'outils** (touche **[+]**) — des trucs souvent payants ailleurs, gratuits ici :
  - **Tout mettre à jour** tes logiciels d'un coup (via winget)
  - **Supprimer les bloatwares** (applis préinstallées inutiles)
  - **Désinstaller** un programme **+ nettoyer les dossiers** qu'il laisse
  - **Nettoyage automatique** planifié (tous les jours / semaines)
  - **Doublons, gros fichiers et analyse du disque** pour récupérer de la place
  - **Optimisation carte graphique (NVIDIA / AMD)** — détecte ta carte, puis applique le
    pack max perf adapté (NVIDIA ou AMD). Tout est réversible, et la sécurité thermique
    n'est jamais touchée.

## Comment l'utiliser

1. Télécharge **`SK_OPTIMIZER.bat`** (bouton vert **Code → Download ZIP**, ou clique sur le
   fichier puis sur le bouton de téléchargement).
2. Double-clique dessus.
3. Si Windows te met un écran bleu **« Windows a protégé votre ordinateur »** → clique sur
   **Informations complémentaires** puis **Exécuter quand même**. C'est normal pour un `.bat`
   téléchargé, c'est pas un virus.
4. Il demande les droits admin (clique **Oui**) — obligé pour pouvoir optimiser le PC.

Pas d'installation, pas de désinstallation : c'est juste un fichier. Si tu veux plus l'avoir,
tu le supprimes et basta.

## Installation en une ligne (si t'es un peu geek)

Au lieu de télécharger à la main, tu peux coller **une** de ces commandes.

**PowerShell :**

```powershell
$f="$env:TEMP\SK_OPTIMIZER.bat"; iwr "https://raw.githubusercontent.com/lunaa-bat/SK-Optimizer/main/SK_OPTIMIZER.bat" -OutFile $f; & $f
```

**Invite de commandes (CMD) :**

```bat
curl -L -o "%TEMP%\SK_OPTIMIZER.bat" "https://raw.githubusercontent.com/lunaa-bat/SK-Optimizer/main/SK_OPTIMIZER.bat" && "%TEMP%\SK_OPTIMIZER.bat"
```

Ça télécharge le fichier dans ton dossier temp et le lance direct.

## Petit mot sur les antivirus

Ton antivirus va peut-être râler. C'est un **faux positif** : le programme touche à des
réglages Windows et demande les droits admin, du coup certains antivirus se méfient. Il ne
fait que nettoyer / optimiser / analyser, et il crée un **point de restauration** avant les
grosses opérations. Et le code est là, ouvert — tu peux regarder exactement ce qu'il fait.

## Attention

Ça modifie des réglages de Windows et ça demande les droits admin. Un point de restauration
est créé avant les grosses opérations, mais c'est fourni **sans aucune garantie** : tu
l'utilises à tes risques. Et aucune analyse (celle-ci comprise) ne détecte 100 % des menaces.

---

<div align="center">
<sub>SK Optimizer · gratuit</sub>
</div>
