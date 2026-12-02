#!/bin/bash
# ==============================================================================
# Machine « usine » : prépare l'environnement complet d'un atelier sur le cluster
# kubeadm, depuis l'instance bootstrap. Équivaut à l'étape 0 de l'énoncé.
#
# Usage (depuis votre poste) :
#   ssh bootstrap lab-prepare 06           prépare l'Atelier 06 (relançable)
#   ssh bootstrap lab-prepare 06 --reset   efface l'environnement puis le recrée
#
# Atelier 06 : namespace campus-dev, Secret, starter (portail, API, base) et pile
# de supervision (Metrics Server, Prometheus, Grafana et son tableau de bord).
# Node Problem Detector et les incidents restent à faire : ce sont les exercices.
#
# Variable facultative : LAB_CONTEXT (contexte kubectl, défaut : cluster kubeadm)
# ==============================================================================
set -euo pipefail

SCRIPT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/$(basename "${BASH_SOURCE[0]}")"
LABS_DIR="$(cd "$(dirname "$SCRIPT")/../.." && pwd)"
CONTEXT="${LAB_CONTEXT:-kubernetes-admin@kubernetes}"
NS="campus-dev"
LAB="" RESET=0

usage() { echo "Usage : lab-prepare 06 [--reset]" >&2; exit 1; }
step() { printf '\n\033[36m==> [%s/6] %s\033[0m\n' "$1" "$2"; }
ok() { printf '   \033[32m%s\033[0m\n' "$1"; }
die() { printf '\n\033[31mERREUR : %s\033[0m\n' "$1" >&2; exit 1; }

while [ $# -gt 0 ]; do
  case "$1" in
    06 | 6) LAB=06 ;;
    --reset) RESET=1 ;;
    --install)
      # Crée la commande lab-prepare (root, sur bootstrap uniquement)
      printf '#!/bin/bash\nexec bash "%s" "$@"\n' "$SCRIPT" >/usr/local/bin/lab-prepare
      chmod 0755 /usr/local/bin/lab-prepare
      exit 0 ;;
    *) usage ;;
  esac
  shift
done
[ -n "$LAB" ] || usage

START=$(date +%s)
DIR="${LABS_DIR}/06-Administration & Supervision"
[ -d "$DIR/starter" ] || die "Dossier introuvable : $DIR"

k() { kubectl --context "$CONTEXT" "$@"; }
diagnostic() {
  echo ""
  k get pods -n "$NS" -o wide || true
  k get pods -n monitoring -o wide || true
  k get events -n "$NS" --field-selector type=Warning --sort-by=.metadata.creationTimestamp 2>/dev/null | tail -n 10 || true
}
rollout() { # namespace objet
  k -n "$1" rollout status "$2" --timeout=300s || { diagnostic; die "$2 n'est pas prêt après 5 minutes (voir ci-dessus)."; }
}
# Réessaie une commande pendant 3 minutes
retry() { for _ in $(seq 1 36); do "$@" >/dev/null 2>&1 && return 0; sleep 5; done; return 1; }

# ------------------------------------------------------------------------------
step 1 "Cluster"
# ------------------------------------------------------------------------------
k get --raw /readyz >/dev/null 2>&1 \
  || die "Le cluster ne répond pas : créez-le ou redémarrez-le avec « ssh bootstrap cluster-create »."
k wait --for=condition=Ready nodes --all --timeout=300s
kubectl config use-context "$CONTEXT" >/dev/null

# ------------------------------------------------------------------------------
step 2 "Remise à zéro"
# ------------------------------------------------------------------------------
if [ "$RESET" -eq 1 ]; then
  k delete namespace "$NS" monitoring --ignore-not-found
  k delete pv pv-postgres --ignore-not-found
  k delete -f "$DIR/npd/npd.yaml" --ignore-not-found
  k delete -f "$DIR/monitoring/01-metrics-server.yaml" --ignore-not-found
  for n in $(k get nodes -o name); do k uncordon "${n#node/}"; done
