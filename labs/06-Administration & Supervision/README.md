# Atelier 06 : Exploitation, Observabilité & Reverse Debugging

### Objectifs Pédagogiques :
* Lire les logs d'une application (`kubectl logs` en direct, multi-pods, conteneur précédent) et la chronologie des événements du cluster.
* Exécuter une commande dans un conteneur avec `kubectl exec` pour vérifier la configuration qu'il a reçue.
* Appliquer une méthode de dépannage, du général au détail, sur 2 incidents classiques : `CrashLoopBackOff` et `OOMKilled`.
* Détecter une panne du système d'un nœud avec **Node Problem Detector** et retirer ce nœud du service (`kubectl cordon`).
* Mesurer la consommation avec **Metrics Server** (`kubectl top`), collecter les métriques avec **Prometheus** et les consulter dans **Grafana**.
* (Optionnel) Superviser l'application avec ses propres métriques (PromQL) et construire un tableau de bord **Grafana**.

<div class="admonition info" markdown>
<p class="admonition-title"><strong>Compatibilité OS</strong></p>

Les commandes de cet atelier sont **rigoureusement identiques** sous **Windows (PowerShell)**, **Linux (Ubuntu)** et **macOS (Terminal)** : les manifests sont fournis en fichiers dans `manifests/`, `npd/` et `monitoring/`. Quand une commande diffère, les deux variantes sont fournies.

</div>

<div class="admonition note" markdown>
<p class="admonition-title"><strong>Environnement : le cluster 3 nœuds (1 control plane + 2 workers) de l'Atelier 01</strong></p>

Node Problem Detector surveille les **workers**, et l'étape 3 de l'exercice 3 en retire un du service : réalisez ce lab sur ce cluster, piloté au choix :

* **Option A (Recommandée - Confort DevOps Local) :** depuis votre machine locale, avec votre `kubectl` et votre `kubeconfig`. Dans **chaque nouveau terminal**, placé à la racine du dépôt, pointez d'abord `kubectl` vers le fichier `kubeconfig.yaml` récupéré à l'étape 6 de l'exercice 2 de l'Atelier 01 :
    * Windows (PowerShell) : `$env:KUBECONFIG = "$PWD\labs\01-Installation-Cluster\terraform\kubeconfig.yaml"`
    * Linux / macOS (Bash) : `export KUBECONFIG=$PWD/labs/01-Installation-Cluster/terraform/kubeconfig.yaml`
    * Vérification : `kubectl get nodes` doit afficher les 3 nœuds à l'état `Ready`.
