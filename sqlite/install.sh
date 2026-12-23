#!/bin/sh
# Installe l'essai SQLite de fcs database : configuration, clé maîtresse,
# image, super-administrateur, démarrage.
#   ./install.sh dev.fco.li admin@exemple.fr
# Ré-exécutable : ce qui existe déjà (configuration, clé) est gardé.
set -eu
cd "$(dirname "$0")"
DOMAIN="${1:?usage : ./install.sh <domaine> <email du super-administrateur>}"
EMAIL="${2:?usage : ./install.sh <domaine> <email du super-administrateur>}"
IMAGE="${FCS_IMAGE:-ghcr.io/fracosfr/fcs-database}:${FCS_VERSION:-latest}"
# fcs tourne sous l'utilisateur 65532 (image sans shell) : propriété et droits
# du dossier des secrets fixés par un petit conteneur, sans sudo
as_root() { docker run --rm -v "$PWD/secrets:/secrets:z" alpine:3 sh -c "$1"; }

docker compose version >/dev/null
[ -f fcs.toml ] || sed "s/__DOMAIN__/$DOMAIN/g" fcs.toml.template > fcs.toml
[ -f Caddyfile ] || sed "s/{\$FCS_DOMAIN}/$DOMAIN/" Caddyfile.template > Caddyfile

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
docker compose ps
cat <<FIN

Prêt.
  API          : https://$DOMAIN/health   (certificat obtenu par Caddy en quelques secondes)
  OpenAPI      : https://$DOMAIN/openapi.json
  Administration et emails, depuis ton poste :
    ssh -L 8056:localhost:8056 -L 8025:localhost:8025 <serveur>
    puis http://localhost:8056/ui/  (administration)
    et   http://localhost:8025/     (Mailpit : emails envoyés par fcs)
FIN
