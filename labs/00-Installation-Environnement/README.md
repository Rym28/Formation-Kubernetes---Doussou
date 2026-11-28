# Atelier 00 : Installation de l'Environnement — Un poste de travail « bootstrap » sur AWS

### Objectifs Pédagogiques :
* **Lancer** une instance EC2 de travail dans le Learner Lab depuis **AWS CloudShell**, en une seule commande (AWS CLI).
* **Vérifier** les outils de la formation installés automatiquement : Docker, Minikube, `kubectl`, Terraform, AWS CLI, Helm.
* **Obtenir** le cluster Kubeadm de référence (1 control plane, 2 workers) ou préparer le terrain pour le construire à l'[Atelier 01](../01-Installation-Cluster/README.md).

<div class="admonition info" markdown>
<p class="admonition-title"><strong>Compatibilité OS</strong></p>

Il vous faut seulement un **navigateur** : rien n'est installé sur votre poste, qu'il soit sous Windows, macOS ou Linux. Les commandes s'exécutent dans **AWS CloudShell** (Amazon Linux) ou sur l'instance **bootstrap** (Ubuntu 24.04).

</div>

<div class="admonition note" markdown>
<p class="admonition-title"><strong>Environnement : CloudShell, puis l'instance bootstrap</strong></p>

Le libellé en gras au-dessus de chaque bloc indique où lancer les commandes : **CloudShell** (terminal de la console AWS) ou **bootstrap** (terminal ouvert depuis CloudShell avec la commande `bootstrap`).

</div>

---

## Contexte Métier

L'équipe du **Campus Summer Portal** accueille des développeurs dont les postes sont verrouillés : pas de droits administrateur pour installer Docker, Minikube ou Terraform. Plutôt que d'outiller chaque PC, l'équipe standardise un **poste de travail dans le cloud** : une instance EC2 nommée **`bootstrap`**, identique pour tous, recréable en quelques minutes.

| Qui ? | Fait quoi ? |
| :--- | :--- |
| **Vous** | Lancez l'instance `bootstrap` depuis CloudShell (`launch-bootstrap.sh`). |
| **`bootstrap-ec2.sh`** (au premier démarrage de `bootstrap`) | Installe Docker, Minikube, `kubectl` v1.30, Terraform, AWS CLI v2, Helm ; clone le dépôt dans `~/formation`. |
| **`create-cluster.sh`** (lancé par `bootstrap-ec2.sh`, facultatif) | Crée les 3 nœuds avec Terraform, puis assemble le cluster Kubeadm et Calico. |

`bootstrap` porte le rôle IAM **`LabInstanceProfile`** du Learner Lab : AWS CLI et Terraform s'y authentifient **sans identifiants à copier**.

<div class="admonition note" markdown>
<p class="admonition-title"><strong>Budget AWS Academy : 50 $ pour toute la formation</strong></p>

`bootstrap` (`t3.large`) coûte environ 0,08 $/h, en plus des 3 nœuds du cluster. Arrêtez-la chaque soir (section « Maîtriser le budget »).

</div>

---

## Étape 0 : Démarrer le Learner Lab

1. Sur **AWS Academy**, ouvrez le cours **AWS Academy Learner Lab** → **Modules** → **Launch AWS Academy Learner Lab**.
2. Cliquez sur **Start Lab** et attendez le voyant **vert**.
3. Cliquez sur **AWS** (à côté du voyant) : la console AWS s'ouvre. Vérifiez la région en haut à droite : **N. Virginia (`us-east-1`)** ou **Oregon (`us-west-2`)**, seules régions autorisées.

![AWS Academy : Modules puis Launch AWS Academy Learner Lab](../01-Installation-Cluster/img/aws-academy-modules.png)

---

## Exercice 1 : Lancer l'instance `bootstrap` depuis CloudShell

Un script lancé dans **AWS CloudShell** crée l'instance suivante :