* **Option B (PC d'entreprise verrouillé) :** en SSH sur `k8s-control` : l'outillage et les manifests sont pré-installés dans `~/labs/`.
* **Option C (SSH bloqué : AWS CloudShell, [Atelier 01bis](../01bis-Installation-Cluster-CloudShell/README.md)) :** dans CloudShell, ouvrez le terminal `ssh bootstrap`, puis placez-vous à la racine du dépôt avec `cd ~/formation`. `kubectl` y pointe déjà sur le cluster (aucun `KUBECONFIG` à définir) et les chemins `labs/…` de l'énoncé fonctionnent tels quels. Prenez les blocs **Linux / macOS**, modifiez les fichiers avec `nano` et ouvrez les applications par leur NodePort (`http://<IP publique d'un nœud>:<port>`).

🛟 **Secours : Minikube sur votre poste** (session AWS indisponible), piloté forcément depuis votre poste comme en Option A. Remplacez `k8s-worker-1` par `minikube`, y compris dans `manifests/inject-kernel-err.yaml`. Pour ouvrir Grafana (étape 3 de l'exercice 4), utilisez `minikube service grafana -n monitoring --url`.

</div>

<div class="admonition note" markdown>
<p class="admonition-title"><strong>Namespace de travail : <code>campus-dev</code></strong></p>

Ce lab est **indépendant des autres** : son étape 0 crée `campus-dev` s'il n'existe pas encore, puis y installe ou met à jour tout ce dont il a besoin. Vous pouvez le réaliser sans avoir fait les labs précédents ; pour le recommencer à zéro, relancez `installer.sh` avec l'option `--reset`.

</div>

---

## Contexte Métier
Le Campus Summer Portal est en production. L'administrateur doit trouver la cause d'une panne de pod ou de nœud, puis suivre en continu la consommation et les logs de tout le cluster. Il se pose trois questions ; on commence toujours par `kubectl`, puis on outille : historique des métriques et tableaux de bord.

| Question | Outils de base | Outils de supervision |
| :--- | :--- | :--- |
| **Logs** : que raconte l'application ? | `kubectl logs`, `kubectl exec` | — |
| **État** : le nœud est-il sain ? | `kubectl describe node`, événements | Node Problem Detector |
| **Métriques** : combien consomme-t-elle ? | `kubectl top` (Metrics Server) | Prometheus + Grafana |

<div class="admonition tip" markdown>
<p class="admonition-title"><strong>Mode d'emploi</strong></p>

* Les encadrés rouges **« À vous de répondre »** contiennent les questions. Pour les commandes déjà vues dans les labs précédents, on vous demande la commande au lieu de vous la donner : cherchez avec `kubectl --help`, `kubectl <commande> --help` ou `kubectl explain`.
* Les commandes nouvelles sont données.
* Les encadrés **« Indice »** sont repliés : cliquez dessus seulement si vous bloquez.

</div>

---

## Étape 0 : Préparer l'environnement

**Prérequis :** le cluster de l'Atelier 01 est installé et démarré (`kubectl get nodes` affiche 3 nœuds `Ready`). Rien d'autre : un script installe tout ce dont l'atelier a besoin.

`installer.sh` installe l'application et la pile de supervision (Metrics Server, Prometheus, Grafana et son tableau de bord), attend que tout fonctionne, puis affiche les adresses. Comptez 2 à 5 minutes.

**Options A et C** (votre poste, ou CloudShell) : le script s'exécute sur `bootstrap`.

```bash
ssh bootstrap "git -C ~/formation pull --ff-only && bash ~/formation/labs/06*/installer.sh"
```

**Option B** (sur `k8s-control`) :

```bash
git -C ~/formation pull --ff-only && bash ~/labs/06*/installer.sh
```

Résultat attendu :

```text
==> Atelier 06 prêt en … s

  Portail : http://<IP_PUBLIQUE_CONTROL>:30088
  Grafana : http://<IP_PUBLIQUE_CONTROL>:30300   (admin / admin2026)
            Dashboards > Campus Summer Portal - Métriques
```

Sélectionnez ensuite le namespace là où vous tapez vos commandes `kubectl` (inutile là où le script s'est exécuté), placez-vous dans le dossier du lab, puis passez à l'**exercice 1** :

```bash
kubectl config set-context --current --namespace=campus-dev
```

| Option | Aller dans le dossier du lab (à faire dans chaque nouveau terminal) |
| :--- | :--- |
| A (votre poste, à la racine du dépôt) | `cd "labs/06-Administration & Supervision"` |
| B (`k8s-control`) | `cd ~/"labs/06-Administration & Supervision"` |
| C (`bootstrap`) | `cd ~/formation/"labs/06-Administration & Supervision"` |

Les exercices utilisent des chemins relatifs à ce dossier (`manifests/…`, `npd/…`). Si `kubectl` répond `the path … does not exist`, vous n'y êtes pas.

<details class="tip" markdown>
<summary><strong>Indice : le script échoue ou le lab est à recommencer</strong></summary>

* « Le cluster ne répond pas » : `ssh bootstrap cluster-create` redémarre le cluster ; relancez ensuite le script.
* La mise à jour (`git pull`) échoue et le script ne démarre pas : lancez `ssh bootstrap "cd ~/formation && git status"` pour voir ce qui bloque.
* `No such file or directory` : `~/formation` ne contient pas ce dépôt. `ssh bootstrap "git -C ~/formation remote get-url origin"` doit se terminer par `Formation-Kubernetes---Doussou.git` ; sinon, remplacez `~/formation` par le bon dossier dans la commande.
* Relancer le script est sans danger : il ne refait que ce qui manque.
* Repartir de zéro : ajoutez `--reset` après `installer.sh`. ⚠️ Cette option supprime tout le contenu de `campus-dev`, la pile de supervision de l'atelier et Node Problem Detector.

</details>

<details class="example" markdown>
<summary><strong>Secours Minikube uniquement : installer sans le script</strong></summary>

Depuis la racine du dépôt, sur votre poste (inutile sur le cluster de l'Atelier 01, où `installer.sh` fait tout) :

```bash
kubectl create namespace campus-dev --dry-run=client -o yaml | kubectl apply -f -
kubectl config set-context --current --namespace=campus-dev
kubectl create secret generic campus-db-credentials --from-literal=POSTGRES_DB=campus --from-literal=POSTGRES_USER=campus --from-literal='POSTGRES_PASSWORD=CampusSecret2026!' --dry-run=client -o yaml | kubectl apply -f -
kubectl delete resourcequota,limitrange --all
kubectl apply -f "labs/06-Administration & Supervision/starter/"
kubectl apply -f "labs/06-Administration & Supervision/monitoring/"
kubectl rollout status deployment/campus-backend --timeout=300s
```

Pour repartir de zéro : `kubectl delete namespace campus-dev`, puis `kubectl delete pv pv-postgres`, et relancez ces commandes.

</details>

---

## Exercice 1 : Lire les logs et les événements, entrer dans un conteneur

<div class="admonition abstract" markdown>
<p class="admonition-title"><strong>Ce que vous allez comprendre</strong></p>

Les **logs** sont les messages qu'une application écrit sur sa sortie standard ; Kubernetes les conserve pour chaque conteneur. Les **événements** retracent ce que le cluster a fait : placement d'un pod, téléchargement d'image, redémarrage, erreur. Quand ils ne suffisent pas, `kubectl exec` lance une commande **dans** le conteneur pour vérifier ce qu'il voit.

</div>

### Étape 1 : Lire les logs du backend

La première commande affiche les 20 dernières lignes (`--tail=20`), puis suit les nouvelles en direct (`-f`, *follow*) : quittez avec `Ctrl + C`. La seconde lit les logs de **tous** les pods portant l'étiquette `app=campus-backend` ; `--prefix` indique devant chaque ligne le pod d'où elle vient :

```bash
kubectl logs -f deployment/campus-backend --tail=20
kubectl logs -l app=campus-backend --tail=5 --prefix
```

<div class="admonition question" markdown>
<p class="admonition-title"><strong>À vous de répondre</strong></p>

1. Quelle ligne indique que Spring Boot a fini de démarrer ? En combien de secondes ?
2. Le Deployment a 2 pods : de combien de pods viennent les lignes de la première commande ? Et celles de la seconde ?

</div>

### Étape 2 : Lire la chronologie des événements

Les événements du namespace, triés par date de création :

```bash
kubectl get events --sort-by=.metadata.creationTimestamp
```

<div class="admonition question" markdown>
<p class="admonition-title"><strong>À vous de répondre</strong></p>

1. Quelles raisons (colonne `REASON`) retrouvez-vous pour la création d'un pod, dans l'ordre ?
2. Les logs d'un pod supprimé sont-ils encore lisibles avec `kubectl logs` ? Que faut-il pour les conserver ?

</div>

<details class="tip" markdown>
<summary><strong>Indice : <code>No resources found</code></strong></summary>

Kubernetes ne conserve les événements qu'**une heure** par défaut : si vos pods sont plus anciens, il n'en reste aucun. Recréez les pods de l'API pour en produire (l'application reste disponible), puis relancez la commande :

```bash
kubectl rollout restart deployment/campus-backend
kubectl rollout status deployment/campus-backend --timeout=300s
```

</details>

<details class="tip" markdown>
<summary><strong>Indice : des logs qui meurent avec le pod</strong></summary>

Un pod crée successivement les événements `Scheduled` (placé sur un nœud), `Pulled` (image disponible), `Created` puis `Started` (conteneur lancé).

Les logs d'un pod **meurent avec lui**. En production, on les recopie hors du cluster avec un outil de centralisation des logs.

</details>

### Étape 3 : Vérifier la configuration reçue par le backend

Vous avez utilisé `kubectl exec` à l'Atelier 02. La commande suivante exécute `env | grep SPRING` dans un pod du Deployment `campus-backend` :

```bash
kubectl exec deployment/campus-backend -- sh -c "env | grep SPRING"
```

<div class="admonition question" markdown>
<p class="admonition-title"><strong>À vous de répondre</strong></p>

1. Pourquoi `env | grep SPRING` est-il placé dans `sh -c "…"` ?
2. Quelle URL de base de données l'application a-t-elle reçue ?
3. La variable `SPRING_DATASOURCE_PASSWORD` s'affiche-t-elle en clair ? Qu'en concluez-vous sur les droits `exec` ?

</div>

<details class="tip" markdown>
<summary><strong>Indice : une commande avec un « | » dans le conteneur</strong></summary>

Tout ce qui suit `--` s'exécute dans le conteneur. Le `|` serait interprété par **votre** terminal : `sh -c "…"` le fait exécuter dans le conteneur, comme pour `cat /etc/hosts` à l'Atelier 02. On peut viser le Deployment directement (`deployment/campus-backend`) : `kubectl` choisit l'un de ses pods.

</details>

<div class="admonition warning" markdown>
<p class="admonition-title"><strong><code>exec</code> sert à observer, pas à corriger</strong></p>

Toute modification faite dans le conteneur disparaît au prochain redémarrage du pod : on corrige le manifest, jamais le conteneur en direct. Pour un terminal interactif : `kubectl exec -it deployment/campus-backend -- sh` (quittez avec `exit`).

</div>

---

## Exercice 2 : Dépanner avec méthode

<div class="admonition abstract" markdown>
<p class="admonition-title"><strong>Ce que vous allez comprendre</strong></p>

Face à un incident, on suit toujours le même ordre, du général au détail. Le statut du pod oriente vers le bon outil.

</div>

| Étape | Commande | Ce que vous cherchez |
| :--- | :--- | :--- |
| 1. Voir | `kubectl get pods -o wide` | `STATUS`, `RESTARTS`, `NODE` |
| 2. Comprendre | `kubectl describe pod <pod>` | Les `Events` (placement, image) et le `Last State` du conteneur |
| 3. Lire | `kubectl logs <pod> --previous` | L'erreur écrite par l'application |
| 4. Entrer | `kubectl exec <pod> -- env` | La configuration et le réseau vus du pod |
| 5. Élargir | `kubectl describe node <nœud>`, `kubectl top nodes`, `kubectl top pods` | Le nœud, les ressources |

### Étape 1 : Deux pods qui redémarrent en boucle

Vous lancez deux pods défaillants **en même temps** et les observez ensemble (`Ctrl + C` pour quitter) :

* **Incident A**, `crash-app` : l'image `busybox` exécute un script qui affiche deux messages puis s'arrête avec le code d'erreur 42 ;
* **Incident B**, `oom-victim` (`manifests/oom-victim.yaml`) : un conteneur limité à 50 Mi de mémoire (`limits.memory`) tente d'en allouer 150 Mo.

```bash
kubectl run crash-app --image=busybox:1.36 -- sh -c "echo Demarrage; sleep 3; echo Erreur fatale; exit 42"
kubectl apply -f manifests/oom-victim.yaml
kubectl get pods -w
```

*`-w` (watch) ne suit qu'un type d'objet à la fois, pas deux pods nommés : la commande suit tous les pods du namespace, backend et frontend compris.*

Au bout d'une minute environ, les deux pods affichent `CrashLoopBackOff` : ils redémarrent en boucle, mais pas pour la même raison.

<div class="admonition question" markdown>
<p class="admonition-title"><strong>À vous de répondre</strong></p>

1. Par quels statuts passe chaque pod ? Que fait la colonne `RESTARTS` ?
2. Quelle commande affiche la section `Last State` du conteneur d'un pod ? Pour chacun des deux pods, quels `Reason` et `Exit Code` y lisez-vous ?
3. Que signifie un `Exit Code` différent de 0 ? Qui a tué le processus de `oom-victim` ?
4. Quelle commande affiche le message écrit par le conteneur de `crash-app` **qui a planté** ? Quel est ce message ?
5. Proposez deux corrections possibles pour `oom-victim`.
6. Supprimez les deux pods. Vous retrouverez la trace de `crash-app` dans Grafana à l'exercice 4, après sa suppression (`oom-victim` est tué trop vite pour être toujours mesuré).

</div>

<details class="tip" markdown>
<summary><strong>Indice : <code>logs --previous</code> ne répond pas</strong></summary>

Si la commande répond `unable to retrieve container logs`, le pod est dans le court état `Error`, entre deux redémarrages : relancez-la quand il affiche `CrashLoopBackOff`. Le délai entre deux redémarrages double à chaque échec (10 s, 20 s, 40 s… jusqu'à 5 minutes).

</details>

---

## Exercice 3 : Détecter une panne de nœud

<div class="admonition abstract" markdown>
<p class="admonition-title"><strong>Ce que vous allez comprendre</strong></p>

Le `kubelet` ne surveille que la mémoire, le disque et le nombre de processus du nœud. Un blocage du noyau Linux ne rend pas le nœud `NotReady` : le scheduler continue d'y envoyer des pods. **Node Problem Detector** (NPD) lit les journaux système de chaque nœud et signale ces pannes dans les **conditions** du nœud. NPD détecte ; c'est l'administrateur qui retire le nœud du service.

</div>

### Étape 1 : Déployer Node Problem Detector

NPD tourne en **DaemonSet** : un controller qui place un pod sur chaque nœud.

```bash
kubectl apply -f npd/npd.yaml
kubectl rollout status daemonset/node-problem-detector -n kube-system
# Les pods NPD et leur nœud
kubectl get pods -n kube-system -l app=node-problem-detector -o custom-columns=POD:.metadata.name,NOEUD:.spec.nodeName
# Les taints de chaque nœud
kubectl get nodes -o custom-columns='NOEUD:.metadata.name,TAINTS:.spec.taints[*].key'
```

Affichez ensuite les conditions de `k8s-worker-1` : la section de sa description, puis les conditions seules.

**Linux / macOS**

```bash
kubectl describe node k8s-worker-1 | grep -A 12 "Conditions:"
kubectl get node k8s-worker-1 -o jsonpath='{range .status.conditions[*]}{.type}{"\t"}{.status}{"\n"}{end}'
```

**Windows (PowerShell)**

```powershell
kubectl describe node k8s-worker-1 | Select-String "Conditions:" -Context 0,12
kubectl get node k8s-worker-1 -o custom-columns='CONDITION:.status.conditions[*].type,ETAT:.status.conditions[*].status'
```

<div class="admonition question" markdown>
<p class="admonition-title"><strong>À vous de répondre</strong></p>

1. Combien de pods NPD voyez-vous, et sur quels nœuds ? Pourquoi aucun sur `k8s-control` ?
2. Parmi les conditions de `k8s-worker-1`, lesquelles NPD a-t-il ajoutées, et avec quelle valeur ?

</div>

<details class="tip" markdown>
<summary><strong>Indice : les nouvelles conditions n'apparaissent pas</strong></summary>

NPD publie ses conditions quelques secondes après son démarrage : relancez la commande. Le control plane porte une *taint* (`node-role.kubernetes.io/control-plane`) qui refuse les pods ordinaires.

</details>

### Étape 2 : Simuler une erreur du noyau sur `k8s-worker-1`

<div class="admonition note" markdown>
<p class="admonition-title"><strong>Lire les conditions d'un nœud</strong></p>

| Condition | Qui l'écrit ? | Question posée | Valeur normale |
| :--- | :--- | :--- | :---: |
| `KernelDeadlock` | **NPD** | Le noyau Linux est-il bloqué ? | `False` |
| `ReadonlyFilesystem` | **NPD** | Le disque est-il passé en lecture seule ? | `False` |
| `NetworkUnavailable` | **Calico** (le réseau) | Le réseau des pods est-il indisponible ? | `False` |
| `MemoryPressure` | **kubelet** | Manque-t-on de mémoire ? | `False` |
| `DiskPressure` | **kubelet** | Manque-t-on de place disque ? | `False` |
| `PIDPressure` | **kubelet** | Y a-t-il trop de processus ? | `False` |
| `Ready` | **kubelet** | Le nœud peut-il accueillir des pods ? | **`True`** |

</div>

`manifests/inject-kernel-err.yaml` lance un pod **privilégié** (accès complet au nœud, réservé à cette simulation) qui écrit une fausse erreur dans le journal du noyau. NPD classe cette erreur en `KernelDeadlock`. `kubectl wait` attend que le pod ait terminé son écriture (statut `Succeeded`) avant de lire les événements :

```bash
kubectl apply -f manifests/inject-kernel-err.yaml
kubectl wait --for=jsonpath='{.status.phase}'=Succeeded pod/inject-kernel-err --timeout=60s
kubectl get events -A --field-selector reason=KernelDeadlock
kubectl delete pod inject-kernel-err
```

*Si `get events` ne renvoie rien, attendez quelques secondes et relancez-la : NPD lit le journal du noyau en continu.*

<div class="admonition question" markdown>
<p class="admonition-title"><strong>À vous de répondre</strong></p>

1. Relisez les conditions de `k8s-worker-1` : quelle condition est passée à `True` ?
2. Le nœud est-il toujours `Ready` ? Pourquoi est-ce dangereux pour les prochains pods ?

</div>

### Étape 3 : Retirer le nœud du service

`kubectl cordon` marque un nœud comme non planifiable, sans toucher aux pods qui y tournent ; `kubectl uncordon` le remet en service :

```bash
kubectl cordon k8s-worker-1
kubectl get nodes
kubectl uncordon k8s-worker-1
```

<div class="admonition question" markdown>
<p class="admonition-title"><strong>À vous de répondre</strong></p>

1. Quel statut affiche `k8s-worker-1` après `cordon` ? Les pods qui y tournaient déjà ont-ils été déplacés ?

</div>

<div class="admonition info" markdown>
<p class="admonition-title"><strong><code>cordon</code> ou <code>drain</code> ?</strong></p>

`cordon` bloque l'arrivée de nouveaux pods. `kubectl drain k8s-worker-1 --ignore-daemonsets` fait un `cordon`, puis déplace les pods du nœud vers les autres nœuds : c'est la commande d'une maintenance. Nous ne la lançons pas ici pour ne pas déplacer la base de données, dont le volume est sur le disque du nœud (Atelier 05).

</div>

---

## Exercice 4 : Mesurer la consommation avec Prometheus et Grafana

<div class="admonition abstract" markdown>
<p class="admonition-title"><strong>Ce que vous allez comprendre</strong></p>

Pour suivre un cluster en continu, il faut collecter régulièrement les **métriques** (mémoire, CPU…) de tous les conteneurs, les conserver, et pouvoir les consulter après coup. C'est le rôle d'une pile de supervision.

</div>

| | Collecte | Stockage dans le temps | Consultation |
| :--- | :--- | :--- | :--- |
| **Métriques** | **Metrics Server** : consommation actuelle, affichée par `kubectl top` (pas installé par défaut avec kubeadm) | **Prometheus** | **Grafana** |

### Étape 1 : Vérifier la pile de supervision

La pile a été lancée à l'étape 0 : elle tourne depuis le début du lab. Tous les outils sont placés dans le namespace `monitoring`, sauf Metrics Server, qui rejoint les composants système dans `kube-system` :

```bash
kubectl get pods -n monitoring -o wide
kubectl get pods -n kube-system -l k8s-app=metrics-server
```

<div class="admonition question" markdown>
<p class="admonition-title"><strong>À vous de répondre</strong></p>

1. Tous les pods sont-ils `Running` ? Quels outils de la pile reconnaissez-vous ?
2. Pourquoi Metrics Server est-il placé dans `kube-system`, et non dans `monitoring` ?

</div>

<details class="tip" markdown>
<summary><strong>Indice : aucun pod dans <code>monitoring</code></strong></summary>

L'étape 0 n'a pas été terminée : relancez `installer.sh` et attendez que les pods soient `Running` (1 à 2 minutes).

</details>

### Étape 2 : Mesurer la consommation

Metrics Server relève les mesures toutes les 15 à 60 secondes : s'il vient de démarrer, `kubectl top` répond `metrics not available yet`. Attendez une minute et relancez.

```bash
kubectl top nodes
kubectl top pods
```

Affichez ensuite la mémoire demandée (`requests`) et la limite (`limits`) écrites dans les manifests, pour comparer :

```bash
kubectl get pods -o custom-columns='POD:.metadata.name,REQUESTS:.spec.containers[0].resources.requests.memory,LIMITS:.spec.containers[0].resources.limits.memory'
```

<div class="admonition question" markdown>
<p class="admonition-title"><strong>À vous de répondre</strong></p>

1. Dans quelles unités s'affichent le CPU et la mémoire ? Que vaut `250m` ?
2. Quel pod de `campus-dev` consomme le plus de mémoire ?
3. Les valeurs de `kubectl top` sont-elles celles déclarées dans les manifests, ou la consommation réelle ?

</div>

### Étape 3 : Consulter les métriques dans Grafana

Affichez l'adresse du control plane : c'est l'IP à utiliser pour Grafana (Option B : la commande affiche une IP privée ; prenez l'IP publique donnée par `installer.sh`).

```bash
kubectl config view --minify -o jsonpath='{.clusters[0].cluster.server}'
```

Ouvrez **`http://<IP_PUBLIQUE_CONTROL>:30300`** (la même IP, avec le port 30300 ; un NodePort répond sur tous les nœuds) et connectez-vous avec `admin` / `admin2026`. Grafana est déjà relié à Prometheus, et un tableau de bord est chargé.

Ouvrez d'abord le menu **Dashboards** → **Campus Summer Portal - Métriques** : il affiche le CPU et la mémoire de chaque pod de `campus-dev`. Générez un peu d'activité en rechargeant plusieurs fois le portail (`http://<IP_PUBLIQUE_CONTROL>:30088`) et observez les courbes.

Affichez les requêtes enregistrées dans ce tableau de bord (lignes `expr`) :

**Linux / macOS / `bootstrap`**

```bash
kubectl get configmap grafana-dashboards -n monitoring -o yaml | grep '"expr"'
```

**Windows (PowerShell)**

```powershell
kubectl get configmap grafana-dashboards -n monitoring -o yaml | Select-String '"expr"'
```

Écrivez ensuite vous-même une requête. Ouvrez le menu (**1**), puis **Explore** (**2**) :

![Menu de Grafana : Explore](img/grafana-explore-menu.png)

Dans la page **Explore** :

1. choisissez la source **Prometheus** ;
2. passez en mode **Code** (à droite) ;
3. collez la requête ci-dessous dans le champ ;
4. cliquez sur **Run query** (ou `Maj + Entrée`).

```promql
sum(container_memory_working_set_bytes{namespace="campus-dev", container!=""}) by (pod)
```

![Page Explore : source Prometheus, mode Code, champ de la requête, bouton Run query](img/grafana-explore-requete.png)

Cette requête additionne la mémoire utilisée par les conteneurs de `campus-dev`, pod par pod. Le graphique s'affiche sous la requête, une courbe par pod.

**La même requête dans le terminal.** La fonction `promq` envoie une requête à Prometheus et affiche la valeur actuelle. Elle s'écrit en Bash : sous Windows, ouvrez d'abord `ssh bootstrap`. Définissez-la une fois par terminal :

```bash
promq() { kubectl exec -n monitoring deployment/prometheus -- promtool query instant http://localhost:9090 "$1"; }
```

Affichez la mémoire par pod :

```bash
promq 'sum(container_memory_working_set_bytes{namespace="campus-dev", container!=""}) by (pod)'
```

Comptez les courbes :

```bash
promq 'count(sum(container_memory_working_set_bytes{namespace="campus-dev", container!=""}) by (pod))'
```

Comparez avec Metrics Server :

```bash
kubectl top pods -n campus-dev
```

<div class="admonition question" markdown>
<p class="admonition-title"><strong>À vous de répondre</strong></p>

1. Combien de courbes affiche la requête Prometheus ? Retrouvez-vous l'ordre de grandeur de `kubectl top pods` ?
2. Contrairement à `kubectl top`, que permet Prometheus en plus ? Élargissez la période affichée (en haut à droite) pour répondre.
3. Dans le tableau de bord, ouvrez le menu du panneau mémoire (**⋮** → **Edit**) : quelle requête utilise-t-il ? La reconnaissez-vous ? Quittez sans enregistrer.

</div>

<details class="tip" markdown>
<summary><strong>Indice : Grafana ne s'affiche pas</strong></summary>

* Utilisez l'IP **publique** du control plane : c'est une Elastic IP, fixe d'une session AWS à l'autre. Celles des workers changent à chaque redémarrage, et `terraform output` peut alors afficher d'anciennes valeurs.
* Si le port 30300 est filtré par votre réseau d'entreprise (Option A) : `kubectl port-forward svc/grafana 3000:3000 -n monitoring`, puis `http://localhost:3000`. Sans `kubectl` sur le poste : `ssh -L 3000:<IP_PUBLIQUE_CONTROL>:30300 bootstrap`, puis la même adresse. En Option C, faites passer Grafana par le port 80 de `bootstrap` (`-n monitoring svc/grafana 80:3000`) : étape 3 de l'exercice 3 de l'[Atelier 01bis](../01bis-Installation-Cluster-CloudShell/README.md).

</details>

---

## Exercice 5 (optionnel) : Superviser l'application elle-même

<div class="admonition abstract" markdown>
<p class="admonition-title"><strong>Ce que vous allez comprendre</strong></p>

La mémoire et le CPU ne disent pas si l'application rend service. L'API du Campus publie ses propres métriques sur `/actuator/prometheus` : requêtes reçues, temps de réponse, candidatures. Prometheus fonctionne en **pull** : il vient lire chaque **cible** (*target*) toutes les 15 secondes. Les **annotations** d'un pod lui indiquent quoi lire.

</div>

<div class="admonition note" markdown>
<p class="admonition-title"><strong>Exercice optionnel</strong></p>

À faire si vous avez terminé les exercices 1 à 4. Les autres ateliers n'en dépendent pas.

Les commandes `promq` utilisent la fonction définie à l'étape 3 de l'exercice 4, sous Bash (Windows : `ssh bootstrap`). Dans un nouveau terminal, redéfinissez-la :

```bash
promq() { kubectl exec -n monitoring deployment/prometheus -- promtool query instant http://localhost:9090 "$1"; }
```

Pour exécuter la même requête dans Grafana, collez dans **Explore** le texte placé **entre les apostrophes**.

</div>

### Étape 1 : Lister les cibles de Prometheus

Dans Grafana, menu **Explore**, source **Prometheus**, mode **Code** : écrivez la requête (**1**), cliquez sur **Run query** (**2**), puis lisez le résultat sous le graphique, en **Table** ou en **Raw** (**3**) :

```promql
up
```

![Explore : requête up, bouton Run query, choix Table ou Raw](img/grafana-explore-up.png)

`up` vaut `1` quand la dernière lecture d'une cible a réussi, `0` sinon. La même requête dans le terminal :

```bash
promq 'up'
```

Comptez les cibles qui correspondent aux nœuds :

```bash
promq 'count(up{job="kubernetes-nodes-cadvisor"})'
```

Cherchez l'API parmi les cibles :

```bash
promq 'up{app="campus-backend"}'
```

<div class="admonition question" markdown>
<p class="admonition-title"><strong>À vous de répondre</strong></p>

1. Combien de cibles porte le `job` `kubernetes-nodes-cadvisor` ? Pourquoi ce nombre ?
2. L'API `campus-backend` fait-elle partie des cibles ?

</div>

### Étape 2 : Déclarer l'API comme cible

Regardez ce que publie l'API :

```bash
kubectl get --raw /api/v1/namespaces/campus-dev/services/campus-backend:8080/proxy/actuator/prometheus
```

Lisez les annotations à lui ajouter :

```bash
cat manifests/backend-metriques.yaml
```

Ajoutez-les au Deployment, puis attendez la fin de la mise à jour :

```bash
kubectl patch deployment campus-backend --patch-file manifests/backend-metriques.yaml
kubectl rollout status deployment/campus-backend --timeout=300s
```

Vérifiez les annotations sur les pods :

**Linux / macOS / `bootstrap`**

```bash
kubectl describe pod -l app=campus-backend | grep prometheus.io
```

**Windows (PowerShell)**

```powershell
kubectl describe pod -l app=campus-backend | Select-String prometheus.io
```

Regardez les ReplicaSets de l'API :

```bash
kubectl get replicasets -l app=campus-backend
```

Attendez 30 secondes, puis cherchez de nouveau l'API parmi les cibles :

```bash
promq 'up{app="campus-backend"}'
```

<div class="admonition question" markdown>
<p class="admonition-title"><strong>À vous de répondre</strong></p>

1. Quelles sont les trois annotations ajoutées, et à quoi sert chacune ?
2. Pourquoi les pods ont-ils été recréés ?
3. Combien de cibles `campus-backend` voyez-vous maintenant, et avec quelle valeur ?

</div>

<details class="tip" markdown>
<summary><strong>Indice : la cible n'apparaît pas, ou vaut 0</strong></summary>

Prometheus lit les cibles toutes les 15 secondes : attendez une demi-minute après la fin du `rollout`, puis relancez la requête.

</details>

### Étape 3 : Interroger les métriques techniques et métier

Lancez un pod qui appelle l'API en continu, laissez-le tourner jusqu'à la fin de l'exercice et attendez une minute :

```bash
kubectl run charge --image=busybox:1.36 --restart=Never -- sh -c "while true; do wget -q -O /dev/null http://campus-backend:8080/api/dashboard; sleep 0.2; done"
```

**Le compteur brut.** Nombre de requêtes reçues depuis le démarrage de chaque pod. Relancez la commande plusieurs fois :

```bash
promq 'http_server_requests_seconds_count{app="campus-backend",uri="/api/dashboard"}'
```

**Les requêtes par seconde**, par adresse :

```bash
promq 'sum(rate(http_server_requests_seconds_count{app="campus-backend"}[1m])) by (uri)'
```

Dans Grafana (**Explore**), la même requête donne une courbe par adresse :

![Explore : requêtes par seconde, par adresse](img/grafana-explore-requetes-seconde.png)

**Les requêtes par seconde**, par pod :

```bash
promq 'sum(rate(http_server_requests_seconds_count{app="campus-backend"}[1m])) by (pod)'
```

**Le temps de réponse moyen**, en secondes :

```bash
promq 'sum(rate(http_server_requests_seconds_sum{app="campus-backend",uri="/api/dashboard"}[1m])) / sum(rate(http_server_requests_seconds_count{app="campus-backend",uri="/api/dashboard"}[1m]))'
```

**Les connexions ouvertes vers PostgreSQL** :

```bash
promq 'sum(hikaricp_connections{app="campus-backend"}) by (pod)'
```

**Les candidatures en attente**, de deux façons :

```bash
promq 'sum(campus_pending_applications)'
promq 'max(campus_pending_applications)'
```

Déposez une candidature depuis le portail, ou avec cette commande :

```bash
kubectl exec charge -- wget -qO- --header 'Content-Type: application/json' --post-data '{"studentName":"Stagiaire","studentEmail":"stagiaire@example.org","track":"Dev","notes":"test","offerId":1}' http://campus-backend:8080/api/applications
```

Attendez 20 secondes, puis relisez les candidatures en attente et le total des candidatures déposées :

```bash
promq 'max(campus_pending_applications)'
promq 'sum(campus_applications_submitted_total)'
```

**La mémoire de chaque pod de l'API**, en pourcentage de sa limite :

```bash
promq '100 * sum(container_memory_working_set_bytes{namespace="campus-dev", pod=~"campus-backend.*", container="campus-backend"}) by (pod) / sum(container_spec_memory_limit_bytes{namespace="campus-dev", pod=~"campus-backend.*", container="campus-backend"}) by (pod)'
```

<div class="admonition question" markdown>
<p class="admonition-title"><strong>À vous de répondre</strong></p>

1. Que calcule `rate(…[1m])` sur un compteur qui ne fait qu'augmenter ?
2. Les requêtes du pod `charge` sont-elles réparties entre les deux pods de l'API ?
3. Pourquoi `sum` et `max` ne donnent-ils pas le même résultat pour `campus_pending_applications` ? Lequel est juste ?
4. Quelles métriques changent quand une candidature est déposée ?
5. Quel pourcentage de sa limite mémoire utilise chaque pod de l'API ? Que se passerait-il à 100 % (exercice 2) ?

</div>

### Étape 4 : Construire votre tableau de bord

Dans Grafana, menu **Dashboards** : cliquez sur **New** (**1**), puis **New dashboard** (**2**).

![Dashboards : New, New dashboard](img/grafana-nouveau-tableau.png)

Cliquez sur **Add visualization**, puis choisissez la source **Prometheus**.

![Bouton Add visualization](img/grafana-ajouter-panneau.png)

Pour chaque panneau du tableau ci-dessous :

1. passez la requête en mode **Code** et collez-la, puis cliquez sur **Run queries** ;
2. choisissez la visualisation ;
3. écrivez le titre ; pour l'unité, cherchez `unit` dans **Search options** ;
4. cliquez sur **Apply**. Ajoutez le panneau suivant avec **Add** → **Visualization**.

![Éditeur de panneau : mode Code, visualisation, titre, Apply](img/grafana-editer-panneau.png)

| Panneau | Visualisation | Unité |
| :--- | :--- | :--- |
| Pods de l'API disponibles | Stat | — |
| Requêtes par seconde | Time series | `requests/sec (rps)` |
| Mémoire de l'API | Gauge | `Percent (0-100)` |
| Candidatures en attente | Stat | — |

Pods de l'API disponibles :

```promql
sum(up{app="campus-backend"})
```

Requêtes par seconde :

```promql
sum(rate(http_server_requests_seconds_count{app="campus-backend"}[1m])) by (uri)
```

Mémoire de l'API (dans **Options**, sous la requête, choisissez **Type** : **Instant**, pour n'afficher que les pods actuels) :

