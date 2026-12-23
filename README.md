# fcs database — installation par Docker Compose

Fichiers d'installation de [fcs database](https://github.com/fracosfr/fcs_database) : aucun binaire ici, l'image
est publiée sur `ghcr.io/fracosfr/fcs-database`.

## Essai SQLite (`sqlite/`)
fcs + Caddy (HTTPS automatique, Let's Encrypt) + Mailpit (emails attrapés).

Prérequis : Docker et Docker Compose ; un nom de domaine pointé vers le serveur ; ports 80 et 443 ouverts.

```sh
git clone https://github.com/fracosfr/fcs-db-deploy && cd fcs-db-deploy/sqlite
./install.sh dev.fco.li admin@exemple.fr
```

Le script :
1. écrit `fcs.toml` et `Caddyfile` pour le domaine (gardés s'ils existent) ;
2. télécharge l'image ;
3. tire une **clé maîtresse** (`secrets/master.key`, lisible par fcs seul) : à **sauvegarder** hors du serveur, sans elle les secrets chiffrés (2FA, fournisseurs, webhooks) sont perdus ;
4. vérifie la configuration (`fcs check`) ;
5. crée le **super-administrateur** : mot de passe demandé, puis une URL `otpauth://` à ajouter à une application d'authentification (double authentification obligatoire) ;
6. démarre l'ensemble.

### Accès
- API publique : `https://dev.fco.li/health`, `https://dev.fco.li/openapi.json`, routes `/auth/…`, `/items/…`, `/graphql`, `/files`, `/mcp`.
- **Administration** et **Mailpit** ne sont jamais publiés : seulement sur la machine, par tunnel SSH depuis ton poste :
  ```sh
  ssh -L 8056:localhost:8056 -L 8025:localhost:8025 <serveur>
  ```
  puis `http://localhost:8056/ui/` (administration) et `http://localhost:8025/` (emails).

### Exploitation
```sh
docker compose logs -f fcs                  # journaux
docker compose pull && docker compose up -d # mise à jour (FCS_VERSION=0.1.0 pour une version précise)
docker compose down                          # arrêt (données gardées)
docker compose down -v                       # arrêt et effacement des données (base, fichiers, certificats)
```
Données : volume `fcs-data` (base `app.db`, fichiers). Sauvegarde : le volume et `secrets/master.key`.

### Messages attendus
- `mode proxy mais l'API écoute sur une interface publique` : normal dans Docker. fcs écoute sur `0.0.0.0` **dans** le conteneur, mais le port 8055 n'est pas publié : seul Caddy l'atteint.

### Sécurité
- Les bases et l'administration ne sont jamais exposées ; un port publié par Docker sur `0.0.0.0` contourne `ufw` : seuls 80 et 443 le sont ici.
- Image sans shell, utilisateur non privilégié, système de fichiers en lecture seule (sauf `/var/lib/fcs`).
- Mailpit garde les emails pour les regarder : ne pas utiliser en production (prévoir un vrai SMTP avec TLS).
