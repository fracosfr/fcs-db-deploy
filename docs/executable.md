# Installer l'exécutable, sans Docker

fcs est un seul fichier, qui contient aussi l'interface d'administration. Il lui faut un Linux x86_64 avec la glibc 2.34
ou plus récente : Debian 12, Ubuntu 22.04, RHEL 9, Fedora, et leurs suivants.

## 1. Télécharger l'exécutable

Il est publié dans les [versions](https://github.com/fracosfr/fcs-db-deploy/releases) de ce dépôt, avec le même numéro que
l'image Docker. C'est le même programme.

```sh
VERSION=0.2.0
FICHIER=fcs-$VERSION-linux-x86_64.tar.gz
curl -fLO https://github.com/fracosfr/fcs-db-deploy/releases/download/v$VERSION/$FICHIER
curl -fLO https://github.com/fracosfr/fcs-db-deploy/releases/download/v$VERSION/$FICHIER.sha256
sha256sum -c $FICHIER.sha256        # doit afficher « OK » ou « Réussi »
tar xzf $FICHIER
./fcs version
```

## 2. L'installer

Un utilisateur dédié, et un dossier `/var/lib/fcs` pour tout le reste (configuration, secrets, base SQLite, fichiers) :

```sh
sudo install -m 755 fcs /usr/local/bin/fcs
sudo useradd --system --home-dir /var/lib/fcs --shell /usr/sbin/nologin fcs
sudo install -d -o fcs -g fcs -m 700 /var/lib/fcs
```

## 3. Créer la configuration

```sh
sudo -u fcs fcs --config /var/lib/fcs/fcs.toml init
```

**Entrée garde la valeur proposée entre crochets.** Les réponses changent selon qui gère le HTTPS :

| Question | Caddy ou nginx sur la même machine | fcs seul |
|---|---|---|
| Accès au serveur | cette machine seulement (choix 1) | Internet (choix 2) |
| HTTPS | `proxy` (choix 3) | `letsencrypt` (choix 1) |
| Proxies de confiance | `127.0.0.1` | — |
| Port de l'API | `8055` | `443` |
| Administration | sur le port de l'API, sous `/_admin` (choix 1) | sur le port de l'API, sous `/_admin` (choix 1) |
| Adresses autorisées pour l'administration | votre adresse IP publique | votre adresse IP publique |

Exemples de chaînes de connexion : `postgres://fcs:MOT_DE_PASSE@127.0.0.1:5432/fcs`,
`mysql://fcs:MOT_DE_PASSE@127.0.0.1:3306/fcs`. Avec SQLite, un nom de fichier suffit : il est créé dans `/var/lib/fcs`.

À la fin, l'assistant demande l'email et le mot de passe (12 caractères au moins) du super-administrateur, puis affiche
une adresse `otpauth://…` : **ajoutez-la à votre application d'authentification**, elle ne sera plus affichée.

Pour écrire la configuration à la main, partir de [`fcs.toml.example`](../exemples/executable/fcs.toml.example) et de
[fcs-toml.md](fcs-toml.md), puis :

```sh
sudo -u fcs mkdir -p -m 700 /var/lib/fcs/secrets /var/lib/fcs/files
sudo -u fcs sh -c 'umask 077; fcs generate-key > /var/lib/fcs/secrets/master.key'
sudo -u fcs fcs --config /var/lib/fcs/fcs.toml check
sudo -u fcs fcs --config /var/lib/fcs/fcs.toml admin create --email vous@exemple.fr
```

## 4. L'essayer

```sh
sudo -u fcs fcs --config /var/lib/fcs/fcs.toml serve      # Ctrl+C pour arrêter
curl http://127.0.0.1:8055/health                         # dans un autre terminal : ok
```

Quand fcs écoute lui-même sur les ports 80 et 443, passer directement à l'étape 5 : un utilisateur ordinaire n'a pas le
droit d'ouvrir ces ports, le service le lui donne.

## 5. Le lancer au démarrage

Les fichiers d'exemple viennent de ce dépôt (`git clone https://github.com/fracosfr/fcs-db-deploy`, puis `cd fcs-db-deploy`).

```sh
sudo cp exemples/executable/fcs.service /etc/systemd/system/fcs.service
sudo systemctl daemon-reload
sudo systemctl enable --now fcs
journalctl -u fcs -f
```

**Sans proxy**, modifier d'abord le service : les deux lignes `CAP_NET_BIND_SERVICE`, en commentaire, remplacent la ligne
`CapabilityBoundingSet=`. La commande `setcap` que propose `fcs init` devient inutile.

## 6. Le proxy

Avec Caddy, [installé sur la machine](https://caddyserver.com/docs/install), adapter le domaine et les adresses de
[`Caddyfile`](../exemples/executable/Caddyfile) :

```sh
sudo cp exemples/executable/Caddyfile /etc/caddy/Caddyfile
sudo nano /etc/caddy/Caddyfile
sudo systemctl reload caddy
```

Le fichier est expliqué dans [caddy.md](caddy.md). Avec nginx, reprendre
[`nginx.conf`](../exemples/docker/proxy-existant/nginx.conf) : il convient tel quel.

L'administration est ensuite sur `https://api.exemple.fr/_admin/ui/`, depuis les adresses autorisées seulement.

## Au quotidien

| Besoin | Commande |
|---|---|
| Vérifier la configuration | `sudo -u fcs fcs --config /var/lib/fcs/fcs.toml check` |
| Appliquer une modification | `sudo systemctl restart fcs` |
| Reprendre l'assistant avec les réponses actuelles | `sudo -u fcs fcs --config /var/lib/fcs/fcs.toml init` |
| Double authentification perdue | `sudo -u fcs fcs --config /var/lib/fcs/fcs.toml admin reset2fa --email vous@exemple.fr` |
| Mettre à jour | sauvegarder, télécharger la nouvelle version, refaire `sudo install -m 755 fcs /usr/local/bin/fcs`, puis `sudo systemctl restart fcs` |

**À sauvegarder** : la base, `/var/lib/fcs`, et `secrets/master.key` à part, hors du serveur. Sans cette clé, les secrets
chiffrés dans la base sont perdus.