```promql
100 * sum(container_memory_working_set_bytes{namespace="campus-dev", pod=~"campus-backend.*", container="campus-backend"}) by (pod) / sum(container_spec_memory_limit_bytes{namespace="campus-dev", pod=~"campus-backend.*", container="campus-backend"}) by (pod)
```

Candidatures en attente :

```promql
max(campus_pending_applications)
```

Sur le panneau **Pods de l'API disponibles** (menu **⋮** → **Edit**), cherchez `threshold` (**1**). Ajoutez un seuil si besoin (**2**), mettez **Base** en rouge et `2` en vert (**3**), puis **Apply** (**4**).

![Réglage des seuils](img/grafana-seuils.png)

Choisissez la période **Last 5 minutes** et enregistrez le tableau (icône disquette) sous le nom `Campus - <votre prénom>`. Résultat attendu :

![Tableau de bord attendu : 4 panneaux](img/grafana-tableau-campus.png)

Testez-le. Réduisez l'API à un seul pod, attendez 30 secondes et actualisez Grafana :

```bash
kubectl scale deployment campus-backend --replicas=1
```

Comparez avec le terminal :

```bash
promq 'sum(up{app="campus-backend"})'
```

Vérifiez si l'API répond encore :

```bash
kubectl exec charge -- wget -qO- http://campus-backend:8080/actuator/health
```

