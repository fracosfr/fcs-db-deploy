# Le proxy Caddy : comprendre le `Caddyfile`

[Caddy](https://caddyserver.com) reçoit les visiteurs en HTTPS et transmet leurs demandes à fcs. Il obtient et renouvelle
les certificats Let's Encrypt tout seul : écrire le nom de domaine suffit.

## Le fichier des exemples, ligne par ligne

```caddyfile
api.exemple.fr {
	@admin path /_admin /_admin/*
	handle @admin {
		@autorise remote_ip 203.0.113.7/32 2001:db8::42/128
		handle @autorise {
			reverse_proxy fcs:8055
		}
		handle {
			respond 404
		}
	}

	handle {
		reverse_proxy fcs:8055
	}
}
```

| Élément | Rôle |
|---|---|
| `api.exemple.fr { … }` | un **site** : tout ce qui est entre accolades concerne ce domaine. Le HTTPS et la redirection depuis HTTP sont automatiques |
| `@admin path …` | un **filtre** nommé `@admin` : les adresses `/_admin` et celles qui commencent par `/_admin/` |
| `handle @admin { … }` | quoi faire quand le filtre correspond. Parmi des `handle` voisins, **un seul** s'applique |
| `remote_ip …` | filtre sur l'adresse du visiteur ; plusieurs valeurs séparées par des **espaces**. `/32` désigne une seule adresse IPv4, `/128` une seule adresse IPv6, `/24` une plage |
| `respond 404` | répond « introuvable », comme si l'administration n'existait pas |
| `handle { … }` sans filtre | tout le reste |
| `reverse_proxy fcs:8055` | transmet à fcs. `fcs` est le nom du service dans `compose.yml` ; hors de Docker, écrire `127.0.0.1:8055` |

Les commentaires commencent par `#`. Une accolade ouvrante se met en fin de ligne, après une espace.

Rien à ajouter pour le temps réel (WebSocket), ni pour transmettre l'adresse du visiteur : Caddy le fait de lui-même.

## L'accord avec `fcs.toml`

| Dans le `Caddyfile` | Dans `fcs.toml` |
|---|---|
| le domaine | `identity.public_url = "https://api.exemple.fr"` |
| les adresses de `remote_ip` | `server.admin.allow_ips`, les mêmes, entre guillemets et séparées par des virgules |
| le chemin `/_admin` | `server.admin.prefix` |
| le port de `reverse_proxy` | `server.api.listen` |
| l'adresse de Caddy lui-même | `tls.trusted_proxies` |

L'administration est ainsi filtrée deux fois, par Caddy et par fcs. `trusted_proxies` est indispensable : sans lui, fcs
prend l'adresse de Caddy pour celle de tous les visiteurs. N'y mettre **que** l'adresse ou le réseau du proxy, car fcs croit
ce que ces adresses lui annoncent.

## Autres cas

### L'administration sur son propre sous-domaine

Dans `fcs.toml` :

```toml
[server.admin]
listen = "shared"
host = "admin.exemple.fr"
prefix = "/"
allow_ips = ["203.0.113.7/32"]
```

L'interface est alors sur `https://admin.exemple.fr/ui/`. Le `Caddyfile` :

```caddyfile
api.exemple.fr {
	reverse_proxy fcs:8055
}

admin.exemple.fr {
	@autorise remote_ip 203.0.113.7/32
	handle @autorise {
		reverse_proxy fcs:8055
	}
	handle {
		respond 404
	}
}
```

### Une fonction sur son sous-domaine

Avec, par exemple, `items_host = "data.exemple.fr"` dans la section `[routes]`, il suffit d'ajouter le nom au site,
séparé par une virgule. fcs choisit la fonction d'après le domaine demandé :

```caddyfile
api.exemple.fr, data.exemple.fr {
	reverse_proxy fcs:8055
}
```

Avec le filtre `/_admin` des exemples, garder les blocs `handle`. Chaque nom doit pointer vers le serveur.

### Une application web à côté de l'API

```caddyfile
app.exemple.fr {
	root * /srv/app
	try_files {path} /index.html
	file_server
}
```

Autoriser ensuite ce site à appeler l'API depuis le navigateur, dans `fcs.toml` : `[cors]`,
`allowed_origins = ["https://app.exemple.fr"]`. Avec Docker, monter aussi le dossier `/srv/app` dans le service `caddy`.

### Votre propre certificat

```caddyfile
api.exemple.fr {
	tls /etc/caddy/certs/cert.pem /etc/caddy/certs/key.pem
	reverse_proxy fcs:8055
}
```

### Un essai sans nom de domaine

Avec `localhost` à la place du domaine, Caddy crée son propre certificat ; le navigateur affiche un avertissement. Mettre
aussi `public_url = "https://localhost"` dans `fcs.toml`.

### Un autre service devant Caddy (Cloudflare, répartiteur de charge)

Caddy voit alors l'adresse de ce service, et `remote_ip` ne filtre plus vos visiteurs. Déclarer les plages du service en
tête du fichier, et remplacer `remote_ip` par `client_ip` :

```caddyfile
{
	servers {
		trusted_proxies static 192.0.2.0/24
	}
}
```

## Vérifier et appliquer

| | Avec Docker Compose | Caddy installé sur la machine |
|---|---|---|
| Vérifier | `docker compose run --rm --no-deps caddy caddy validate --config /etc/caddy/Caddyfile` | `caddy validate --config /etc/caddy/Caddyfile` |
| Appliquer | `docker compose restart caddy` | `sudo systemctl reload caddy` |
| Journaux | `docker compose logs caddy` | `journalctl -u caddy` |

Avec Docker, garder le volume `caddy-data` : il contient les certificats. Let's Encrypt limite le nombre de nouveaux
certificats par semaine.
