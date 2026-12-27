# Installer avec Docker Compose

Prérequis : Docker et Docker Compose v2 ([installation](https://docs.docker.com/engine/install/)).

Les cinq exemples suivent la même idée : **tout ce qui appartient à fcs est dans un seul dossier, `fcs/`**, à côté de
`compose.yml`.

```
compose.yml
Caddyfile            selon l'exemple
.env                 mot de passe de la base, selon l'exemple
fcs/                 vu par le conteneur comme /var/lib/fcs
├── fcs.toml         la configuration
├── secrets/         clé maîtresse, chaînes de connexion, mots de passe
├── principale.db    la base, avec SQLite
└── files/           les fichiers envoyés
```

## 1. Copier l'exemple

```sh
git clone https://github.com/fracosfr/fcs-db-deploy
cp -r fcs-db-deploy/exemples/docker/sqlite-caddy ~/fcs     # ou un autre exemple
cd ~/fcs
```

## 2. Préparer le dossier de fcs

Le conteneur ne tourne pas en root mais sous l'utilisateur 65532 : le dossier doit lui appartenir.

```sh
mkdir fcs
sudo chown 65532:65532 fcs
sudo chmod 700 fcs
```

## 3. Adapter les fichiers

**`Caddyfile`** (exemples avec Caddy) : remplacer `api.exemple.fr` par votre domaine, et les adresses après `remote_ip`
par les vôtres. Une seule adresse suffit. Détails : [caddy.md](caddy.md).

**`.env`** (PostgreSQL et MariaDB) : choisir le mot de passe de la base.

```sh
echo "DB_PASSWORD=$(openssl rand -hex 24)" > .env
chmod 600 .env
cat .env        # à garder sous la main pour l'étape suivante
```

## 4. Créer la configuration avec `fcs init`

`fcs init` est un assistant : il pose des questions, écrit `fcs.toml` et les secrets, crée ses tables, puis le compte du
super-administrateur. Il se lance **dans le conteneur** :

```sh
docker compose run --rm fcs init
```

`--rm` efface ce conteneur temporaire à la fin ; les fichiers écrits restent dans `./fcs`. Avec PostgreSQL ou MariaDB, la
base démarre d'abord toute seule.

**Entrée garde la valeur proposée entre crochets.** Voici les réponses qui comptent dans Docker :

| Question | Réponse |
|---|---|
| Dossier d'installation | Entrée (`/var/lib/fcs`, c'est votre dossier `./fcs`) |
| Moteur, puis fichier ou chaîne de connexion | voir [Les bases](#les-bases) |
| Tables internes `fcs_` | Entrée : dans la même base |
| Accès au serveur | **Internet (0.0.0.0)**, proposé par défaut. Avec « cette machine seulement », rien ne pourrait joindre fcs hors du conteneur |
| HTTPS | **`proxy`** (choix 3) dans tous les cas, sauf `sans-proxy` : **`letsencrypt`** (choix 1) |
| Adresses des proxies de confiance | `172.30.55.0/24` avec Caddy dans le même `compose.yml` ; `172.30.56.1` avec `proxy-existant` |
| Nom de domaine | le vôtre, `api.exemple.fr` |
| Port de l'API | Entrée (`8055`, ou `443` pour `sans-proxy`) |
| Administration | **sur le port de l'API, sous `/_admin`** (choix 1) : un port séparé ne serait pas publié par ces exemples |
| Adresses autorisées pour l'administration | votre adresse IP publique, la même que dans le `Caddyfile` |
| Fonctions | tout est modifiable plus tard ; activer au moins les données (`/items`) et l'authentification (`/auth`) pour s'en servir |
| Emails | `none` pour commencer, ou `smtp` avec les réglages de votre fournisseur |
| Réglages avancés | Entrée à chaque question |

À la fin, l'assistant demande l'email et le mot de passe (12 caractères au moins) du super-administrateur, puis affiche
une adresse `otpauth://…` : **ajoutez-la à votre application d'authentification**, elle ne sera plus affichée. La ligne
« Démarrage » du récapitulatif concerne l'exécutable ; avec Docker, passez à l'étape 5.

### Les bases

| Exemple | Moteur | Fichier ou chaîne de connexion |
|---|---|---|
| `sqlite-caddy`, `sans-proxy` | SQLite | Entrée : `principale.db`, dans `./fcs` |
| `postgres-caddy` | PostgreSQL | `postgres://fcs:MOT_DE_PASSE@postgres:5432/fcs` |
| `mariadb-caddy` | MariaDB (ou MySQL) | `mysql://fcs:MOT_DE_PASSE@mariadb:3306/fcs` |
| `proxy-existant`, base sur la machine | au choix | hôte `host.docker.internal` |
| `proxy-existant`, base ailleurs | au choix | l'adresse du serveur de base de données |

`MOT_DE_PASSE` est la valeur de `DB_PASSWORD` dans `.env`. `postgres` et `mariadb` sont les noms des services dans
`compose.yml`, pas `localhost`.

L'assistant liste ensuite les tables trouvées et demande lesquelles gérer. Avec l'image PostGIS, une base neuve contient déjà
une quarantaine de tables techniques (`place`, `state`…) : garder « aucune ». Vos tables se créent ou s'ajoutent plus tard,
dans l'administration.

Une base installée sur la machine doit aussi accepter les connexions venant de `172.30.56.0/24` (`listen_addresses` et
`pg_hba.conf` pour PostgreSQL, `bind-address` et les droits du compte pour MySQL et MariaDB).

### Sans l'assistant

Chaque exemple contient un `fcs.toml.example` prêt à adapter. Il faut alors créer soi-même la clé maîtresse, la chaîne de
connexion et l'administrateur :

```sh
sudo install -d -o 65532 -g 65532 -m 700 fcs/secrets fcs/files
sudo install -o 65532 -g 65532 -m 600 fcs.toml.example fcs/fcs.toml
sudo nano fcs/fcs.toml                                          # voir fcs-toml.md

docker compose run --rm --no-deps -T fcs generate-key | sudo tee fcs/secrets/master.key > /dev/null
# PostgreSQL, MySQL et MariaDB seulement :
echo 'postgres://fcs:MOT_DE_PASSE@postgres:5432/fcs' | sudo tee fcs/secrets/principale.url > /dev/null
sudo chown 65532:65532 fcs/secrets/*
sudo chmod 600 fcs/secrets/*

docker compose run --rm fcs check                               # signale les erreurs
docker compose run --rm fcs admin create --email vous@exemple.fr
```

## 5. Démarrer

```sh
docker compose up -d
docker compose logs -f fcs        # Ctrl+C pour quitter
```

- `https://api.exemple.fr/health` répond `ok`.
- `https://api.exemple.fr/_admin/ui/` ouvre l'administration, depuis les adresses autorisées seulement.

Pour le cas `proxy-existant`, il reste à déclarer fcs dans votre proxy : reprendre le `Caddyfile` ou le `nginx.conf` de
l'exemple.

## Au quotidien

Toute commande de fcs se lance de la même façon, `docker compose run --rm fcs …` :

| Besoin | Commande |
|---|---|
| Vérifier la configuration | `docker compose run --rm fcs check` |
| Appliquer une modification de `fcs.toml` | `docker compose restart fcs` |
| Appliquer une modification du `Caddyfile` | `docker compose restart caddy` |
| Reprendre l'assistant avec les réponses actuelles | `docker compose run --rm fcs init`, puis `docker compose restart fcs` |
| Ajouter un administrateur | `docker compose run --rm fcs admin create --email vous@exemple.fr --role readonly` |
| Double authentification perdue | `docker compose run --rm fcs admin reset2fa --email vous@exemple.fr` |
| Arrêter, sans rien effacer | `docker compose down` |

⚠️ `docker compose down -v` efface aussi les volumes : la base PostgreSQL ou MariaDB et les certificats de Caddy.

### Mettre à jour

Faire une sauvegarde, changer le numéro de version de l'image dans `compose.yml`, puis :

```sh
docker compose pull
docker compose up -d
```

fcs met à jour ses tables internes au démarrage.

### Sauvegarder

- Le dossier `fcs/`, avec `sudo`. Avec SQLite, arrêter fcs pendant la copie (`docker compose stop fcs`).
- La base : `docker compose exec postgres pg_dump -U fcs fcs > fcs.sql`, ou
  `docker compose exec mariadb sh -c 'mariadb-dump -ufcs -p"$MARIADB_PASSWORD" fcs' > fcs.sql`.
- **`fcs/secrets/master.key` à part**, hors du serveur : sans elle, les secrets chiffrés dans la base (double
  authentification, fournisseurs de connexion, webhooks) sont perdus.

## En cas de problème

| Symptôme | Cause probable |
|---|---|
| `Permission denied` pendant `fcs init` | le dossier `fcs/` n'appartient pas à l'utilisateur 65532 (étape 2) |
| L'administration répond 404 | votre adresse n'est pas autorisée : la vérifier dans le `Caddyfile` **et** dans `allow_ips` de `fcs.toml`. En IPv6, Docker peut montrer à Caddy une adresse interne au lieu de la vôtre : retirer l'enregistrement AAAA du domaine, ou activer IPv6 dans le réseau Docker |
| L'administration répond 404 avec les bonnes adresses | `trusted_proxies` ne correspond pas au réseau du `compose.yml` : fcs voit l'adresse de Caddy, pas la vôtre |
| `Pool overlaps with other one on this address space` | la plage `172.30.55.0/24` sert déjà : en choisir une autre dans `compose.yml` et la reporter dans `trusted_proxies` |
| Caddy n'obtient pas de certificat | le domaine ne pointe pas vers le serveur, ou les ports 80 et 443 sont fermés : `docker compose logs caddy` |
| Avertissement « l'API écoute sur une interface publique » | normal avec Docker : `0.0.0.0` est l'intérieur du conteneur, et le port 8055 n'est pas publié |
