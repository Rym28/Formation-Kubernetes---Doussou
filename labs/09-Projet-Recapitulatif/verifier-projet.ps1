# ==============================================================================
# Atelier 09 : auto-évaluation du projet récapitulatif (namespace campus-prod)
#   powershell -ExecutionPolicy Bypass -File verifier-projet.ps1      toutes les étapes
#   powershell -ExecutionPolicy Bypass -File verifier-projet.ps1 2    exercice 2 seulement
# Lecture seule. Version Bash : verifier-projet.sh (mêmes contrôles).
# ==============================================================================
param([ValidateSet('', '1', '2', '3', '4')][string]$Exo = '')
$ErrorActionPreference = 'SilentlyContinue'
try { [Console]::OutputEncoding = [Text.Encoding]::UTF8 } catch {}
$NS = 'campus-prod'
kubectl get nodes 2>$null | Out-Null
if ($LASTEXITCODE -ne 0) { Write-Host "Cluster injoignable : vérifiez KUBECONFIG et l'état du cluster."; exit 2 }
$script:ok = 0; $script:ko = 0

function Test-Exo($n, $titre) {
  if ($Exo -and $Exo -ne $n) { return $false }
  Write-Host "=== Exercice $n : $titre ==="; return $true
}
function Test-Point($libelle, $piste, $attendu, $obtenu) {
  if ("$obtenu" -ceq "$attendu") { Write-Host "  [OK] $libelle" -ForegroundColor Green; $script:ok++ }
  else { Write-Host "  [KO] $libelle" -ForegroundColor Red; Write-Host "       Piste : $piste" -ForegroundColor Yellow; $script:ko++ }
}
function Get-Jp($objet, $chemin) { kubectl get $objet -n $NS -o "jsonpath=$chemin" 2>$null }
function Test-Endpoints($svc) { if (Get-Jp "endpoints/$svc" '{.subsets[*].addresses[*].ip}') { 'oui' } }
function Invoke-Wget($url) { kubectl exec deploy/campus-postgres -n $NS -- wget -T 10 -qO- $url 2>$null }

if (Test-Exo '1' 'socle') {
  Test-Point 'Namespace campus-prod' `
    'kubectl create namespace' `
    'oui' $(kubectl get namespace $NS -o name 2>$null | Out-Null; if ($LASTEXITCODE -eq 0) { 'oui' })
  Test-Point 'Secret prod-db-credentials (POSTGRES_DB, _USER, _PASSWORD)' `
    'kubectl describe secret prod-db-credentials -n campus-prod : trois clés attendues' `
    'oui' $(if ((Get-Jp secret/prod-db-credentials '{.data.POSTGRES_DB}') -and (Get-Jp secret/prod-db-credentials '{.data.POSTGRES_USER}') -and (Get-Jp secret/prod-db-credentials '{.data.POSTGRES_PASSWORD}')) { 'oui' })
  Test-Point 'ConfigMap prod-backend-config' `
    'kubectl get configmap -n campus-prod' `
    '8080' (Get-Jp 'configmap/prod-backend-config' '{.data.SERVER_PORT}')
  Test-Point 'ResourceQuota : 8 pods' `
    'kubectl describe resourcequota -n campus-prod' `
    '8' (Get-Jp 'resourcequota/prod-quota' '{.spec.hard.pods}')
  Test-Point 'ResourceQuota : limits.cpu 4' `
    'kubectl describe resourcequota -n campus-prod' `
    '4' (Get-Jp 'resourcequota/prod-quota' '{.spec.hard.limits\.cpu}')
  Test-Point 'LimitRange : requests 50m et limits 200m par défaut' `
    'kubectl describe limitrange -n campus-prod' `
    '50m 200m' (Get-Jp 'limitrange/prod-limits' '{.spec.limits[0].defaultRequest.cpu} {.spec.limits[0].default.cpu}')
}

