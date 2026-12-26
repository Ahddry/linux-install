# linux-install

Installeur déclaratif et idempotent de mon environnement Linux : outils de développement, de sécurité, configuration zsh et prompt Oh My Posh.

- **Cibles** : WSL2, machine virtuelle et poste Debian/Ubuntu natif. Les autres distributions sont refusées avec un message clair.
- **Non géré** : Red Hat et macOS. La structure (manifests et backends) permet de les ajouter plus tard.
- **Idempotent** : on peut relancer n'importe quelle commande, ce qui est déjà installé est ignoré.
- **Détection automatique** : distribution, WSL (`/proc/sys/kernel/osrelease`) et interface graphique (`$DISPLAY`, `$WAYLAND_DISPLAY`). Les outils graphiques n'apparaissent pas sur un serveur, Docker et kubectl n'apparaissent pas sous WSL (Docker Desktop tourne côté Windows).

## Démarrage rapide

```bash
git clone <url-du-depot> ~/code/projets/linux-install
cd ~/code/projets/linux-install

./install.sh --bootstrap   # prépare la machine (une seule fois)
./install.sh               # ouvre le menu de sélection
```

Pour voir ce que ferait une commande sans rien modifier, ajouter `--dry-run`.

### Ce que fait `--bootstrap`

1. Paquets apt de base : `build-essential procps curl file git wget unzip ca-certificates gnupg zsh`.
2. Homebrew (installeur officiel), puis `fzf` et `oh-my-posh` via brew.
3. `uv` et `bun` (installeurs officiels).
4. Intégration zsh : fragments de configuration, thème du prompt et bloc géré dans `~/.zshrc` (voir plus bas).
5. Proposition de `chsh` pour définir zsh comme shell de connexion, avec confirmation.

Les installeurs officiels ne sont jamais exécutés en pipe direct : le script est téléchargé, son SHA-256 est affiché, et il n'est lancé qu'après confirmation.

## Le menu

Sans option, `./install.sh` ouvre un menu fzf :

- sélection multiple avec `Tab`, tout sélectionner avec `Ctrl-A`, tout désélectionner avec `Ctrl-D`, validation avec `Entrée` ;
- les outils sont groupés par catégorie ;
- le volet de droite affiche la description détaillée de l'outil sous le curseur (`modules/details.txt`) ;
- une pastille verte `●` devant le nom indique un outil déjà installé (état lu une seule fois par gestionnaire à l'ouverture du menu ; les plugins zsh n'ont pas de pastille) ;
- les outils du socle, installés par `--bootstrap`, sont affichés en grisé en haut de la liste et ne sont pas sélectionnables.

Une confirmation est demandée avant l'installation.

## Options

| Option | Effet |
|---|---|
| (aucune) | menu interactif |
| `--bootstrap` | prépare la machine (socle) |
| `--upgrade` | met à jour apt, Homebrew, uv, bun, rustup et Opengrep (voir plus bas) |
| `--shell-config` | réinstalle les fragments zsh et le thème du prompt |
| `--list` | liste les outils disponibles dans cet environnement |
| `--only a,b` | installe uniquement ces identifiants, sans menu |
| `--profile nom` | installe la liste `profiles/<nom>.list`, sans menu |
| `--yes`, `-y` | aucune confirmation |
| `--dry-run` | affiche les actions sans rien modifier (accepte aussi les confirmations) |
| `--verbose`, `-v` | messages de debug |
| `-h`, `--help` | aide |

### Profils

Un profil est un fichier texte `profiles/<nom>.list` : un identifiant par ligne, `#` pour les commentaires.

```bash
./install.sh --profile minimal --yes
```

## Politique des sources

| Source | Utilisée pour | Pourquoi |
|---|---|---|
| Homebrew | outils en ligne de commande | versions récentes, indépendantes de la version d'Ubuntu |
| apt | paquets système et dépôts tiers signés (Docker, VS Code, Firefox, Google Cloud CLI) | intégration au système, mises à jour par `apt` |
| uv | outils Python | environnements isolés, pas de `pip` système |
| bun | outils JavaScript | remplace `npm -g` |
| installeur officiel | Homebrew, uv, bun, rustup, Opengrep, Claude Code | seule source supportée par l'éditeur |

