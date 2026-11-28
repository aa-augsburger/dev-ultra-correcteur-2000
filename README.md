# dev-ultra-correcteur-2000

Le nom est un peu large pour ce que fait le script : il corrige le texte du champ actif. Un raccourci l'envoie à un modèle d'IA, puis colle la version corrigée à la place. Le modèle rétablit espaces, accents, majuscules et ponctuation, développe les abréviations SMS et redresse les fautes de frappe, en français de Suisse romande.

## Prérequis

- Windows
- [AutoHotkey v2.0](https://www.autohotkey.com/) ou plus récent (le fichier commence par `#Requires AutoHotkey v2.0`)

Le moteur livré est Claude Haiku. Les autres demandent un service local ou une clé, décrits plus bas.

## Installation

1. Installer AutoHotkey v2.
2. Placer `dev-ultra-correcteur-2000.ahk` à l'endroit où vous voulez le garder.
3. Double-cliquer dessus pour le lancer.

`#SingleInstance Force` : un second lancement remplace le script déjà en mémoire. Après une modification, enregistrer le fichier et double-cliquer à nouveau.

## Démarrage avec Windows

1. `Windows + R`, taper `shell:startup`, valider.
2. Dans le dossier qui s'ouvre, créer un raccourci vers `dev-ultra-correcteur-2000.ahk`.

Le script démarre avec la session. Les fichiers qu'il produit (`decode_usage.ini`, `decode_debug.log`) sont écrits à côté du `.ahk`, pas dans le dossier Démarrage.

## Raccourcis

Les deux font la même chose : tout le champ est sélectionné (`Ctrl+A`), copié, corrigé, puis collé. Le presse-papiers précédent est restauré ensuite.

| Raccourci | Détail |
| --- | --- |
| `Ctrl` + `<` | Touche à gauche du Y sur un clavier suisse (scan code `SC056`). Actif dans toutes les fenêtres. |
| `,,` | Taper deux virgules. Ignoré dans quelques applications, listées en bas de page. |

## Choisir le moteur

La variable `PROVIDER`, en tête du script, vaut `haiku`. Valeurs reconnues :

| `PROVIDER` | Où part le texte | Modèle | Clé |
| --- | --- | --- | --- |
| `ollama` | Ollama local, `http://localhost:11434/api/generate` | `ministral-3:3b` | aucune |
| `free` | FreeLLMAPI local, `http://127.0.0.1:31415/v1/chat/completions` | `auto:fast` | `FREELLMAPI_KEY` |
| `haiku` | API Anthropic, `https://api.anthropic.com/v1/messages` | `claude-haiku-5-5` | `ANTHROPIC_API_KEY` |
| `mistral` | API Mistral, `https://api.mistral.ai/v1/chat/completions` | `mistral-small-latest` | `MISTRAL_API_KEY` |
| `deepseek` | API DeepSeek, `https://api.deepseek.com/chat/completions` | `deepseek-flash` | `DEEPSEEK_API_KEY` |

Une autre valeur est traitée comme `ollama`. Les noms de modèles et les URL sont les variables `OLLAMA_MODEL`, `OLLAMA_URL`, `FREE_MODEL`, `FREE_URL`, `HAIKU_MODEL`, `HAIKU_URL`, `MISTRAL_MODEL`, `MISTRAL_URL`, `DEEPSEEK_MODEL` et `DEEPSEEK_URL`, au même endroit.

Avec `haiku`, `mistral` ou `deepseek`, le texte quitte la machine. `ollama` et `free` restent sur localhost ; `free` exige quand même une clé.

Pour changer de moteur, modifier `PROVIDER`, enregistrer, puis relancer le script.

## Variables d'environnement

Les clés sont lues au démarrage, avec `EnvGet`. Le fichier `.ahk` ne contient aucune clé.

| Variable | Moteur |
| --- | --- |
| `ANTHROPIC_API_KEY` | `haiku` |
| `MISTRAL_API_KEY` | `mistral` |
| `DEEPSEEK_API_KEY` | `deepseek` |
| `FREELLMAPI_KEY` | `free` |

Pour les définir pour votre utilisateur Windows :

1. `Windows + R`, taper `sysdm.cpl`, valider.
2. Onglet **Avancé**, bouton **Variables d'environnement**.
3. Sous les variables de l'utilisateur, **Nouveau**, puis le nom et la valeur.
4. Valider. Fermer le script et le rouvrir : il garde les valeurs lues à son démarrage.

Équivalent dans l'invite de commandes ou PowerShell :

```bat
setx ANTHROPIC_API_KEY "votre_cle"
```

Même commande pour `MISTRAL_API_KEY`, `DEEPSEEK_API_KEY` et `FREELLMAPI_KEY`. `setx` enregistre la variable pour les programmes lancés ensuite. Un AutoHotkey déjà ouvert conserve l'ancienne valeur tant qu'on ne le relance pas.

Si la clé attendue est vide, une infobulle indique la variable manquante et la correction s'arrête.

## Garde-fous

Réglables en tête du fichier.

| Variable | Valeur | Effet |
| --- | --- | --- |
| `MAX_CHARS` | `3000` | Au-delà, le texte est refusé. Le commentaire du script vise un `Ctrl+A` sur un gros document. |
| `MAX_PER_DAY` | `300` | Plafond par jour (date locale) pour `haiku`, `mistral` et `deepseek` seulement. `ollama` et `free` passent à côté. Le compteur est `decode_usage.ini`, à côté du script. |
| `MIN_INTERVAL` | `1500` | Millisecondes minimum entre deux départs. |

Pour les trois moteurs payants, le script ajoute 1 dans `decode_usage.ini` avant l'appel. Une clé absente ou une erreur du service compte donc dans le plafond du jour.

Si le texte corrigé est vide, la réponse brute est ajoutée à `decode_debug.log`, à côté du script.

## Applications où `,,` est désactivé

Le raccourci `,,` ne part pas lorsque la fenêtre active est l'un de ces exécutables :

- `Code.exe`
- `WindowsTerminal.exe`
- `powershell.exe`
- `cmd.exe`

`Ctrl` + `<` reste disponible dans ces fenêtres. La liste s'arrête à ces quatre noms : `pwsh.exe` ou `Cursor.exe`, par exemple, laissent passer `,,`.
