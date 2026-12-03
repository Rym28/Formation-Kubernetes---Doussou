# Atelier 09 : Projet Récapitulatif — Le Campus Summer Portal en production

### Objectifs Pédagogiques :
* **Déployer** le Campus Summer Portal dans un namespace de production : base et frontend à partir de squelettes à compléter, API fournie.
* **Réinvestir** les acquis des 3 jours : ConfigMap et Secret, PVC dynamique, quotas, Service NodePort, CronJob.
* **Valider** chaque exercice avec un script d'auto-évaluation, puis **prouver** la résilience du portail par un crash-test en direct.

<div class="admonition info" markdown>
<p class="admonition-title"><strong>Compatibilité OS</strong></p>

Vous complétez des fichiers YAML dans votre éditeur et les appliquez avec `kubectl apply -f` : les commandes sont **identiques** sous Windows (PowerShell), Linux et macOS. Le script d'auto-évaluation existe en deux versions (PowerShell et Bash).

</div>

<div class="admonition note" markdown>
<p class="admonition-title"><strong>Environnement : le cluster 3 nœuds de l'Atelier 01, piloté depuis votre poste</strong></p>

Dans chaque nouveau terminal, placé à la racine du dépôt :

* Windows (PowerShell) : `$env:KUBECONFIG = "$PWD\labs\01-Installation-Cluster\terraform\kubeconfig.yaml"`
* Linux / macOS (Bash) : `export KUBECONFIG=$PWD/labs/01-Installation-Cluster/terraform/kubeconfig.yaml`

**SSH bloqué ? AWS CloudShell ([Atelier 01bis](../01bis-Installation-Cluster-CloudShell/README.md)) :** dans CloudShell, ouvrez le terminal `ssh bootstrap`, puis `cd ~/formation`. `kubectl` y pointe déjà sur le cluster : ne définissez pas `KUBECONFIG`. Prenez les blocs **Linux / macOS** et ouvrez les applications par leur NodePort (`http://<IP publique d'un nœud>:<port>`).

</div>

<div class="admonition note" markdown>
<p class="admonition-title"><strong>Namespace de travail : <code>campus-prod</code></strong></p>

Ce projet se déroule dans **`campus-prod`**, et non dans `campus-dev`. Vos manifests déclarent `metadata.namespace: campus-prod` et vos commandes utilisent `-n campus-prod` : votre environnement de développement reste intact.

</div>

---

## Contexte Métier

Les candidatures pour les stages d'été ouvrent **lundi**. La direction du numérique vous confie la mise en production du **Campus Summer Portal** : trois niveaux, isolés dans leur namespace, plafonnés en ressources, sauvegardés chaque nuit et capables de survivre à la perte de la base.

```mermaid
flowchart TD
    User["Navigateur"] -->|NodePort 30089| FESvc["Service campus-frontend-svc<br/>(NodePort 30089)"]
    FESvc --> FE["campus-frontend<br/>(2 réplicas)"]
    FE -->|HTTP 8080| BESvc["Service campus-backend<br/>(ClusterIP 8080)"]
    BESvc --> BE["campus-backend, fourni<br/>(2 réplicas)"]
    BE -->|TCP 5432| DBSvc["Service postgres<br/>(ClusterIP 5432)"]
    DBSvc --> DB["campus-postgres<br/>(PVC 1 Gio)"]
    CJ["CronJob campus-sauvegarde"] -->|TCP 5432| DBSvc

    subgraph Gouvernance
        CM["ConfigMap prod-backend-config"]
        SEC["Secret prod-db-credentials"]
        RQ["ResourceQuota prod-quota + LimitRange prod-limits"]
    end
```

<div class="admonition tip" markdown>
<p class="admonition-title"><strong>Mode d'emploi : complétez, appliquez, vérifiez</strong></p>

* **En binôme, 60 minutes maximum**, puis 2 minutes de restitution (crash-test en direct). Alternez le clavier à chaque exercice.
* Chaque exercice a son **squelette** : remplacez les `____`, en vous aidant des commentaires. **Le guidage diminue** d'un exercice à l'autre.
* Toujours la même boucle : **compléter → appliquer → vérifier**. Chaque `KO` affiche une piste.
* Bloqués plus de 5 minutes ? Ouvrez **un** indice à la fois : le premier fait réfléchir, le dernier montre presque tout.