Les dépôts apt tiers ont chacun leur clé dans `/etc/apt/keyrings` (pas d'`apt-key`), et l'empreinte de la clé est affichée dans les logs. L'installeur d'Opengrep est lancé avec `--verify-signatures` (cosign).

## Mise à jour

```bash
./install.sh --upgrade
```

Exécute dans l'ordre : `apt-get update/upgrade`, `brew update/upgrade`, `uv self update` et `uv tool upgrade --all`, `bun upgrade` et `bun update -g`, `rustup update`, puis relance l'installeur officiel d'Opengrep s'il est présent. Claude Code se met à jour seul.

## Configuration zsh

`~/.zshrc` n'est **jamais écrasé**. Le bootstrap ajoute à sa fin un bloc balisé :

```zsh
# >>> linux-install >>>
...
# <<< linux-install <<<
```

Ce bloc charge, dans l'ordre alphabétique, tous les fichiers de `~/.config/linux-install/zsh/*.zsh`. Une sauvegarde unique de l'ancien fichier est faite dans `~/.zshrc.pre-linux-install`. Tes lignes personnelles en dehors du bloc ne sont pas touchées, et relancer l'installation remplace le bloc au lieu d'en ajouter un second.

### Fragments

Les fichiers de `config/zsh/` sont copiés par `--shell-config`. D'autres sont écrits par le bootstrap ou par les modules.

| Fragment | Rôle |
|---|---|
| `05-options` | historique, options zsh, raccourcis emacs |
| `10-homebrew` | environnement Homebrew (bootstrap) |
| `20-paths` | PATH utilisateur (bootstrap) |
| `30-*` | un fragment par langage ou outil qui en a besoin (Java, .NET, Rust, `n`...) |
| `40-aliases` | couleurs, `ll`, alias git |
| `50-extra-paths` | répertoires ajoutés par `add_dir_to_path` |
| `55-autocomplete` | zsh-autocomplete, s'il est installé |
| `60-completion` | `compinit` et styles de complétion |
| `70-plugins` | zoxide, zsh-autosuggestions |
| `80-syntax-highlighting` | zsh-syntax-highlighting |
| `90-prompt` | Oh My Posh, toujours chargé en dernier |

**Règle de PATH** : les répertoires utilisateur (`~/.n/bin`, `~/.local/bin`, `~/.bun/bin`, `~/.cargo/bin`) passent avant Homebrew, pour qu'une formule brew ne masque pas Node via `n`, bun ou rustup.

Pour ajouter un répertoire au PATH, utiliser le script installé dans `~/.local/bin` (entrée `add_dir_to_path` du menu) :

```bash
add_dir_to_path ~/mon/dossier
```

## Supprimer un outil

Il n'existe pas encore de commande de désinstallation : on supprime avec le gestionnaire qui a installé l'outil (colonne `méthode` de `modules/*.manifest`, visible aussi avec `--list`).

| Méthode | Suppression |
|---|---|
| `brew`, `cask` | `brew uninstall <formule>` |
| `apt` | `sudo apt-get remove <paquet>` |
| `uv` | `uv tool uninstall <nom>` |
| `bun` | `bun remove -g <paquet>` |
| `flatpak` | `flatpak --user uninstall <id>` |
| `bin` | `rm ~/.local/bin/<nom>` |
| `recipe` | au cas par cas (Docker, Rust, Java, `n`, Claude Code, Opengrep...) : suivre la méthode propre à l'outil |

- **Plugins zsh** : ce sont des formules brew (`brew uninstall zsh-autosuggestions`). Le fragment `70-plugins` ne charge un plugin que s'il est présent, donc aucune ligne de `.zshrc` n'est à retirer.
- **Fragments `30-*`** (Java, .NET, Rust, `n`...) : ils ne sont pas supprimés avec l'outil. Ils sont inoffensifs, mais on peut effacer le fichier correspondant dans `~/.config/linux-install/zsh/`.
- Un outil supprimé réapparaît dans le menu comme non installé et peut être réinstallé à tout moment.

## Thème Oh My Posh

Le thème est `config/oh-my-posh/montheme.omp.json`, copié vers `~/.config/oh-my-posh/montheme.omp.json`.

- **Police** : une police Nerd Font est nécessaire (j'utilise MesloLGS NF). Elle s'installe côté terminal, donc côté Windows pour WSL.
- **Couleurs** : définies une seule fois dans `palette` (`green`, `red`, `yellow`, `dark`, `grey`) et référencées par `p:nom`.
- **Indicateur de statut** : le début de ligne `╭─` et `╰─` est vert après un succès, rouge après un échec. Sur Oh My Posh 26.22.0, la couleur est restée rouge après un succès sur mon poste, alors que d'autres appareils plus récents n'ont pas ce défaut. Je n'ai pas identifié la version qui l'a corrigé : en cas de symptôme, mettre à jour Oh My Posh.
- **Segments** : les langages, le cloud (AWS, kubectl) et la batterie ne s'affichent que si le contexte s'y prête. Les segments d'environnements que je n'utilise pas sont gardés volontairement.

## Ajouter un outil

Voir [docs/ajouter-un-outil.md](docs/ajouter-un-outil.md).

## Qualité

```bash
shellcheck install.sh lib/*.sh bin/* tests/*.sh
for w in 0 1; do for g in 0 1; do FORCE_WSL=$w FORCE_GUI=$g ./tests/check-manifests.sh; done; done
./install.sh --dry-run --yes --only fd,zoxide
```

- `tests/check-manifests.sh` vérifie, pour un environnement donné : identifiants uniques, méthodes connues, recettes et scripts existants, et présence d'un bloc de description pour chaque identifiant (et inversement). `FORCE_WSL` et `FORCE_GUI` permettent de couvrir les quatre combinaisons.
- La CI (`.github/workflows/ci.yml`) lance shellcheck, ces quatre vérifications et un essai à blanc.

## Limites connues

- Debian et Ubuntu uniquement.
- Sous WSL, Docker et kubectl ne sont pas proposés. Docker Desktop tourne côté Windows.
- Les descriptions de `modules/details.txt` contiennent quelques points marqués « à confirmer » (syntaxes d'Opengrep, de grype et de depscan, maintenance de bearer, KICS). Ils sont à vérifier avant de s'y fier.
- Si `compinit` signale `/usr/share/zsh/vendor-completions/_docker` introuvable, il s'agit d'un lien symbolique cassé du système, pas de cette configuration (cause probable : un paquet Docker retiré, non vérifiée). Supprimer le lien règle l'avertissement.
- Le dossier `2-essentiels/` et son `.zshrc` sont des restes de l'ancienne version, voués à disparaître.

## Licence

MIT, voir [LICENSE](LICENSE).
