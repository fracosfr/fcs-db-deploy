# fcs database — installation par Docker Compose

Fichiers d'installation de [fcs database](https://github.com/fracosfr/fcs_database) : aucun binaire ici, l'image
est publiée sur `ghcr.io/fracosfr/fcs-database`.

## Essai SQLite (`sqlite/`)
fcs + Caddy (HTTPS automatique, Let's Encrypt) + Mailpit (emails attrapés).

Prérequis : Docker et Docker Compose ; un nom de domaine pointé vers le serveur ; ports 80 et 443 ouverts.

```sh
git clone https://github.com/fracosfr/fcs-db-deploy && cd fcs-db-deploy/sqlite
./install.sh dev.fco.li admin@exemple.fr            # demande les adresses autorisées pour l'administration
./install.sh dev.fco.li admin@exemple.fr 203.0.113.7,2001:db8::42   # ou en argument
```

Le script :
1. écrit `fcs.toml` et `Caddyfile` pour le domaine, avec les **adresses autorisées** pour l'administration (par défaut : celle de ta session SSH) ;
2. télécharge l'image ;
3. tire une **clé maîtresse** (`secrets/master.key`, lisible par fcs seul) : à **sauvegarder** hors du serveur, sans elle les secrets chiffrés (2FA, fournisseurs, webhooks) sont perdus ;
4. vérifie la configuration (`fcs check`) ;
5. crée le **super-administrateur** : mot de passe demandé, puis une URL `otpauth://` à ajouter à une application d'authentification (double authentification obligatoire) ;
6. démarre l'ensemble.

### Accès
- API publique : `https://dev.fco.li/health`, `https://dev.fco.li/openapi.json`, routes `/auth/…`, `/items/…`, `/graphql`, `/files`, `/mcp`.
- **Administration** : `https://dev.fco.li/_admin/ui/`, **seulement depuis les adresses autorisées**. Deux barrières : Caddy répond 404 aux autres adresses, et fcs filtre aussi de son côté (vraie adresse du client, relue derrière Caddy). Plus la double authentification obligatoire.
  - Ton adresse change (box, réseau mobile) : relancer `./install.sh dev.fco.li <email> <nouvelle adresse>` ; la configuration et la clé sont gardées.
  - Si le domaine a aussi une adresse IPv6 (enregistrement AAAA), ton poste s'y connecte peut-être en IPv6 : autoriser aussi ton adresse IPv6.
- **Mailpit** (emails envoyés par fcs) n'est pas publié : tunnel SSH depuis ton poste, `ssh -L 8025:localhost:8025 <serveur>`, puis `http://localhost:8025/`.

### Exploitation
```sh
docker compose logs -f fcs                  # journaux
docker compose pull && docker compose up -d # mise à jour (FCS_VERSION=0.1.0 pour une version précise)
docker compose down                          # arrêt (données gardées)
docker compose down -v                       # arrêt et effacement des données (base, fichiers, certificats)
```
Données : volume `fcs-data` (base `app.db`, fichiers). Sauvegarde : le volume et `secrets/master.key`.

## Essai PostgreSQL + PostGIS (`postgres/`) — installation manuelle
fcs + PostgreSQL 17 (PostGIS, pour les colonnes géographiques) + Caddy + Mailpit. Base jamais publiée.

Si l'essai SQLite tourne, l'arrêter d'abord (mêmes ports 80 et 443) : `cd sqlite && docker compose down`.

```sh
cd fcs-db-deploy/postgres
DOMAIN=dev.fco.li
MON_IP=203.0.113.7          # ton adresse (ou plusieurs : voir plus bas)

# 1. configuration
sed "s/__DOMAIN__/$DOMAIN/g; s|__ADMIN_IPS_TOML__|\"$MON_IP/32\"|" fcs.toml.example > fcs.toml
sed "s/__DOMAIN__/$DOMAIN/g; s|__ADMIN_IPS__|$MON_IP/32|" Caddyfile.example > Caddyfile

# 2. secrets : clé maîtresse, mot de passe de la base, chaîne de connexion
mkdir -p secrets
docker run --rm ghcr.io/fracosfr/fcs-database generate-key > secrets/master.key
PW=$(openssl rand -hex 24)
printf '%s' "$PW" > secrets/pg_password
printf 'postgres://fcs:%s@postgres:5432/fcs' "$PW" > secrets/db.url
unset PW
# chacun lisible par son seul service (fcs : 65532, PostgreSQL : 999)
docker run --rm -v "$PWD/secrets:/s" alpine:3 sh -c 'chown 65532:65532 /s/master.key /s/db.url && chown 999:999 /s/pg_password && chmod 600 /s/* && chmod 755 /s'

# 3. base et emails, puis vérification de la configuration
docker compose up -d --wait postgres mailpit
docker compose run --rm fcs --config /etc/fcs/fcs.toml check

# 4. super-administrateur : mot de passe de 12 caractères AU MOINS, saisi deux fois
docker compose run --rm fcs --config /etc/fcs/fcs.toml admin create --email ton@email
#    → doit afficher « administrateur créé » puis une URL otpauth:// à ajouter
#      à ton application d'authentification. Sinon, lire le message et recommencer.

# 5. démarrage
docker compose up -d
```
- Plusieurs adresses autorisées : `fcs.toml` → `allow_ips = ["203.0.113.7/32", "2001:db8::42/128"]` et `Caddyfile` → `remote_ip 203.0.113.7/32 2001:db8::42/128`, puis `docker compose restart fcs proxy`.
- Accès : `https://dev.fco.li/health`, administration `https://dev.fco.li/_admin/ui/`, Mailpit par tunnel (`ssh -L 8025:localhost:8025 <serveur>`).
- Sauvegarde : volumes `pg-data` et `fcs-data`, et le dossier `secrets/` (`sudo` pour le lire).
- Repartir de zéro : `docker compose down -v` (efface la base, les fichiers et les certificats).

### Messages attendus
- `mode proxy mais l'API écoute sur une interface publique` : normal dans Docker. fcs écoute sur `0.0.0.0` **dans** le conteneur, mais le port 8055 n'est pas publié : seul Caddy l'atteint.

### Sécurité
- Les bases ne sont jamais exposées ; un port publié par Docker sur `0.0.0.0` contourne `ufw` : seuls 80 et 443 le sont ici. L'administration passe par 443, réservée aux adresses autorisées.
- Image sans shell, utilisateur non privilégié, système de fichiers en lecture seule (sauf `/var/lib/fcs`).
- Mailpit garde les emails pour les regarder : ne pas utiliser en production (prévoir un vrai SMTP avec TLS).
