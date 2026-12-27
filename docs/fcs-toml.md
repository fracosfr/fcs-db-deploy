# La configuration de fcs : `fcs.toml`

`fcs init` écrit ce fichier avec toutes les options et leur valeur. Cette page sert à le comprendre, à le modifier, ou à
l'écrire soi-même à partir d'un `fcs.toml.example`.

- [Le format](#le-format)
- [Le minimum](#le-minimum)
- [Les secrets](#les-secrets)
- [Toutes les sections](#toutes-les-sections)

## Le format

[TOML](https://toml.io/fr/) est un fichier texte fait de sections et de lignes `clé = valeur` :

```toml
# un commentaire
[server.admin]                       # une section
enabled = true                       # oui / non, sans guillemets
listen = "shared"                    # texte, entre guillemets
allow_ips = ["203.0.113.7/32"]       # liste, entre crochets

[limits]
rate_per_second = 50                 # nombre

[[sources]]                          # double crochet : un élément d'une liste,
name = "principale"                  # à répéter pour chaque base
```

- Une clé appartient à la dernière section écrite au-dessus d'elle.
- Une clé absente prend sa valeur par défaut. Une clé inconnue ou mal écrite est **refusée** au démarrage.
- Une variable d'environnement remplace une valeur : `FCS_` puis la section et la clé, séparées par `__`. Exemple :
  `FCS_LIMITS__RATE_PER_SECOND=100`.
- Après une modification : `fcs check`, puis redémarrer fcs.
- Les routes modifiées dans l'administration (Système → Routes) passent avant celles du fichier.

## Le minimum

```toml
[server.api]
listen = "0.0.0.0:8055"              # Docker ; sans Docker : "127.0.0.1:8055"

[server.admin]
listen = "shared"                    # administration sous /_admin
allow_ips = ["203.0.113.7/32"]       # votre adresse

[tls]
mode = "proxy"
trusted_proxies = ["172.30.55.0/24"] # le proxy ; sans Docker : ["127.0.0.1/32"]

[security]
master_key_file = "/var/lib/fcs/secrets/master.key"

[identity]
public_url = "https://api.exemple.fr"

[routes]
items_enabled = true
auth_enabled = true

[[sources]]
name = "principale"
engine = "sqlite"
url = "sqlite:///var/lib/fcs/principale.db?mode=rwc"
```

## Les secrets

Un mot de passe ou une clé ne s'écrit jamais dans `fcs.toml`. Les clés qui finissent par `_file` donnent le **chemin d'un
fichier** qui ne contient que le secret, lisible par fcs seul (droits `600`). Avec Docker, c'est le chemin **vu du
conteneur** : `/var/lib/fcs/secrets/…` pour votre dossier `./fcs/secrets/…`.

## Toutes les sections

« — » : aucune valeur par défaut.

### `[server]`, `[server.api]`, `[server.admin]` : où fcs écoute

| Clé | Par défaut | Rôle |
|---|---|---|
| `server.role` | `"all"` | `all`, `api` (sans administration) ou `admin` (administration seule), pour séparer sur deux serveurs |
| `server.api.listen` | `"127.0.0.1:8055"` | adresse et port de l'API. `0.0.0.0` : toutes les interfaces, nécessaire dans Docker |
| `server.admin.enabled` | `true` | active l'administration |
| `server.admin.listen` | `"127.0.0.1:8056"` | port séparé, ou `"shared"` : sur le port de l'API |
| `server.admin.allow_ips` | `[]` | adresses autorisées. Une liste vide ne filtre **rien** |
| `server.admin.prefix` | `"/_admin"` | avec `shared` : début des adresses de l'administration |
| `server.admin.host` | — | avec `shared` : sous-domaine réservé à l'administration ; `prefix` peut alors être `/` |
| `server.admin.ui_path` | `"/ui"` | chemin de l'interface, après le préfixe |

`server.api.public_url` et `server.api.base_path` existent aussi, mais n'ont pas d'effet : l'adresse publique se règle
avec `identity.public_url`.

### `[tls]` : le HTTPS

| Clé | Par défaut | Rôle |
|---|---|---|
| `mode` | `"proxy"` | `proxy` : un proxy s'occupe du HTTPS ; `native` : fcs s'en occupe |
| `trusted_proxies` | `[]` | adresses du proxy, seules autorisées à annoncer l'adresse réelle des visiteurs |
| `cert_file`, `key_file` | — | certificat et clé au format PEM, obligatoires avec `native`. Relus dès qu'ils changent |

### `[tls.acme]` : certificat Let's Encrypt obtenu par fcs

Avec `mode = "native"` ; le certificat est écrit dans `cert_file` et `key_file`.

| Clé | Par défaut | Rôle |
|---|---|---|
| `enabled` | `false` | active Let's Encrypt |
| `domains` | `[]` | tous les noms à certifier, sous-domaines compris (`*.exemple.fr` avec `dns` seulement) |
| `contact_email` | — | adresse donnée à Let's Encrypt |
| `account_file` | `"/var/lib/fcs/acme-account.json"` | compte Let's Encrypt, créé tout seul |
| `challenge` | `"http"` | vérification : `http` (port 80) ou `dns` |
| `http_listen` | `"0.0.0.0:80"` | écoute pour la vérification `http` |
| `dns_provider` | `"cloudflare"` | `cloudflare` ou `rfc2136` (BIND, Knot, PowerDNS…) |
| `cloudflare_token_file` | — | jeton d'API Cloudflare, droit `DNS:Edit` |
| `rfc2136_server`, `rfc2136_zone`, `rfc2136_key_name`, `rfc2136_key_file` | — | serveur `adresse:port`, zone, nom et clé TSIG (HMAC-SHA256, base64) |
| `dns_wait_seconds` | `20` | attente après la publication DNS |
| `renew_days` | `30` | renouvelle quand il reste moins de jours |
| `alert_email` | — | prévenu si le renouvellement échoue |
| `directory`, `ca_file`, `cloudflare_api` | Let's Encrypt, —, Cloudflare | autre autorité de certification, ou tests |

### `[security]`

| Clé | Par défaut | Rôle |
|---|---|---|
| `master_key_file` | — | clé maîtresse, qui chiffre les secrets en base. **À sauvegarder à part** |

### `[[sources]]` : les bases de données

Un bloc par base.

| Clé | Rôle |
|---|---|
| `name` | nom affiché et utilisé dans les adresses : lettres, chiffres et `_` |
| `engine` | `sqlite`, `postgres`, `mysql` ou `mariadb` |
| `url_file` | fichier qui contient la chaîne de connexion |
| `url` | chaîne de connexion en clair : pour SQLite, qui n'a pas de mot de passe |
| `read_only` | `true` : fcs ne modifie jamais cette base (`false` par défaut) |

| Moteur | Chaîne de connexion |
|---|---|
| SQLite | `sqlite:///var/lib/fcs/principale.db?mode=rwc` (`rwc` : crée le fichier s'il manque) |
| PostgreSQL | `postgres://utilisateur:motdepasse@hôte:5432/base` |
| MySQL, MariaDB | `mysql://utilisateur:motdepasse@hôte:3306/base` |

Les caractères spéciaux d'un mot de passe s'écrivent encodés : `@` devient `%40`, `:` devient `%3A`, `/` devient `%2F`.

### `[internal_tables]` : les tables de fcs

Comptes, droits, journal : fcs les range dans des tables `fcs_…`.

| Clé | Par défaut | Rôle |
|---|---|---|
| `location` | `"same"` | `same` : dans la première source ; `schema` : dans un schéma à part (pas SQLite) ; `separate` : dans une autre source |
| `schema` | `"fcs"` | nom du schéma, avec `schema` |
| `source` | — | nom de la source, avec `separate` |

### `[routes]` : ce que l'API propose

| Clé | Par défaut | Rôle |
|---|---|---|
| `items_enabled`, `items`, `items_host` | `false`, `"/items"`, — | données des tables : activées, chemin, sous-domaine |
| `auth_enabled`, `auth`, `auth_host` | `false`, `"/auth"`, — | connexion et inscription des utilisateurs |
| `files_path`, `files_host` | `"/files"`, — | fichiers (activés dans `[files]`) |
| `mcp_enabled`, `mcp_path`, `mcp_host` | `true`, `"/mcp"`, — | serveur MCP, pour les IA |
| `openapi` | `false` | documentation de l'API à `/openapi.json` |
| `batch` | `"atomic"` | écritures par lot : `atomic` (tout ou rien) ou `partial` |
| `deny` | `"not_found"` | réponse à un accès refusé : `not_found` (404) ou `explicit` (403) |
| `generic` | `false` | ancienne clé : active `items` et `auth` |

Avec un sous-domaine (`…_host`), la fonction n'est servie que là, et son chemin peut être `/`.

### `[graphql]`

| Clé | Par défaut | Rôle |
|---|---|---|
| `enabled`, `path`, `host` | `false`, `"/graphql"`, — | activation, chemin, sous-domaine |
| `max_depth`, `max_complexity`, `max_root_fields` | `8`, `500`, `10` | limites d'une requête |
| `introspection` | `false` | laisse lire le schéma, qui révèle toutes les tables gérées |

### `[realtime]` : temps réel (WebSocket)

| Clé | Par défaut | Rôle |
|---|---|---|
| `enabled`, `path`, `host` | `false`, `"/websocket"`, — | activation, chemin, sous-domaine |
| `max_connections_per_user`, `max_subscriptions` | `5`, `20` | limites par utilisateur et par connexion |
| `max_message_bytes`, `send_timeout_ms` | `16384`, `5000` | taille d'un message reçu, délai d'envoi |

### `[files]` : fichiers et images

| Clé | Par défaut | Rôle |
|---|---|---|
| `enabled` | `false` | active l'envoi de fichiers |
| `storage` | `"local"` | `local`, `s3` (et compatibles), `gcs` ou `azure` |
| `path` | `"/var/lib/fcs/files"` | dossier, avec `local` |
| `bucket` | `""` | seau (S3, GCS) ou conteneur (Azure) |
| `region`, `endpoint` | — | S3 ; `endpoint` pour un service compatible |
| `access_key_file`, `secret_key_file` | — | clés S3 ; clé du compte Azure dans `secret_key_file` |
| `account` | — | compte de stockage Azure |
| `service_account_file` | — | fichier JSON du compte de service GCS |
| `allow_http` | `false` | stockage sans HTTPS, pour des tests locaux |
| `max_bytes` | `10485760` | taille maximale d'un fichier : 10 Mo |
| `allowed_types` | JPEG, PNG, GIF, WebP, AVIF, PDF | types acceptés, reconnus d'après le **contenu** |
| `antivirus` | `"none"` | `none`, `clamd` (ClamAV) ou `icap` |
| `clamd_address`, `icap_url` | `"127.0.0.1:3310"`, `""` | adresse de l'antivirus |
| `signed_url_seconds` | `300` | durée d'un lien de téléchargement signé |
| `max_image_pixels` | `40000000` | taille maximale d'une image à transformer |
| `presets` | aucun | tailles d'images disponibles, voir ci-dessous |

```toml
[files.presets.vignette]             # utilisée par ?preset=vignette
width = 200
height = 200
fit = "cover"                        # cover ou contain
format = "webp"                      # webp, jpeg ou png
```

### `[email]`

| Clé | Par défaut | Rôle |
|---|---|---|
| `transport` | `"none"` | `none`, `smtp` ou `sendmail`. Sans email : pas de confirmation d'adresse ni de mot de passe oublié |
| `from` | `""` | expéditeur : `"Mon application <no-reply@exemple.fr>"` |
| `smtp_host`, `smtp_port` | — | serveur d'envoi |
| `smtp_tls` | `"starttls"` | `starttls` (port 587), `tls` (port 465), `none` (relais local seulement) |
| `smtp_user`, `smtp_password_file` | — | compte, à donner ensemble |
| `sendmail_command` | `"/usr/sbin/sendmail"` | avec `sendmail` ; absent de l'image Docker |
| `default_language` | `"fr"` | langue des modèles par défaut |

### `[identity]` : comptes des utilisateurs et liens des emails

| Clé | Par défaut | Rôle |
|---|---|---|
| `public_url` | — | adresse publique de l'API |
| `token_minutes` | `30` | validité des liens envoyés |
| `magic_link` | `false` | connexion par un lien reçu par email |
| `redirect_success`, `redirect_error` | — | pages de votre application après un clic sur un lien |
| `links.verify_email`, `links.reset_password`, `links.change_email`, `links.magic_link`, `links.invite`, `links.registration` | — | page de votre application pour chaque lien, avec `{token}` : `"https://app.exemple.fr/mdp?t={token}"` |

### `[auth]` : sessions et mots de passe

| Clé | Par défaut | Rôle |
|---|---|---|
| `access_ttl_seconds`, `refresh_ttl_days` | `900`, `30` | durée du jeton d'un utilisateur, et de sa session |
| `admin_access_ttl_seconds`, `admin_refresh_ttl_hours` | `900`, `8` | la même chose pour un administrateur |
| `admin_idle_minutes` | `30` | déconnexion d'un administrateur inactif |
| `max_failed_logins`, `lock_minutes` | `5`, `15` | échecs avant blocage, durée du blocage |
| `password_min_length` | `10` | longueur minimale des mots de passe |
| `password_check_breached` | `false` | refuse les mots de passe connus dans des fuites (Have I Been Pwned) |
| `breached_api_url` | Have I Been Pwned | adresse de ce service |

### `[limits]`, `[cors]`, `[cache]`

| Clé | Par défaut | Rôle |
|---|---|---|
| `limits.max_body_bytes` | `2097152` | taille maximale d'une demande, hors fichiers : 2 Mo |
| `limits.rate_per_second`, `limits.rate_burst` | `50`, `100` | demandes par seconde et par adresse, et pointe tolérée. `0` : sans limite |
| `cors.allowed_origins` | `[]` | sites autorisés à appeler l'API depuis un navigateur : `["https://app.exemple.fr"]` |
| `cache.max_entries` | `10000` | réponses gardées en mémoire |

### `[captcha]` : inscriptions

| Clé | Par défaut | Rôle |
|---|---|---|
| `turnstile_secret_file`, `hcaptcha_secret_file`, `recaptcha_secret_file` | — | clé secrète de Cloudflare Turnstile, hCaptcha ou reCAPTCHA v3 |
| `recaptcha_min_score` | `0.5` | score minimal reCAPTCHA, de 0 à 1 |
| `turnstile_url`, `hcaptcha_url`, `recaptcha_url` | adresses officielles | à changer pour des tests seulement |

### `[webauthn]` : passkeys

| Clé | Par défaut | Rôle |
|---|---|---|
| `rp_id`, `origins`, `rp_name` | `""`, `[]`, `"fcs"` | domaine de **votre application**, ses adresses (`https://…`), nom affiché. `rp_id` vide : désactivé |
| `admin_rp_id`, `admin_origins` | `""`, `[]` | la même chose pour l'interface d'administration |

### `[federation]` : partager les comptes entre plusieurs fcs

| Clé | Par défaut | Rôle |
|---|---|---|
| `mode` | `"standalone"` | `standalone` (seul), `identity` (gère les comptes) ou `application` (utilise ceux d'un autre) |
| `issuer` | `""` | avec `identity` : son adresse publique |
| `identity_url`, `client_id`, `client_secret_file` | `""`, `""`, — | avec `application` : adresse du serveur d'identité et accès |
| `groups_sync_seconds` | `60` | avec `application` : fréquence de mise à jour des groupes |