if (Test-Exo '2' 'base persistante') {
  Test-Point 'PVC prod-postgres-pvc Bound' `
    'Pending est normal tant qu''aucun pod ne l''utilise ; sinon kubectl describe pvc' `
    'Bound' (Get-Jp 'pvc/prod-postgres-pvc' '{.status.phase}')
  Test-Point 'Stratégie Recreate' `
    'kubectl explain deployment.spec.strategy.type' `
    'Recreate' (Get-Jp 'deployment/campus-postgres' '{.spec.strategy.type}')
  Test-Point 'Le PVC est utilisé par PostgreSQL' `
    'claimName doit valoir prod-postgres-pvc' `
    'prod-postgres-pvc' (Get-Jp 'deployment/campus-postgres' '{.spec.template.spec.volumes[*].persistentVolumeClaim.claimName}')
  Test-Point 'Le volume est monté au bon endroit' `
    'comparez mountPath et PGDATA' `
    '/var/lib/postgresql/data' (Get-Jp 'deployment/campus-postgres' '{.spec.template.spec.containers[0].volumeMounts[0].mountPath}')
  Test-Point 'PostgreSQL prêt (1/1)' `
    'kubectl describe pod, puis kubectl logs -l app=campus-postgres -n campus-prod' `
    '1' (Get-Jp 'deployment/campus-postgres' '{.status.readyReplicas}')
  Test-Point 'Service postgres : au moins un pod trouvé' `
    'le selector du Service correspond-il aux labels du pod ?' `
    'oui' (Test-Endpoints postgres)
}

if (Test-Exo '3' 'frontend') {
  Test-Point 'campus-frontend : 2 réplicas prêts' `
    'kubectl describe deployment campus-frontend -n campus-prod' `
    '2' (Get-Jp 'deployment/campus-frontend' '{.status.readyReplicas}')
  Test-Point 'resources : limits 150m / 128Mi' `
    'bloc resources à écrire dans 03-frontend.yaml ; attention à l''indentation' `
    '150m 128Mi' (Get-Jp 'deployment/campus-frontend' '{.spec.template.spec.containers[0].resources.limits.cpu} {.spec.template.spec.containers[0].resources.limits.memory}')
  Test-Point 'Service NodePort 30089' `
    'type et nodePort du Service' `
    'NodePort 30089' (Get-Jp 'service/campus-frontend-svc' '{.spec.type} {.spec.ports[0].nodePort}')
  Test-Point 'Le portail relaie les appels vers l''API' `
    'api-fournie.yaml appliqué et API prête (1 à 3 min) ? targetPort ?' `
    'oui' $(if ((Invoke-Wget 'http://campus-frontend-svc/api/departments') -match '\[') { 'oui' })
}

if (Test-Exo '4' 'sauvegarde planifiée') {
  Test-Point 'Planification à 2 h du matin' `
    'minute heure jour mois jour-de-semaine' `
    '0 2 * * *' (Get-Jp 'cronjob/campus-sauvegarde' '{.spec.schedule}')
  Test-Point 'Jamais deux sauvegardes à la fois' `
    'kubectl explain cronjob.spec.concurrencyPolicy' `
    'Forbid' (Get-Jp 'cronjob/campus-sauvegarde' '{.spec.concurrencyPolicy}')
  Test-Point 'Au moins une sauvegarde réussie' `
    'kubectl create job … --from=cronjob/… puis kubectl logs job/…' `
    'oui' $(if (kubectl get pods -n $NS -l app=campus-sauvegarde --field-selector=status.phase=Succeeded -o name 2>$null) { 'oui' })
}

Write-Host ''
Write-Host "Score : $script:ok / $($script:ok + $script:ko)"
if ($script:ko -eq 0) {
  if ($Exo) { Write-Host "Exercice $Exo validé : passez à la suite !" -ForegroundColor Green }
  else { Write-Host 'Tous les voyants sont au vert : projet validé !' -ForegroundColor Green }
} else {
  Write-Host "Encore $script:ko point(s) : commencez par le premier KO, les suivants en découlent souvent."; exit 1
}
