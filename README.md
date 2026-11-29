# dev-ultra-correcteur-2000

Le nom est un peu large pour la tâche : prendre le texte du champ actif, l'envoyer à un modèle d'IA, et coller la version corrigée à la place.

Le message est traité comme du français de Suisse romande, tapé vite sans regarder le clavier. Le modèle rétablit les espaces, les accents, les majuscules et la ponctuation, développe les abréviations SMS `auj`, `pr`, `cme`, `bcp`, `ds`, `tjr`/`tjrs`, `jsp`, `mtn`/`mnt`/`jmnt`, `tkt`, `stp`, `svp`, `pk`/`pq`, `pcq`, `qqn`, `qqch`, `dc`, `bjr`, `slt`, `vrmt`, `tt`, `tlm` et `jpp`, et ramène un mot déformé vers le mot français le plus probable. `mdr`, `ptdr`, `lol` et les emojis restent tels quels. Il ne résume pas le texte.

## Prérequis

- Windows
- [AutoHotkey v2](https://www.autohotkey.com/) (le fichier commence par `#Requires AutoHotkey v2.0`)

Les raccourcis utilisent Haiku, donc la variable `ANTHROPIC_API_KEY`. `PROVIDER`, le moteur par défaut du fichier, vaut `deepseek`. Le détail est plus bas.

## Installation

1. Installer AutoHotkey v2.
2. Déposer `dev-ultra-correcteur-2000.ahk` dans un dossier dont le chemin peut rester fixe.
3. Les raccourcis sont fixés sur Haiku. Changer `PROVIDER` ne les déplace pas (voir plus bas).
4. Définir `ANTHROPIC_API_KEY`, sans quoi les raccourcis s'arrêtent.
5. Double-cliquer le fichier pour le lancer.

L'icône d'AutoHotkey reste dans la zone de notification. Après une modification du script, clic droit sur l'icône, puis Reload Script.

## Lancement au démarrage

1. `Win + R`, saisir `shell:startup`, puis Entrée.
2. Dans le dossier qui s'ouvre, créer un raccourci vers `dev-ultra-correcteur-2000.ahk`.

Windows lancera le script à l'ouverture de la session. `#SingleInstance Force` fait qu'une nouvelle instance remplace celle qui tourne déjà.

Les clés sont lues au démarrage du script. Un raccourci de démarrage ne voit que les variables utilisateur ou système, pas celles d'une fenêtre PowerShell.

## Raccourcis

Les raccourcis texte reprennent tout le champ : `Ctrl+A`, copie, envoi à Haiku, puis `Ctrl+V`. `Ctrl+<` ne prend que la sélection. Le presse-papiers d'origine est remis en place ensuite. Un texte vide est laissé tel quel.

| Raccourci | Effet |
| --- | --- |
| `,,` | Correction rapide |
| `,,,` | Correction avec réflexion |
| `--` | Version formelle rapide |
| `---` | Version formelle avec réflexion |
| Sélection + `Ctrl+<` | Correction rapide de la sélection seulement |

`Ctrl+<` correspond à la touche `<` à gauche du `Y` sur un clavier suisse (code `SC056`). Il faut sélectionner le texte avant : taper `,,` sur une sélection la remplacerait par une virgule. Sans sélection, une infobulle le signale. Ce raccourci marche aussi dans les applis listées plus bas.

`,,` et `--` déclenchent tout de suite une attente de 0,4 s. La touche lue pendant ce délai n'est pas écrite dans le champ. Une troisième virgule, ou un troisième tiret, choisit la version avec réflexion. Sinon, c'est la version rapide.

La correction garde le ton du message. La version formelle le réécrit en français soigné, du genre e-mail ou courrier, avec le même sens, sans formule de politesse ni signature ajoutées. Avec réflexion, Haiku prend le temps de relire. En version formelle, cette relecture porte sur l'ensemble du message.

En correction avec réflexion (`,,,`), Haiku vérifie phrase par phrase que le message a du sens. Il peut alors supprimer ce qui gêne la lecture : hésitations (`euh`, `bref`), auto-corrections (`je veux dire…`), passages répétés, bouts de phrase abandonnés. Il peut aussi réordonner légèrement les mots d'une phrase. Il garde les mots et le ton du message et n'ajoute pas d'idée. La correction rapide (`,,`) ne supprime rien.

Pour départager des mots proches (`pur`/`pour`, `ses`/`ces`, `a`/`à`), la consigne demande de regarder la fonction grammaticale attendue à cet endroit. Les lettres inversées (`suaf` = `sauf`) sont envisagées en premier, et un verbe garde son temps (`tapper` reste un infinitif).

Tous les raccourcis appellent Haiku (`claude-haiku-5-5`), quelle que soit la valeur de `PROVIDER`.

## Choix du moteur

`PROVIDER`, en haut du script, vaut `deepseek`. Il prend exactement l'une de ces valeurs. La casse compte. Toute autre valeur envoie la requête à Ollama. Les raccourcis ne s'en servent pas : ils appellent toujours Haiku.

| `PROVIDER` | Adresse | Modèle | Clé |
| --- | --- | --- | --- |
| `ollama` | `http://localhost:11434/api/generate` | `ministral-3:3b` | aucune |
| `free` | `http://127.0.0.1:31415/v1/chat/completions` (FreeLLMAPI) | `auto:fast` | `FREELLMAPI_KEY` |
| `haiku` | `https://api.anthropic.com/v1/messages` | `claude-haiku-5-5` | `ANTHROPIC_API_KEY` |
| `mistral` | `https://api.mistral.ai/v1/chat/completions` | `mistral-small-latest` | `MISTRAL_API_KEY` |
| `deepseek` | `https://api.deepseek.com/chat/completions` | `deepseek-flash` | `DEEPSEEK_API_KEY` |

`ollama` suppose qu'Ollama tourne sur la machine et que le modèle `ministral-3:3b` est disponible. `free` suppose qu'un FreeLLMAPI écoute sur le port `31415`. Pour `haiku`, `mistral` et `deepseek`, le texte part vers le service en ligne correspondant.

## Variables d'environnement

Aucune clé n'est écrite dans le script. Il les lit avec `EnvGet` :

- `ANTHROPIC_API_KEY`
- `MISTRAL_API_KEY`
- `DEEPSEEK_API_KEY`
- `FREELLMAPI_KEY`

Un fichier `.env` à côté du script n'est pas consulté.

Pour les définir sous Windows :

1. `Win + R`, saisir `sysdm.cpl`, Entrée.
2. Onglet Avancé, puis Variables d'environnement.
3. Dans les variables de l'utilisateur, choisir Nouvelle.
4. Nom : `ANTHROPIC_API_KEY` (ou l'une des trois autres). Valeur : la clé.
5. Valider, puis relancer le script.

La même chose en PowerShell, pour l'utilisateur courant :

```powershell
[Environment]::SetEnvironmentVariable("ANTHROPIC_API_KEY", "votre_cle", "User")
```

Même appel pour `MISTRAL_API_KEY`, `DEEPSEEK_API_KEY` et `FREELLMAPI_KEY`. Les programmes déjà ouverts gardent l'ancien environnement : relancer le script après coup. S'il a été lancé depuis le dossier Démarrage, fermer la session ou redémarrer Explorer peut être nécessaire pour qu'il voie une variable toute neuve.

Si la clé attendue est vide, une infobulle le signale et le champ n'est pas remplacé.

## Garde-fous

Trois réglages, en haut du script :

| Réglage | Valeur | Effet |
| --- | --- | --- |
| `MAX_CHARS` | 3000 | Au-delà, la correction est annulée. Utile si `Ctrl+A` prend un long document. |
| `MAX_PER_DAY` | 300 | Nombre max de corrections par jour pour `deepseek`, `mistral` et `haiku`. `ollama` et `free` ne sont pas comptés. |
| `MIN_INTERVAL` | 1500 | 1,5 s minimum entre deux appels. Un appui plus rapide est ignoré, sans infobulle. |

Le compteur du jour est enregistré dans `decode_usage.ini`, à côté du script (une ligne par date `yyyyMMdd`). Il est augmenté au moment de lancer l'appel : une clé manquante, une erreur ou une réponse refusée compte quand même. Une réponse vide est aussi copiée dans `decode_debug.log`, au même endroit. Ces deux fichiers restent locaux.

## Applis où les raccourcis sont désactivés

`,,`, `,,,`, `--` et `---` ne partent pas quand la fenêtre active est l'une de celles-ci (`Ctrl+<` reste actif) :

- Visual Studio Code (`Code.exe`)
- Windows Terminal (`WindowsTerminal.exe`)
- PowerShell (`powershell.exe`)
- Invite de commandes (`cmd.exe`)

## Licence

Licence MIT. Le texte complet est dans [`LICENSE`](LICENSE). Copyright (c) 2026 Antoine Augsburger.