| Rubrique | Valeur |
| :--- | :--- |
| Nom | `bootstrap` (balise `Project` = `Kubernetes-Bootstrap`) |
| Image | Ubuntu Server 24.04 LTS, x86 64 bits |
| Type | `t3.large` (2 vCPU, 8 Gio : Minikube y tourne) ; `t3.medium` suffit sans Minikube |
| Stockage | 30 Gio, `gp3` |
| Réseau | VPC par défaut, groupe de sécurité `bootstrap-sg` : SSH (`22`) ouvert, nécessaire à EC2 Instance Connect |
| Rôle IAM | `LabInstanceProfile` |
| Données utilisateur | Clonage du dépôt, puis `bootstrap-ec2.sh` |

<div class="admonition note" markdown>
<p class="admonition-title"><strong>Outils seuls, sans cluster</strong></p>

Par défaut, `bootstrap` crée aussi le cluster Kubeadm (environ 10 minutes de plus). Pour construire ce cluster vous-même à l'Atelier 01, demandez **les outils seuls** avec l'option `--tools-only` (étape 2).

</div>

### Étape 1 : Ouvrir CloudShell

Dans la barre du haut de la console AWS, cliquez sur l'icône **CloudShell** (`>_`). Un terminal s'ouvre en bas de page, déjà connecté à votre Learner Lab : l'AWS CLI y est installée.

### Étape 2 : Lancer le script

**CloudShell**

```bash
curl -fsSL https://raw.githubusercontent.com/Rym28/Formation-Kubernetes---Doussou/main/labs/00-Installation-Environnement/scripts/launch-bootstrap.sh | bash
```

Outils seuls : ajoutez `-s -- --tools-only` après `bash`.

Le script `launch-bootstrap.sh` enchaîne les appels d'API suivants :

| Appel AWS CLI | Rôle |
| :--- | :--- |
| `aws ec2 create-security-group` + `authorize-security-group-ingress` | Groupe `bootstrap-sg`, SSH ouvert |
| `aws ssm get-parameter` | Identifiant de l'image Ubuntu 24.04 la plus récente |
| `aws ec2 run-instances` | Instance `bootstrap` (type, disque, `LabInstanceProfile`, données utilisateur, balises) |
| `aws ec2 wait instance-running` | Attente du démarrage |

Il se termine en une minute environ par :

```text
==================================================================
 bootstrap en marche : i-0abc... (54.x.x.x)
==================================================================
```

Le script installe ensuite dans CloudShell la commande `bootstrap`, puis affiche le journal d'installation de l'instance : vous n'avez pas à vous connecter à `bootstrap`.

<div class="admonition tip" markdown>
<p class="admonition-title"><strong>Commande relançable</strong></p>

Si `bootstrap` existe déjà, le script la redémarre au lieu d'en créer une seconde : c'est aussi la commande du matin.

</div>

---

## Exercice 2 : Piloter `bootstrap` depuis CloudShell et vérifier les outils

Tout se fait dans **CloudShell**. La commande `bootstrap`, installée par le lanceur, se connecte en SSH via EC2 Instance Connect avec une clé propre à CloudShell : il n'y a ni PEM à télécharger, ni terminal à ouvrir sur l'instance.

| Commande **CloudShell** | Effet |
| :--- | :--- |
| `bootstrap logs` | Suit le journal d'installation et s'arrête seul à la fin |
| `bootstrap <commande>` | Exécute une commande sur `bootstrap`, par exemple `bootstrap kubectl get nodes` |
| `bootstrap` | Ouvre un terminal sur `bootstrap` dans CloudShell (sortie : `exit`) |

### Étape 1 : Suivre l'installation

Le lanceur affiche déjà le journal. Si vous l'avez quitté (`Ctrl+C`) ou si CloudShell s'est fermé, reprenez le suivi :

**CloudShell**

```bash
bootstrap logs
```

Comptez 3 minutes pour les outils, puis environ 10 minutes pour le cluster. Le suivi s'arrête seul sur :

```text
==> Instance bootstrap prête. Journal complet : /var/log/bootstrap-ec2.log
```