else
  # Un PV « Released » (namespace supprimé sans le PV) bloquerait le nouveau PVC.
  # Politique Retain : supprimer l'objet PV n'efface pas les données du nœud.
  if [ "$(k get pv pv-postgres -o jsonpath='{.status.phase}' 2>/dev/null || true)" = "Released" ]; then
    k delete pv pv-postgres
  fi
  ok "Aucune (option --reset pour repartir de zéro)."
fi
cordoned="$(k get nodes -o jsonpath='{range .items[?(@.spec.unschedulable==true)]}{.metadata.name} {end}')"
if [ -n "$cordoned" ]; then
  echo "   ATTENTION : nœud retiré du service : ${cordoned}(remise en service : kubectl uncordon <nœud>)"
fi

# ------------------------------------------------------------------------------
step 3 "Application Campus Summer Portal (namespace ${NS})"
# ------------------------------------------------------------------------------
k create namespace "$NS" --dry-run=client -o yaml | k apply -f -
kubectl config set-context "$CONTEXT" --namespace="$NS" >/dev/null
k -n "$NS" create secret generic campus-db-credentials \
  --from-literal=POSTGRES_DB=campus --from-literal=POSTGRES_USER=campus \
  --from-literal='POSTGRES_PASSWORD=CampusSecret2026!' --dry-run=client -o yaml | k -n "$NS" apply -f -
# Contraintes de l'Atelier 07 : elles bloqueraient les incidents simulés
k -n "$NS" delete resourcequota,limitrange --all
k -n "$NS" apply -f "$DIR/starter/"

# ------------------------------------------------------------------------------
step 4 "Pile de supervision (Metrics Server, Prometheus, Grafana)"
# ------------------------------------------------------------------------------
for f in "$DIR"/monitoring/*.yaml; do k apply -f "$f"; done

# ------------------------------------------------------------------------------
step 5 "Attente du démarrage (2 à 5 minutes la première fois)"
# ------------------------------------------------------------------------------
rollout "$NS" deployment/campus-postgres
rollout "$NS" deployment/campus-backend
rollout "$NS" deployment/campus-frontend
rollout kube-system deployment/metrics-server
rollout monitoring deployment/prometheus
rollout monitoring deployment/grafana

# ------------------------------------------------------------------------------
step 6 "Contrôle : métriques et tableau de bord"
# ------------------------------------------------------------------------------
PROM="/api/v1/namespaces/monitoring/services/prometheus:9090/proxy/api/v1/query"
QUERY='count(container_memory_working_set_bytes%7Bnamespace%3D%22campus-dev%22%2Ccontainer%21%3D%22%22%7D)'
has_metrics() { k get --raw "${PROM}?query=${QUERY}" | grep '"value":'; }
has_dashboard() {
  k -n monitoring exec deployment/grafana -- \
    wget -qO- "http://admin:admin2026@localhost:3000/api/dashboards/uid/campus-k8s" | grep 'Campus Summer Portal'
}
# kubectl top échoue tant que Metrics Server n'a pas fait sa première collecte
retry k top nodes || die "Metrics Server ne répond pas (kubectl top nodes)."
ok "kubectl top : OK"
retry has_metrics || die "Prometheus ne renvoie aucune métrique de ${NS}."
ok "Prometheus : métriques de ${NS} reçues"
retry has_dashboard || die "Le tableau de bord n'est pas chargé dans Grafana (ConfigMap grafana-dashboards)."
ok "Grafana : tableau de bord chargé"

IP="$(k config view --minify -o jsonpath='{.clusters[0].cluster.server}' | sed -E 's#https://([^:/]+).*#\1#')"

printf '\n\033[32m==> Atelier %s prêt en %s s\033[0m\n' "$LAB" "$(($(date +%s) - START))"
echo ""
echo "  Portail : http://${IP}:30088"
echo "  Grafana : http://${IP}:30300   (admin / admin2026)"
echo "            Dashboards > Campus Summer Portal - Métriques"
echo ""
echo "  Port 30300 filtré ? Depuis votre poste : ssh -L 3000:${IP}:30300 bootstrap"
echo "                      puis http://localhost:3000"
