# Atelier 10 : Kustomize — Une base, trois environnements (bonus)

### Objectifs Pédagogiques :
* **Expliquer** l'organisation des manifests en une base commune et un overlay par environnement.
* **Prévoir** le résultat des patches d'un Deployment, d'un Service et d'un ConfigMap, puis **créer** un environnement sans copier la base.
* **Générer**, **déployer** et **supprimer** chaque environnement avec `kubectl kustomize`, `kubectl apply -k` et `kubectl delete -k`.

<div class="admonition info" markdown>
<p class="admonition-title"><strong>Atelier bonus, environ 45 minutes</strong></p>

Kustomize ne figure pas au programme officiel : cet atelier est **facultatif** et prolonge le module 3 (configuration des applications). Réalisez-le **avant** la clôture de la formation décrite à la fin de l'[Atelier 09](09-projet-recapitulatif.md), qui supprime le cluster.

</div>

<div class="admonition info" markdown>
<p class="admonition-title"><strong>Compatibilité OS</strong></p>

Kustomize est intégré à `kubectl` : **rien à installer**. Les commandes `kubectl` sont identiques sous Windows (PowerShell), Linux et macOS.

</div>

<div class="admonition note" markdown>
<p class="admonition-title"><strong>Environnement : le cluster 3 nœuds de l'Atelier 01, piloté depuis votre poste</strong></p>

Dans chaque nouveau terminal, placé à la racine du dépôt :

* Windows (PowerShell) : `$env:KUBECONFIG = "$PWD\labs\01-Installation-Cluster\terraform\kubeconfig.yaml"`
* Linux / macOS (Bash) : `export KUBECONFIG=$PWD/labs/01-Installation-Cluster/terraform/kubeconfig.yaml`

**SSH bloqué ? AWS CloudShell ([Atelier 01bis](01bis-cluster-cloudshell.md)) :** ouvrez le terminal `ssh bootstrap`, puis `cd ~/formation`. Ne définissez pas `KUBECONFIG` et prenez les blocs **Linux / macOS**.

🛟 **Secours : Minikube.** Tout fonctionne à l'identique ; ouvrez une page avec `minikube service nginx-service -n dev --url`.

</div>

<div class="admonition note" markdown>
<p class="admonition-title"><strong>Namespaces de travail : <code>dev</code>, <code>staging</code> et <code>prod</code></strong></p>

Cet atelier utilise trois namespaces dédiés, supprimés à la fin. `campus-dev` et `campus-prod` ne sont pas modifiés.

</div>

---

## Contexte Métier

Avant d'ouvrir les candidatures, l'équipe du Campus Summer Portal veut une **page d'accueil Nginx** dans trois environnements : développement, recette (staging) et production. Le message, le nombre de réplicas et le port changent ; le reste est identique. Copier les manifests trois fois multiplierait les oublis : **Kustomize** garde une base unique et n'écrit que les différences.

| Environnement | Réplicas | NodePort | Message |
| :--- | ---: | ---: | :--- |
| `dev` | 2 | 30101 | Hello from dev! |
| `staging` | 3 | 30102 | Hello from Staging! |
| `prod` | 4 | 30103 | Hello from Prod! |

```mermaid
flowchart LR
    B["base<br/>Deployment, Service, ConfigMap"] --> D["overlays/dev"] --> ND["namespace dev"]
    B --> S["overlays/staging"] --> NS["namespace staging"]
    B --> P["overlays/prod"] --> NP["namespace prod"]
```

---

## Exercice 1 : Découvrir la base commune

<div class="admonition abstract" markdown>
<p class="admonition-title"><strong>Ce que vous allez comprendre</strong></p>

Une base contient des manifests ordinaires, sans rien de propre à un environnement ; `kustomization.yaml` en dresse la liste.

</div>

### Étape 1 : Préparer votre copie de travail

Depuis la racine du dépôt :

**Windows (PowerShell)**

```powershell
cd labs/10-Kustomize
mkdir projet
cp -r base, overlays projet/
cd projet
```

**Linux / macOS**

```bash
cd labs/10-Kustomize
mkdir projet
cp -r base overlays projet/
cd projet
```