Revenez à deux pods :

```bash
kubectl scale deployment campus-backend --replicas=2
kubectl rollout status deployment/campus-backend --timeout=300s
```

Affichez enfin les volumes utilisés par Grafana :

```bash
kubectl describe deployment grafana -n monitoring
```

<div class="admonition question" markdown>
<p class="admonition-title"><strong>À vous de répondre</strong></p>

1. De quelle couleur est le panneau avec un seul pod ? L'application fonctionne-t-elle encore ?
2. Dans la section `Volumes`, `storage` est un `EmptyDir` : que devient votre tableau si le pod `grafana` est recréé ? Comment celui du Campus, lui, revient-il toujours ?

</div>

<details class="tip" markdown>
<summary><strong>Indice : un tableau qui survit au pod</strong></summary>

Regardez `monitoring/06-grafana-dashboard.yaml` et les volumes de `monitoring/05-grafana.yaml`. Votre tableau s'exporte en JSON avec **Share** → **Export**.

</details>

Arrêtez la charge :

```bash
kubectl delete pod charge --grace-period=1
```

---

## Critères de Validation (Checklist)

- [ ] Vous savez lire les logs d'un pod en direct, ceux de tous les pods d'une étiquette (`--prefix`) et ceux du conteneur précédent (`--previous`).
- [ ] Vous avez vérifié avec `kubectl exec` la configuration reçue par le backend (`env`).
- [ ] Vous avez diagnostiqué `CrashLoopBackOff` (`Exit Code`) et `OOMKilled` (`Reason`), en suivant la méthode get → describe → logs → exec → nœud.
- [ ] Vous avez déployé Node Problem Detector, constaté la condition `KernelDeadlock=True` et retiré le nœud du service avec `kubectl cordon`, puis l'avez remis en service.
- [ ] `kubectl top nodes` et `kubectl top pods` affichent la consommation (Metrics Server).
- [ ] Vous avez retrouvé dans Grafana la mémoire des pods de `campus-dev` (Prometheus), dans le tableau de bord et avec votre requête.
- [ ] (Optionnel) L'API `campus-backend` est une cible de Prometheus (`up{app="campus-backend"}` vaut 1 pour 2 pods) et vous avez interrogé ses métriques métier.
- [ ] (Optionnel) Votre tableau de bord Grafana a 4 panneaux et passe au rouge avec un seul pod.
