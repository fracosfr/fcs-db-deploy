#!/bin/sh
# Installe l'essai SQLite de fcs database : configuration, clé maîtresse,
# image, super-administrateur, démarrage.
#   ./install.sh dev.fco.li admin@exemple.fr [adresses autorisées pour l'administration]
# Adresses : IPv4 ou IPv6, séparées par des virgules (une plage : 203.0.113.0/24).
# Sans adresse en argument, le script la demande (par défaut : celle de ta
# session SSH). Ré-exécutable : relancer pour changer les adresses autorisées ;
# la configuration et la clé existantes sont gardées.
set -eu
cd "$(dirname "$0")"
DOMAIN="${1:?usage : ./install.sh <domaine> <email du super-administrateur> [adresses]}"
EMAIL="${2:?usage : ./install.sh <domaine> <email du super-administrateur> [adresses]}"
IPS="${3:-}"
IMAGE="${FCS_IMAGE:-ghcr.io/fracosfr/fcs-database}:${FCS_VERSION:-latest}"
# fcs tourne sous l'utilisateur 65532 (image sans shell) : propriété et droits
# du dossier des secrets fixés par un petit conteneur, sans sudo
as_root() { docker run --rm -v "$PWD/secrets:/secrets:z" alpine:3 sh -c "$1"; }

docker compose version >/dev/null

# ---- adresses autorisées pour l'administration
if [ -z "$IPS" ]; then
  guess="${SSH_CLIENT:-}"
  guess="${guess%% *}"
  printf "Adresses autorisées pour l'administration (virgules entre plusieurs)%s : " "${guess:+ [$guess]}"
  read -r IPS || true
  IPS="${IPS:-$guess}"
fi
IPS=$(printf '%s' "$IPS" | tr -d ' ')
case "$IPS" in
  "" ) echo "aucune adresse : l'administration ne serait joignable par personne" >&2; exit 1 ;;
  *[!0-9a-fA-F:.,/]* ) echo "adresses invalides : $IPS" >&2; exit 1 ;;
esac
toml=""; caddy=""
for ip in $(printf '%s' "$IPS" | tr ',' ' '); do
  case "$ip" in
    */*) cidr="$ip" ;;
    *:*) cidr="$ip/128" ;;
    *)   cidr="$ip/32" ;;
  esac
  toml="$toml${toml:+, }\"$cidr\""
  caddy="$caddy${caddy:+ }$cidr"
done

# ---- configuration (fcs.toml gardé s'il existe ; adresses toujours mises à jour)
if [ ! -f fcs.toml ]; then
  sed "s/__DOMAIN__/$DOMAIN/g; s|__ADMIN_IPS_TOML__|$toml|" fcs.toml.template > fcs.toml
else
  sed -i "s|^allow_ips = .*|allow_ips = [$toml]|" fcs.toml
fi
sed "s/__DOMAIN__/$DOMAIN/g; s|__ADMIN_IPS__|$caddy|" Caddyfile.template > Caddyfile

echo "== image $IMAGE"
[ -n "${FCS_IMAGE:-}" ] || docker pull "$IMAGE"

mkdir -p secrets
if [ ! -f secrets/master.key ]; then
  echo "== clé maîtresse (secrets/master.key : à sauvegarder, jamais dans un dépôt)"
  key=$(docker run --rm "$IMAGE" generate-key)
  as_root "umask 077 && echo '$key' > /secrets/master.key"
fi
# lisible par fcs seul (utilisateur 65532)
as_root "chown -R 65532:65532 /secrets && chmod 755 /secrets && chmod 600 /secrets/master.key"

echo "== vérification de la configuration"
docker compose run --rm fcs --config /etc/fcs/fcs.toml check

echo "== super-administrateur $EMAIL (mot de passe demandé, 12 caractères au moins)"
docker compose run --rm ${FCS_ADMIN_PASSWORD:+-e FCS_ADMIN_PASSWORD} fcs --config /etc/fcs/fcs.toml admin create --email "$EMAIL" \
  || echo "(administrateur déjà créé ? on continue)"

echo "== démarrage"
docker compose up -d
# configuration relue (adresses autorisées modifiées par une nouvelle exécution)
docker compose restart fcs proxy >/dev/null
docker compose ps
cat <<FIN

Prêt.
  API            : https://$DOMAIN/health  (certificat obtenu par Caddy en quelques secondes)
  OpenAPI        : https://$DOMAIN/openapi.json
  Administration : https://$DOMAIN/_admin/ui/  (seulement depuis : $caddy)
  Emails (Mailpit), depuis ton poste :
    ssh -L 8025:localhost:8025 <serveur>   puis http://localhost:8025/
Adresse changée (box, réseau mobile) : relancer ./install.sh $DOMAIN $EMAIL <nouvelle adresse>
FIN
