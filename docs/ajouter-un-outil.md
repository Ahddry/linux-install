# Ajouter un outil

Trois fichiers au plus : un manifest, un bloc de description, et une recette si aucune méthode standard ne suffit.

## 1. Le manifest

Ajouter une ligne dans le fichier `modules/NN-categorie.manifest` voulu :

```
id|méthode|cible|conditions|description
```

- `id` : identifiant unique, utilisé par `--only` et les profils.
- `méthode` : un des backends ci-dessous.
- `cible` : paquet, formule ou nom, selon la méthode.
- `conditions` : vide, ou une liste parmi `wsl`, `!wsl`, `gui`, `!gui`.
- `description` : une ligne, en français, affichée dans le menu.

Une ligne `#! Titre` définit le titre de catégorie. Le préfixe numérique du fichier ordonne le menu.

| Méthode | Cible | Installe avec |
|---|---|---|
| `apt` | paquets séparés par des espaces | `apt-get install` |
| `brew` | formule | `brew install` |
| `cask` | cask | `brew install --cask` |
| `uv` | paquet Python | `uv tool install` |
| `bun` | paquet npm | `bun add -g` |
| `flatpak` | identifiant Flathub | `flatpak --user install flathub` |
| `bin` | nom d'un script de `bin/` | lien symbolique dans `~/.local/bin` |
| `recipe` | nom de la recette | fonctions de `lib/recipes.sh` |

Exemple :

```
jq|brew|jq||Traitement de JSON en ligne de commande
```

## 2. Le bloc de description

Chaque identifiant doit avoir un bloc dans `modules/details.txt`, affiché dans le volet de droite du menu :

```
[jq]
Une à quelques lignes : à quoi sert l'outil, comment il s'utilise, ses limites.
```

## 3. Une recette (si besoin)

Pour une installation spéciale (dépôt apt tiers, installeur officiel, post-configuration), utiliser la méthode `recipe` avec la cible `nom` et définir dans `lib/recipes.sh` :

```bash
# Return 0 when the tool is already installed.
recipe_nom_installed() { command -v nom >/dev/null 2>&1; }

# Install the tool (honour DRY_RUN through run_logged).
recipe_nom_install() { ... }
```

Pour un dépôt apt signé, utiliser `apt_repo_add` de `lib/aptrepo.sh`. Pour un installeur distant, utiliser `bootstrap_run_remote_script`, qui affiche le SHA-256 et demande confirmation. Si l'outil modifie le PATH, écrire un fragment avec `shellrc_write_fragment "30-nom"`.

## 4. Vérifier

```bash
shellcheck install.sh lib/*.sh bin/* tests/*.sh
FORCE_WSL=0 FORCE_GUI=1 ./tests/check-manifests.sh   # puis les trois autres combinaisons
./install.sh --dry-run --yes --only id
```