### Étape 2 : Vérifier les outils

**CloudShell**

```bash
bootstrap docker --version
bootstrap minikube version
bootstrap kubectl version --client
bootstrap terraform version
bootstrap helm version
bootstrap aws sts get-caller-identity --query Arn --output text   # contient LabRole : rôle de l'instance
```

### Étape 3 : Vérifier le cluster (création automatique)

**CloudShell**

```bash
bootstrap kubectl get nodes
```

```text
NAME           STATUS   ROLES           AGE   VERSION
k8s-control    Ready    control-plane   6m    v1.30.x
k8s-worker-1   Ready    <none>          4m    v1.30.x
k8s-worker-2   Ready    <none>          4m    v1.30.x
```

Outils seuls ? Le cluster n'existe pas encore : passez à l'[Atelier 01](../01-Installation-Cluster/README.md), en lançant ses commandes « Votre poste » dans le terminal `bootstrap` ouvert depuis CloudShell (dépôt déjà cloné dans `~/formation`).

---

## Exercice 3 : Travailler au quotidien depuis `bootstrap`

`bootstrap` joue le rôle de « votre poste » dans tous les ateliers : les commandes **Linux / macOS (Bash)** s'y appliquent, et les manifests sont dans `~/labs/`. Depuis CloudShell, tapez `bootstrap` pour y ouvrir un terminal, puis lancez les commandes ci-dessous ; une commande isolée peut aussi être préfixée : `bootstrap cluster-create`.

| Besoin | Commande sur **bootstrap** |
| :--- | :--- |
| Cluster Kubeadm (ateliers 03 à 07) | `kubectl config use-context kubernetes-admin@kubernetes` |
| Minikube (Atelier 01 exercice 1, Atelier 02, secours) | `minikube start --cpus=2 --memory=4096 --driver=docker` (bascule le contexte sur `minikube`) |
| Contexte actif | `kubectl config current-context` |
| Mettre à jour les énoncés | `cd ~/formation && git pull` |
| Créer ou redémarrer le cluster | `cluster-create` (relançable : les étapes déjà faites sont sautées) |
| Arrêter les nœuds (et `bootstrap`) | `cluster-stop --all` |
| SSH sur le control plane | `ssh -i ~/formation/labs/01-Installation-Cluster/terraform/labsuser.pem ubuntu@<IP de k8s-control>` |

<div class="admonition note" markdown>
<p class="admonition-title"><strong>Ouvrir une application dans votre navigateur</strong></p>

Les NodePorts du cluster Kubeadm (`30080`, `30088`…) sont ouverts sur Internet : utilisez `http://<IP publique d'un nœud>:30088`. En revanche, un `kubectl port-forward` ou un service Minikube n'écoute que sur `bootstrap` : testez-le avec `curl` dans le terminal.

</div>

<div class="admonition info" markdown>
<p class="admonition-title"><strong>Préférer un vrai terminal ou VS Code</strong></p>

Avec la clé `labsuser.pem` (**AWS Details** → **Download PEM**), le client OpenSSH intégré à Windows, macOS et Linux suffit : `ssh -i labsuser.pem ubuntu@<IP publique de bootstrap>`. L'extension **Remote - SSH** de VS Code ouvre de la même manière le dossier `~/formation` de `bootstrap`.

</div>

---

## Maîtriser le budget (50 $ pour la formation)

| Moment | Action |
| :--- | :--- |
| **Le soir** | **CloudShell** : `bootstrap cluster-stop --all` (arrête les 3 nœuds, puis `bootstrap` une minute plus tard) |
| **Le matin** | **Start Lab** ; **CloudShell** : la commande de l'exercice 1 (elle redémarre `bootstrap`), puis `bootstrap cluster-create` |
| **Fin de formation** | **CloudShell** : 1. `bootstrap cluster-destroy -y` (supprime les 3 nœuds) ; 2. la commande ci-dessous (supprime `bootstrap` et `bootstrap-sg`) |

**CloudShell**