Les dossiers [`base`](https://github.com/Rym28/Formation-Kubernetes---Doussou/tree/main/labs/10-Kustomize/base) et [`overlays`](https://github.com/Rym28/Formation-Kubernetes---Doussou/tree/main/labs/10-Kustomize/overlays) sont **fournis** : vous travaillez sur votre copie. Toutes les commandes suivantes partent de `projet/`. Créez ensuite **vous-mêmes** les trois namespaces `dev`, `staging` et `prod`. Voici la structure du projet :

```text
projet/
├── base/
│   ├── configmap.yaml
│   ├── deployment.yaml
│   ├── kustomization.yaml
│   └── service.yaml
└── overlays/
    ├── dev/
    │   ├── configmap-patch.yaml
    │   ├── deployment-patch.yaml
    │   ├── kustomization.yaml
    │   └── service-patch.yaml
    ├── staging/     (mêmes fichiers)
    └── prod/        (mêmes fichiers)
```

### Étape 2 : Lire les manifests

Ouvrez les quatre fichiers de `projet/base/` :

| Fichier | Contenu |
| :--- | :--- |
| `deployment.yaml` | `nginx-deployment` : 1 réplica, conteneur `nginx` sur le port 80 |
| `service.yaml` | `nginx-service` : port 80 vers le port 80 des pods |
| `configmap.yaml` | `index-html-configmap` : la page d'accueil par défaut |
| `kustomization.yaml` | La liste des trois fichiers à assembler |

<div class="admonition question" markdown>
<p class="admonition-title"><strong>À vous de répondre</strong></p>

1. Quel label relie le Service aux pods, et dans quels fichiers est-il écrit ?
2. Le ConfigMap est-il déjà utilisé par le Deployment ?
3. Pourquoi la base ne déclare-t-elle aucun namespace ?

</div>

### Étape 3 : Assembler la base

**Votre poste**

```bash
kubectl kustomize base
```

<div class="admonition question" markdown>
<p class="admonition-title"><strong>À vous de répondre</strong></p>

1. `kubectl kustomize base` a-t-il créé quelque chose dans le cluster ? Quelle commande le prouve ?
2. Quels objets la base décrit-elle ?

</div>

---

## Exercice 2 : Déployer l'environnement de développement

<div class="admonition abstract" markdown>
<p class="admonition-title"><strong>Ce que vous allez comprendre</strong></p>

Un patch ne contient que ce qui change. Kustomize le **fusionne** avec la base : le reste est conservé.

</div>

### Étape 1 : Lire l'overlay

Ouvrez les quatre fichiers de `overlays/dev/` :

| Fichier | Ce qu'il change |
| :--- | :--- |
| `kustomization.yaml` | Part de `../../base`, fixe le namespace et liste les patches |
| `deployment-patch.yaml` | 2 réplicas ; monte la page du ConfigMap dans `/usr/share/nginx/html/` |
| `service-patch.yaml` | Service `NodePort` sur 30101, port nommé `dev` |
| `configmap-patch.yaml` | Le titre de la page |

<div class="admonition question" markdown>
<p class="admonition-title"><strong>Pariez avant de générer</strong></p>

1. Après fusion avec la base, quels seront le nombre de réplicas, l'image et le type du Service ?

</div>

### Étape 2 : Générer et comparer

**Votre poste**

```bash
kubectl kustomize overlays/dev
kubectl apply --dry-run=server -k overlays/dev
```

<div class="admonition question" markdown>
<p class="admonition-title"><strong>À vous de répondre</strong></p>

1. Le patch ne cite ni l'image, ni les `resources`, ni le `targetPort` : sont-ils dans le résultat ? Pourquoi ?
2. Qui a ajouté `namespace: dev` à chaque objet ?
3. Kustomize a retrouvé le conteneur à compléter grâce à un champ du patch. Lequel ?

</div>

### Étape 3 : Déployer et vérifier

**Votre poste**

```bash
kubectl apply -k overlays/dev
kubectl rollout status deployment/nginx-deployment -n dev --timeout=120s
kubectl get all,configmap -n dev
```

Ouvrez `http://<IP publique d'un nœud>:30101` : la page affiche **Hello from dev!**

<details class="tip" markdown>
<summary><strong>Indice : la page ne s'affiche pas</strong></summary>

Testez depuis le cluster, sans passer par le NodePort :

```bash
kubectl exec deploy/nginx-deployment -n dev -- wget -qO- http://nginx-service
```

Réponse correcte ? Le problème vient de l'adresse ou du NodePort. `Welcome to nginx!` ? Le patch du ConfigMap ou le volume est en cause.

</details>

---

## Exercice 3 : Déployer la recette et la production

<div class="admonition abstract" markdown>
<p class="admonition-title"><strong>Ce que vous allez comprendre</strong></p>

Deux environnements ne diffèrent que par quelques valeurs ; en ajouter un ne touche pas à la base.

</div>

### Étape 1 : Comparer les overlays

Comparez `overlays/dev/` et `overlays/prod/`, fichier par fichier :

**Votre poste**

```bash
git diff --no-index overlays/dev overlays/prod
```

<div class="admonition question" markdown>
<p class="admonition-title"><strong>À vous de répondre</strong></p>

1. Hors commentaires, quelles valeurs changent d'un environnement à l'autre ?

</div>

### Étape 2 : Générer, déployer, vérifier

Générez la configuration de chaque environnement, déployez-la, puis vérifiez les réplicas et les deux pages.

<details class="tip" markdown>
<summary><strong>Indice : tout voir en une commande</strong></summary>

```bash
kubectl get deployment,service -A -l app=nginx
kubectl get deployment nginx-deployment -n ____
```

La première ligne n'affiche pas les Services : pourquoi ? (regardez leurs labels)

</details>

<div class="admonition question" markdown>
<p class="admonition-title"><strong>À vous de répondre</strong></p>

1. Combien de pods Nginx tournent au total ?
2. Passez l'image de la base à `nginx:1.28-alpine`. Combien de fichiers avez-vous modifiés pour les trois environnements ? Réappliquez l'overlay `dev` seul : quels environnements changent ?
3. Comparez avec Helm (Atelier 08) : lequel utilise des templates et un historique de releases, lequel garde des manifests ordinaires ?

</div>

<div class="admonition tip" markdown>
<p class="admonition-title"><strong>Défi facultatif (10 minutes) : la préproduction</strong></p>

Créez l'overlay `preprod` en partant de `staging` : namespace `preprod`, 2 réplicas, port nommé `preprod`, NodePort **30104**, titre `Hello from Preprod!`. Déployez-le sans modifier la base, puis supprimez-le avec son namespace.

</div>

---

## Exercice 4 : Nettoyer

<div class="admonition abstract" markdown>
<p class="admonition-title"><strong>Ce que vous allez comprendre</strong></p>

`kubectl delete -k` supprime exactement ce que l'overlay décrit.

</div>

### Étape 1 : Supprimer les environnements

**Votre poste**

```bash
kubectl delete -k overlays/dev
kubectl delete -k overlays/staging
kubectl delete -k overlays/prod
kubectl get all -n dev
kubectl delete namespace dev staging prod
```

Des pods `Terminating` peuvent rester visibles quelques secondes.

<div class="admonition question" markdown>
<p class="admonition-title"><strong>À vous de répondre</strong></p>

1. Après `delete -k`, les namespaces existaient-ils encore ? Pourquoi ?

</div>

---

## Pour aller plus loin : redéployer quand la page change

À faire avant le nettoyage (exercice 4).

1. Modifiez le titre dans `overlays/dev/configmap-patch.yaml` et réappliquez : les pods redémarrent-ils ?
2. Confiez la page à un `configMapGenerator` : créez `overlays/dev/index.html`, puis, dans `overlays/dev/kustomization.yaml`, remplacez le patch du ConfigMap (les quatre dernières lignes) par :

```yaml
configMapGenerator:
  - name: index-html-dev
    files:
      - index.html
```

3. Dans `overlays/dev/deployment-patch.yaml`, le volume lit désormais `index-html-dev`. Réappliquez : quel nom porte le ConfigMap ? Changez `index.html`, réappliquez : que font les pods ?

---

## Critères de Validation (Checklist)

- [ ] `kubectl kustomize overlays/<env>` génère les trois environnements sans erreur.
- [ ] Les pages répondent sur les NodePorts `30101`, `30102` et `30103` avec le bon message.
- [ ] `nginx-deployment` avait 2, 3 et 4 réplicas prêts dans `dev`, `staging` et `prod`.
- [ ] La base n'a pas été dupliquée et ne contient aucun namespace.
- [ ] Les namespaces `dev`, `staging` et `prod` sont supprimés.

---

👉 Pour libérer les ressources AWS, suivez la clôture de l'[Atelier 09](09-projet-recapitulatif.md). Retour à l'[Atelier 08 : Helm](08-helm.md).
