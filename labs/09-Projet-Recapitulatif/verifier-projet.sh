#!/bin/bash
# ==============================================================================
# Atelier 09 : auto-évaluation du projet récapitulatif (namespace campus-prod)
#   bash verifier-projet.sh        toutes les étapes
#   bash verifier-projet.sh 2      exercice 2 seulement
# Lecture seule. Version Windows : verifier-projet.ps1 (mêmes contrôles).
# ==============================================================================
export MSYS_NO_PATHCONV=1
NS=campus-prod
EXO="${1:-}"
case "$EXO" in ''|[1-4]) ;; *) echo "Usage : bash verifier-projet.sh [1-4]" >&2; exit 2 ;; esac
if ! kubectl get nodes >/dev/null 2>&1; then
  echo "Cluster injoignable : vérifiez KUBECONFIG et l'état du cluster." >&2; exit 2
fi
ok=0; ko=0; actif=1

exo() { if [ -z "$EXO" ] || [ "$EXO" = "$1" ]; then actif=1; echo "=== Exercice $1 : $2 ==="; else actif=0; fi; }
# verif "libellé" "piste" "valeur attendue" "valeur obtenue"
verif() {
  if [ "$3" = "$4" ]; then printf '  [OK] %s\n' "$1"; ok=$((ok + 1))
  else printf '  [KO] %s\n       Piste : %s\n' "$1" "$2"; ko=$((ko + 1)); fi
}
jp()  { kubectl get "$1" -n "$NS" -o jsonpath="$2" 2>/dev/null; }
nom() { kubectl get "$1" -n "$NS" -o name >/dev/null 2>&1 && echo oui; }
dep() { kubectl exec "deploy/$1" -n "$NS" -- sh -c "$2" 2>/dev/null; }
endpoints() { [ -n "$(jp "endpoints/$1" '{.subsets[*].addresses[*].ip}')" ] && echo oui; }

exo 1 "socle"
if [ $actif = 1 ]; then
  verif "Namespace campus-prod" "kubectl create namespace" oui "$(kubectl get namespace $NS >/dev/null 2>&1 && echo oui)"
  verif "Secret prod-db-credentials (POSTGRES_DB, _USER, _PASSWORD)" "kubectl describe secret prod-db-credentials -n $NS : trois clés attendues" "oui" \
    "$([ -n "$(jp secret/prod-db-credentials '{.data.POSTGRES_DB}')" ] && [ -n "$(jp secret/prod-db-credentials '{.data.POSTGRES_USER}')" ] && [ -n "$(jp secret/prod-db-credentials '{.data.POSTGRES_PASSWORD}')" ] && echo oui)"
  verif "ConfigMap prod-backend-config" "kubectl get configmap -n $NS" 8080 "$(jp configmap/prod-backend-config '{.data.SERVER_PORT}')"
  verif "ResourceQuota : 8 pods" "kubectl describe resourcequota -n $NS" 8 "$(jp resourcequota/prod-quota '{.spec.hard.pods}')"
  verif "ResourceQuota : limits.cpu 4" "kubectl describe resourcequota -n $NS" 4 "$(jp resourcequota/prod-quota '{.spec.hard.limits\.cpu}')"
  verif "LimitRange : requests 50m et limits 200m par défaut" "kubectl describe limitrange -n $NS" "50m 200m" \
    "$(jp limitrange/prod-limits '{.spec.limits[0].defaultRequest.cpu} {.spec.limits[0].default.cpu}')"
fi

exo 2 "base persistante"
if [ $actif = 1 ]; then
  verif "PVC prod-postgres-pvc Bound" "Pending est normal tant qu'aucun pod ne l'utilise ; sinon kubectl describe pvc" Bound "$(jp pvc/prod-postgres-pvc '{.status.phase}')"
  verif "Stratégie Recreate" "kubectl explain deployment.spec.strategy.type" Recreate "$(jp deployment/campus-postgres '{.spec.strategy.type}')"
  verif "Le PVC est utilisé par PostgreSQL" "claimName doit valoir prod-postgres-pvc" prod-postgres-pvc "$(jp deployment/campus-postgres '{.spec.template.spec.volumes[*].persistentVolumeClaim.claimName}')"
  verif "Le volume est monté au bon endroit" "comparez mountPath et PGDATA" /var/lib/postgresql/data "$(jp deployment/campus-postgres '{.spec.template.spec.containers[0].volumeMounts[0].mountPath}')"
  verif "PostgreSQL prêt (1/1)" "kubectl describe pod, puis kubectl logs -l app=campus-postgres -n $NS" 1 "$(jp deployment/campus-postgres '{.status.readyReplicas}')"
  verif "Service postgres : au moins un pod trouvé" "le selector du Service correspond-il aux labels du pod ?" oui "$(endpoints postgres)"
fi

exo 3 "frontend"
if [ $actif = 1 ]; then
  verif "campus-frontend : 2 réplicas prêts" "kubectl describe deployment campus-frontend -n $NS" 2 "$(jp deployment/campus-frontend '{.status.readyReplicas}')"
  verif "resources : limits 150m / 128Mi" "bloc resources à écrire dans 03-frontend.yaml ; attention à l'indentation" "150m 128Mi" "$(jp deployment/campus-frontend '{.spec.template.spec.containers[0].resources.limits.cpu} {.spec.template.spec.containers[0].resources.limits.memory}')"
  verif "Service NodePort 30089" "type et nodePort du Service" "NodePort 30089" "$(jp service/campus-frontend-svc '{.spec.type} {.spec.ports[0].nodePort}')"
  verif "Le portail relaie les appels vers l'API" "api-fournie.yaml appliqué et API prête (1 à 3 min) ? targetPort ?" oui "$(dep campus-postgres 'wget -T 10 -qO- http://campus-frontend-svc/api/departments' | grep -q '\[' && echo oui)"
fi

exo 4 "sauvegarde planifiée"
if [ $actif = 1 ]; then
  verif "Planification à 2 h du matin" "minute heure jour mois jour-de-semaine" "0 2 * * *" "$(jp cronjob/campus-sauvegarde '{.spec.schedule}')"
  verif "Jamais deux sauvegardes à la fois" "kubectl explain cronjob.spec.concurrencyPolicy" Forbid "$(jp cronjob/campus-sauvegarde '{.spec.concurrencyPolicy}')"
  verif "Au moins une sauvegarde réussie" "kubectl create job … --from=cronjob/… puis kubectl logs job/…" oui \
    "$(kubectl get pods -n $NS -l app=campus-sauvegarde --field-selector=status.phase=Succeeded -o name 2>/dev/null | grep -q pod && echo oui)"
fi

total=$((ok + ko))
echo
echo "Score : ${ok} / ${total}"
if [ "$ko" -eq 0 ]; then
  if [ -z "$EXO" ]; then echo "Tous les voyants sont au vert : projet validé !"
  else echo "Exercice $EXO validé : passez à la suite !"; fi
else echo "Encore ${ko} point(s) : commencez par le premier KO, les suivants en découlent souvent."; exit 1; fi