```bash
curl -fsSL https://raw.githubusercontent.com/Rym28/Formation-Kubernetes---Doussou/main/labs/00-Installation-Environnement/scripts/launch-bootstrap.sh | bash -s -- --destroy
```

<div class="admonition warning" markdown>
<p class="admonition-title"><strong>Ne supprimez pas <code>bootstrap</code> avant le cluster</strong></p>

L'état Terraform du cluster (`terraform.tfstate`) et la clé SSH des nœuds sont sur le disque de `bootstrap`. L'arrêter les conserve ; la **résilier** les supprime, et les 3 nœuds ne peuvent plus être détruits qu'à la main dans la console.

</div>

---

## Dépannage

<details class="tip" markdown>
<summary><strong>Indice : « aucun rôle IAM n'est attaché à cette instance »</strong></summary>

Le profil `LabInstanceProfile` n'a pas été attaché au lancement. Console **EC2** → `bootstrap` → **Actions** → **Sécurité** → **Modifier le rôle IAM** → `LabInstanceProfile` → **Mettre à jour**. Attendez 30 secondes, puis lancez dans CloudShell : `bootstrap cluster-create`.

</details>

<details class="tip" markdown>
<summary><strong>Indice : le lanceur CloudShell échoue</strong></summary>

* « AWS refuse l'accès » ou `ExpiredToken` : le Learner Lab n'est pas démarré ou la session a expiré. Relancez **Start Lab**, puis rouvrez CloudShell.
* Profil `LabInstanceProfile` ou type d'instance refusé : vérifiez la région (`us-east-1` ou `us-west-2`) et essayez `t3.medium` (`| bash -s -- --type t3.medium`).

</details>

<details class="tip" markdown>
<summary><strong>Indice : <code>kubectl get nodes</code> répond « connection refused » ou affiche le mauvais cluster</strong></summary>

* La création du cluster est peut-être encore en cours : `bootstrap logs`.
* Elle a échoué : relancez `bootstrap cluster-create`, il reprend là où il s'est arrêté.
* Le contexte actif est `minikube` : `kubectl config use-context kubernetes-admin@kubernetes`.
* Un cluster a déjà été créé depuis un autre poste : son état Terraform y est resté. Détruisez-le depuis ce poste, puis relancez `cluster-create`.

</details>

<details class="tip" markdown>
<summary><strong>Indice : <code>docker</code> ou <code>minikube start</code> refuse l'accès au socket Docker</strong></summary>

Votre session date d'avant l'ajout de `ubuntu` au groupe `docker` : fermez-la (`exit`) et relancez `bootstrap`.

</details>

<details class="tip" markdown>
<summary><strong>Indice : la commande <code>bootstrap</code> ne répond pas ou est introuvable</strong></summary>

* `bootstrap: command not found` : relancez la commande de l'exercice 1, qui la réinstalle dans CloudShell.
* « Attente de SSH » qui dure : attendez 1 à 2 minutes après le lancement (premier démarrage).
* « aucune instance bootstrap en marche » : l'instance est arrêtée ; relancez la commande de l'exercice 1.
* Le groupe de sécurité `bootstrap-sg` doit autoriser le port `22` depuis `0.0.0.0/0`.
* L'instance doit avoir une IP publique (VPC par défaut : attribuée automatiquement).

</details>

---

## Critères de Validation (Checklist)

- [ ] L'instance `bootstrap` est à l'état **En cours d'exécution** dans la console EC2.
- [ ] `aws sts get-caller-identity --query Arn --output text` sur `bootstrap` contient `LabRole`.
- [ ] `docker --version`, `minikube version`, `kubectl version --client`, `terraform version` et `helm version` répondent sur `bootstrap`.
- [ ] `minikube start --driver=docker` puis `kubectl get nodes --context minikube` affiche le nœud `minikube` à l'état `Ready`.
- [ ] (Création automatique) `kubectl get nodes --context kubernetes-admin@kubernetes` affiche `k8s-control`, `k8s-worker-1` et `k8s-worker-2` à l'état `Ready`.
