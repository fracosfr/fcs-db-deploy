# fcs database : installer un serveur

Des fichiers d'exemple et des explications pour installer **fcs database**, une API et une interface d'administration
posées sur vos bases de données (SQLite, PostgreSQL, MySQL, MariaDB).

Rien ne s'installe tout seul ici : choisissez un cas, copiez son dossier, adaptez-le.

## Choisir son installation

### Avec Docker Compose → [docs/docker.md](docs/docker.md)

| Cas | Exemple |
|---|---|
| SQLite, HTTPS par Caddy : **le plus simple pour commencer** | [`sqlite-caddy`](exemples/docker/sqlite-caddy) |
| PostgreSQL (avec PostGIS), HTTPS par Caddy | [`postgres-caddy`](exemples/docker/postgres-caddy) |
| MariaDB ou MySQL, HTTPS par Caddy | [`mariadb-caddy`](exemples/docker/mariadb-caddy) |
| Aucun proxy : fcs gère lui-même son certificat Let's Encrypt | [`sans-proxy`](exemples/docker/sans-proxy) |
| Un proxy (Caddy, nginx…) ou une base existe déjà sur le serveur | [`proxy-existant`](exemples/docker/proxy-existant) |

### Avec l'exécutable, sans Docker → [docs/executable.md](docs/executable.md)

Un seul fichier à [télécharger](https://github.com/fracosfr/fcs-db-deploy/releases) et un service systemd : [`exemples/executable`](exemples/executable).

## Comprendre les fichiers

- [docs/fcs-toml.md](docs/fcs-toml.md) : la configuration de fcs, `fcs.toml`, clé par clé.
- [docs/caddy.md](docs/caddy.md) : la configuration du proxy, `Caddyfile`.

## Ce qu'il faut avant de commencer

- Un serveur Linux x86_64.
- Un nom de domaine qui pointe vers lui (dans les exemples : `api.exemple.fr`).
- Les ports 80 et 443 ouverts.
- L'adresse IP publique depuis laquelle vous administrerez (dans les exemples : `203.0.113.7`).
- Une application d'authentification sur votre téléphone : la double authentification est obligatoire pour les administrateurs.