| Exercice | Mission | Durée | Points |
| :--- | :--- | ---: | ---: |
| 0 | Préparer la copie de travail | 3 min | – |
| 1 | Le socle : Secret, ConfigMap, quotas | 12 min | 6 |
| 2 | La base persistante (et l'API fournie) | 17 min | 6 |
| 3 | Le frontend et le crash-test | 16 min | 4 |
| 4 | La sauvegarde de nuit | 12 min | 3 |
| | **Objectif** | **60 min** | **19** |

Les défis sont facultatifs et hors chronomètre.

</div>

### Étape 0 : Préparer votre copie de travail

Depuis la racine du dépôt (si le dossier `squelettes` est absent, lancez d'abord `git pull`) :

**Votre poste**

```bash
cd labs/09-Projet-Recapitulatif
cp -r squelettes projet
```

Travaillez **uniquement dans `projet/`** : vous pourrez toujours reprendre un squelette d'origine. Gardez ce terminal : toutes les commandes suivantes partent de ce dossier.

---

## Exercice 1 : Isoler et configurer la production

<div class="admonition abstract" markdown>
<p class="admonition-title"><strong>Ce que vous allez prouver</strong></p>

Vous savez préparer un namespace de production : configuration externalisée, identifiants protégés, consommation plafonnée.

</div>

### Étape 1 : Créer le namespace et le Secret

Créez **vous-mêmes**, en ligne de commande :

1. le namespace `campus-prod` ;
2. le Secret `prod-db-credentials`, de type `generic`, avec trois clés : `POSTGRES_DB=campus`, `POSTGRES_USER=campus`, `POSTGRES_PASSWORD=ProductionSecretKey2026!`.

<details class="tip" markdown>
<summary><strong>Indice : la forme de la commande</strong></summary>

Complétez (gardez les apostrophes autour du mot de passe : le `!` est spécial en Bash) :

```bash
kubectl create ____ campus-prod
kubectl create secret ____ prod-db-credentials -n ____ --from-literal=POSTGRES_DB=campus --from-literal=____ --from-literal='POSTGRES_PASSWORD=ProductionSecretKey2026!'
```

</details>

### Étape 2 : Compléter et appliquer le socle

Complétez `projet/01-socle.yaml` (6 trous). Cahier des charges : **8 pods** au maximum ; `limits.cpu` total : **4** ; par défaut, un conteneur reçoit **50m / 64Mi** de requests et **200m / 256Mi** de limits.

**Votre poste**

```bash
kubectl apply --dry-run=server -f projet/01-socle.yaml
kubectl apply -f projet/01-socle.yaml
```

<details class="tip" markdown>
<summary><strong>Indice : 1. se poser les bonnes questions</strong></summary>

* Configuration **non sensible** ou mot de passe : deux objets différents (Atelier 05, exercices 1 et 2).
* Le plafond porte-t-il sur **chaque conteneur** ou sur le **namespace entier** ? (Atelier 07, exercice 1)

</details>

<details class="tip" markdown>
<summary><strong>Indice : 2. demander à Kubernetes</strong></summary>

```bash
kubectl explain limitrange.spec.limits
kubectl explain resourcequota.spec.hard
```

Cherchez les deux champs dont le nom commence par `default`.

</details>

### Étape 3 : Vérifier

**Windows (PowerShell)**

```powershell
powershell -ExecutionPolicy Bypass -File verifier-projet.ps1 1
```

**Linux / macOS**

```bash
bash verifier-projet.sh 1
```

<div class="admonition question" markdown>
<p class="admonition-title"><strong>À vous de répondre</strong></p>

1. Le ResourceQuota plafonne les `requests` et les `limits`. Qu'arriverait-il à un pod qui n'en déclare pas, sans le LimitRange ? Vous le constaterez à l'exercice 4.

</div>

---

## Exercice 2 : Déployer la base persistante

<div class="admonition abstract" markdown>
<p class="admonition-title"><strong>Ce que vous allez prouver</strong></p>

Vous savez déployer une base dont les données survivent au pod.

</div>

### Étape 1 : Parier avant d'agir

<div class="admonition question" markdown>
<p class="admonition-title"><strong>À vous de répondre</strong></p>

1. Un pod en Deployment est jetable. Dans `projet/02-base.yaml`, quelles lignes font que les données, elles, ne le sont pas ?
2. Si le label du pod et le `selector` du Service diffèrent d'une lettre, quel message d'erreur obtiendrez-vous ? Notez votre pari.

</div>

### Étape 2 : Compléter et appliquer la base

Complétez `projet/02-base.yaml` (8 trous). Cahier des charges : **1 Gi** en `ReadWriteOnce`, stratégie **`Recreate`**, identifiants lus dans `prod-db-credentials`, données dans `/var/lib/postgresql/data`.

**Votre poste**

```bash
kubectl apply -f projet/02-base.yaml
kubectl rollout status deployment/campus-postgres -n campus-prod --timeout=120s
kubectl get pvc,pods -n campus-prod
```

<details class="tip" markdown>
<summary><strong>Indice : 1. suivre les noms à la trace</strong></summary>

Chaque trou renvoie à un nom écrit ailleurs :

* `claimName` → le nom du PVC, en haut du fichier ;
* `secretRef.name` → le Secret de l'exercice 1 ;
* les deux `app:` → le `matchLabels` du Deployment.

</details>

<details class="tip" markdown>
<summary><strong>Indice : 2. le pod ne démarre pas</strong></summary>

| Ce que vous voyez | Où regarder |
| :--- | :--- |
| PVC `Pending` | Pod déjà créé ? `kubectl describe pvc prod-postgres-pvc -n campus-prod` |
| Pod `Pending` | `claimName` ? `kubectl describe pod -l app=campus-postgres -n campus-prod` |
| `CreateContainerConfigError` | Nom du Secret |
| `CrashLoopBackOff` | `kubectl logs -l app=campus-postgres -n campus-prod` |
| `selector does not match template labels` | Le label du pod |

</details>

### Étape 3 : Vérifier

**Windows (PowerShell)**

```powershell
powershell -ExecutionPolicy Bypass -File verifier-projet.ps1 2
```

**Linux / macOS**

```bash
bash verifier-projet.sh 2
```

<div class="admonition tip" markdown>
<p class="admonition-title"><strong>Défi facultatif (3 minutes) : cassez-le pour comprendre</strong></p>

Changez le `selector` du **Service** en `app: campus-db`, réappliquez et relancez la vérification. Votre pari de l'étape 1 était-il bon ? Trouvez la commande qui montre le problème, puis réparez.

</div>

### Étape 4 : Déployer l'API fournie

Le fichier `projet/api-fournie.yaml` est **complet** : appliquez-le sans le modifier. Il utilise votre ConfigMap, votre Secret et votre Service `postgres`.

**Votre poste**

```bash
kubectl apply -f projet/api-fournie.yaml
```

L'API démarre en 1 à 3 minutes : **n'attendez pas**, passez à l'exercice 3.

---

## Exercice 3 : Ouvrir le portail et tester la panne

<div class="admonition abstract" markdown>
<p class="admonition-title"><strong>Ce que vous allez prouver</strong></p>

Vous savez ouvrir le portail aux utilisateurs et démontrer qu'il survit à une panne.

</div>

### Étape 1 : Compléter et exposer le frontend

Complétez `projet/03-frontend.yaml` : 6 trous, **et un bloc `resources` à écrire vous-mêmes**. Cahier des charges : image `regaieg/campus:frontend-1.0.0`, conteneur sur le port 8080, Service exposé hors du cluster sur le port **30089** (`30088` et `30090` sont pris par les ateliers précédents).

**Votre poste**

```bash
kubectl apply -f projet/03-frontend.yaml
kubectl rollout status deployment/campus-frontend -n campus-prod --timeout=120s
kubectl rollout status deployment/campus-backend -n campus-prod --timeout=300s
```

La dernière commande attend que l'API fournie soit prête.

<details class="tip" markdown>
<summary><strong>Indice : l'API ne devient pas prête</strong></summary>

* `0/1 Running` : patientez, 1 à 3 minutes selon la charge du nœud. Un pod redémarré **une** fois : normal au premier lancement.
* Redémarrages répétés : `kubectl logs deploy/campus-backend -n campus-prod --previous`. `UnknownHostException` ? Le Service `postgres`. `password authentication failed` ? Le Secret.
* `CreateContainerConfigError` : le ConfigMap ou le Secret de l'exercice 1 manque.

</details>

<details class="tip" markdown>
<summary><strong>Indice : 1. les trois ports</strong></summary>

Navigateur → `nodePort` (sur le nœud) → `port` (Service) → `targetPort` (conteneur). Lequel est 30089 ? Lequel est 8080 ?

</details>

<details class="tip" markdown>
<summary><strong>Indice : 2. la forme du bloc <code>resources</code></strong></summary>

```yaml
        ports:
        - containerPort: 8080
        resources:
          ____:
            cpu: 50m
            memory: ____
          ____:
            cpu: ____
            memory: 128Mi
```

</details>

### Étape 2 : Vérifier

**Windows (PowerShell)**

```powershell
powershell -ExecutionPolicy Bypass -File verifier-projet.ps1 3
```

**Linux / macOS**

```bash
bash verifier-projet.sh 3
```

### Étape 3 : Crash-test en direct

Ouvrez `http://<IP publique d'un nœud>:30089`, déposez une candidature **au nom de votre binôme** et vérifiez qu'elle s'affiche.

<details class="tip" markdown>
<summary><strong>Indice : trouver l'adresse du portail</strong></summary>

Le NodePort répond sur **tous** les nœuds. Prenez l'IP publique de `k8s-control` (fixe), écrite dans votre kubeconfig : `kubectl config view --minify` affiche `server: https://<IP publique>:6443`. Sous Minikube : `minikube service campus-frontend-svc -n campus-prod --url`.

</details>

<div class="admonition question" markdown>
<p class="admonition-title"><strong>Pariez avant de lancer</strong></p>

1. Après la perte de la base, la candidature sera-t-elle perdue ? Le portail sera-t-il coupé, et combien de secondes ?

</div>

Dans un **second terminal** (avec `KUBECONFIG` défini), observez :

**Votre poste**

```bash
kubectl get pods -n campus-prod -w
```

Dans le premier, tuez brutalement la base :

**Votre poste**

```bash
kubectl delete pod -l app=campus-postgres -n campus-prod --force --grace-period=0
kubectl wait --for=condition=ready pod -l app=campus-postgres -n campus-prod --timeout=90s
```

L'avertissement `Immediate deletion does not wait…` est attendu. Attendez 30 secondes, le temps que l'API se reconnecte, puis rafraîchissez le portail.

<div class="admonition question" markdown>
<p class="admonition-title"><strong>À vous de répondre</strong></p>

1. La candidature est-elle toujours là ? Quel objet l'a protégée ?
2. Qui a recréé le pod, qui l'a placé, qui a remonté le volume ?
3. Comparez avec votre pari : quel composant a été interrompu, et pendant combien de temps ?

</div>

<div class="admonition tip" markdown>
<p class="admonition-title"><strong>Défi facultatif (3 minutes) : le pic de candidatures</strong></p>

Lundi matin, tout le monde se connecte : passez le frontend à **8 réplicas**. Combien sont réellement créés ? Trouvez l'événement qui l'explique, puis revenez à 2 réplicas.

</div>

---

## Exercice 4 : Sauvegarder la production chaque nuit

<div class="admonition abstract" markdown>
<p class="admonition-title"><strong>Ce que vous allez prouver</strong></p>

Vous savez planifier une tâche d'exploitation et la faire cohabiter avec les quotas.

</div>

### Étape 1 : Compléter et appliquer la sauvegarde

Complétez `projet/04-sauvegarde.yaml` (6 trous). Cahier des charges : tous les jours à **2 h**, **jamais deux sauvegardes en même temps**, connexion au Service `postgres`.

**Votre poste**

```bash
kubectl apply -f projet/04-sauvegarde.yaml
```

<details class="tip" markdown>
<summary><strong>Indice : les valeurs autorisées</strong></summary>

* Planification : Atelier 03, exercice 5 ; cinq champs, dont trois `*`.
* Laissez Kubernetes vous répondre : mettez une valeur au hasard dans `concurrencyPolicy`, appliquez, et lisez les `supported values`. Même astuce pour `restartPolicy`.

</details>

### Étape 2 : Ne pas attendre 2 h du matin

Déclenchez tout de suite un Job `sauvegarde-test` à partir du CronJob, puis lisez son journal (il doit se terminer par `Sauvegarde OK`).

<details class="tip" markdown>
<summary><strong>Indice : la commande à trous</strong></summary>

```bash
kubectl create ____ sauvegarde-test -n campus-prod --from=____/campus-sauvegarde
kubectl logs ____/sauvegarde-test -n campus-prod
```

Pour recommencer, supprimez d'abord le Job : `kubectl delete job sauvegarde-test -n campus-prod`.

</details>

### Étape 3 : Décrocher le score complet

Sans numéro, le script contrôle les quatre exercices : visez **19 / 19**.

**Windows (PowerShell)**

```powershell
powershell -ExecutionPolicy Bypass -File verifier-projet.ps1
```

**Linux / macOS**

```bash
bash verifier-projet.sh
```

<div class="admonition question" markdown>
<p class="admonition-title"><strong>À vous de répondre</strong></p>

1. Le CronJob ne déclare pas de `resources` : qui les a fournies à son pod, et pourquoi le quota l'aurait-il refusé sinon ?
2. Dans `kubectl describe resourcequota prod-quota -n campus-prod`, combien de pods sont comptés maintenant que le Job est terminé ? Pourquoi pas un de plus ?
3. Le fichier `/tmp/campus.sql` existe-t-il encore ? Quel objet faudrait-il ajouter pour le conserver ? (Atelier 05, exercice 6)

</div>

---

## Pour aller plus loin : livrer la production avec Helm

Vous avez fini en avance ? Dans un namespace neuf, `campus-prod-helm`, installez le chart de l'Atelier 08 avec un fichier `values-prod.yaml` qui fixe `environment: production`, 2 réplicas et le NodePort `30091`. Quels éléments du cahier des charges le chart ne couvre-t-il pas (PVC, quotas, sauvegarde) ? Comment les y ajouteriez-vous ?

---

## Critères de Validation (Checklist)

- [ ] Le script d'auto-évaluation affiche **19 / 19**.
- [ ] Le portail répond sur `http://<IP publique d'un nœud>:30089` et accepte une candidature.
- [ ] Le crash-test de la base a été réalisé sans perte de données.
- [ ] Le binôme a présenté son crash-test et **une erreur rencontrée, avec la commande qui l'a révélée**.

---

## Clôture de la formation : libérer les ressources AWS

À la fin de la formation, supprimez toute l'infrastructure pour ne laisser aucun coût sur votre compte AWS. Depuis **votre poste**, dans cet ordre (Learner Lab démarré) :

**Votre poste**

```bash
ssh bootstrap cluster-destroy -y
```

**Windows (PowerShell)**

```powershell
& ([scriptblock]::Create((irm https://raw.githubusercontent.com/Rym28/Formation-Kubernetes---Doussou/main/labs/01-Installation-Cluster/scripts/launch-bootstrap.ps1))) -Destroy
```

**Linux / macOS**

```bash
curl -fsSL https://raw.githubusercontent.com/Rym28/Formation-Kubernetes---Doussou/main/labs/01-Installation-Cluster/scripts/launch-bootstrap.sh | bash -s -- --destroy
```

**AWS CloudShell** ([Atelier 01bis](../01bis-Installation-Cluster-CloudShell/README.md))

```bash
ssh bootstrap cluster-destroy -y
( eval "$(aws configure export-credentials --format env)" && \
  printf '[default]\naws_access_key_id = %s\naws_secret_access_key = %s\naws_session_token = %s\n' \
  "$AWS_ACCESS_KEY_ID" "$AWS_SECRET_ACCESS_KEY" "$AWS_SESSION_TOKEN" > ~/.bootstrap-credentials ) && \
curl -fsSL https://raw.githubusercontent.com/Rym28/Formation-Kubernetes---Doussou/main/labs/01-Installation-Cluster/scripts/launch-bootstrap.sh | AWS_SHARED_CREDENTIALS_FILE=~/.bootstrap-credentials bash -s -- --destroy
```

La première commande supprime les 3 nœuds du cluster (Terraform), leur Elastic IP et leur groupe de sécurité. La seconde résilie `bootstrap` et supprime son adresse IP fixe et `bootstrap-sg`. Ne les inversez pas : l'état Terraform du cluster est sur le disque de `bootstrap` (Atelier 01, exercice 2, étape 8).
