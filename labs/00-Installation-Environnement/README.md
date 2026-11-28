# Atelier 00 : Installation de l'Environnement — Un poste de travail « bootstrap » sur AWS

### Objectifs Pédagogiques :
* **Lancer** une instance EC2 de travail dans le Learner Lab, au choix par la **console AWS**, par **CloudShell** (AWS CLI) ou par **Terraform**.
* **Comparer** une création manuelle, impérative (script) et déclarative (Infrastructure as Code).
* **Vérifier** les outils de la formation installés automatiquement : Docker, Minikube, `kubectl`, Terraform, AWS CLI, Helm.
* **Obtenir** le cluster Kubeadm de référence (1 control plane, 2 workers) ou préparer le terrain pour le construire à l'[Atelier 01](../01-Installation-Cluster/README.md).

<div class="admonition info" markdown>
<p class="admonition-title"><strong>Compatibilité OS</strong></p>

Il vous faut seulement un **navigateur** : rien n'est installé sur votre poste, qu'il soit sous Windows, macOS ou Linux. Les commandes s'exécutent dans **AWS CloudShell** (Amazon Linux) ou sur l'instance **bootstrap** (Ubuntu 24.04).

</div>

<div class="admonition note" markdown>
<p class="admonition-title"><strong>Environnement : CloudShell, puis l'instance bootstrap</strong></p>

Le libellé en gras au-dessus de chaque bloc indique où lancer les commandes : **CloudShell** (terminal de la console AWS) ou **bootstrap** (terminal EC2 Instance Connect).

</div>

---

## Contexte Métier

L'équipe du **Campus Summer Portal** accueille des développeurs dont les postes sont verrouillés : pas de droits administrateur pour installer Docker, Minikube ou Terraform. Plutôt que d'outiller chaque PC, l'équipe standardise un **poste de travail dans le cloud** : une instance EC2 nommée **`bootstrap`**, identique pour tous, recréable en quelques minutes.

| Qui ? | Fait quoi ? |
| :--- | :--- |
| **Vous** | Lancez l'instance `bootstrap` (console, CloudShell ou Terraform). |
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

## Exercice 1 : Lancer l'instance `bootstrap` (une option au choix)

Les trois options créent **la même instance** :

| Rubrique | Valeur |
| :--- | :--- |
| Nom | `bootstrap` (balise `Project` = `Kubernetes-Bootstrap`) |
| Image | Ubuntu Server 24.04 LTS, x86 64 bits |
| Type | `t3.large` (2 vCPU, 8 Gio : Minikube y tourne) ; `t3.medium` suffit sans Minikube |
| Stockage | 30 Gio, `gp3` |
| Réseau | VPC par défaut, groupe de sécurité `bootstrap-sg` : SSH (`22`) ouvert, nécessaire à EC2 Instance Connect |
| Rôle IAM | `LabInstanceProfile` |
| Données utilisateur | Clonage du dépôt, puis `bootstrap-ec2.sh` |

| Option | Méthode | Quand la choisir ? |
| :--- | :--- | :--- |
| **A. Console AWS** | Manuelle, formulaire de lancement | Découvrir chaque paramètre d'une instance EC2 |
| **B. CloudShell + AWS CLI** | Impérative : un script enchaîne les appels d'API | Aller vite : une seule commande |
| **C. Terraform** | Déclarative : on décrit l'état voulu, Terraform le crée | Pratiquer l'Infrastructure as Code, comme pour les nœuds de l'Atelier 01 |

<div class="admonition warning" markdown>
<p class="admonition-title"><strong>Une seule option, une seule instance</strong></p>

Choisissez **une** option. Une deuxième tentative avec une autre option échouerait sur le groupe de sécurité `bootstrap-sg` déjà existant. Supprimez l'instance avec la méthode qui l'a créée (section « Maîtriser le budget ») avant d'en essayer une autre.

</div>

<div class="admonition note" markdown>
<p class="admonition-title"><strong>Outils seuls, sans cluster</strong></p>

Par défaut, `bootstrap` crée aussi le cluster Kubeadm (environ 10 minutes de plus). Pour construire ce cluster vous-même à l'Atelier 01, demandez **les outils seuls** : chaque option indique comment.

</div>

### Option A : Console AWS

#### Étape 1 : Ouvrir le formulaire de lancement

Dans la console : **EC2** → **Instances** → **Lancer des instances**.

#### Étape 2 : Renseigner le formulaire

| Rubrique du formulaire | Valeur |
| :--- | :--- |
| **Nom et balises** | `bootstrap`, puis **Ajouter des balises supplémentaires** : clé `Project`, valeur `Kubernetes-Bootstrap` |
| **Images d'application et de système d'exploitation** | **Ubuntu** → *Ubuntu Server 24.04 LTS (HVM), SSD Volume Type*, architecture 64 bits (x86) |
| **Type d'instance** | `t3.large` |
| **Paire de clés** | `vockey` |
| **Paramètres réseau** → **Modifier** | Créer un groupe de sécurité nommé `bootstrap-sg`, règle SSH depuis **N'importe où** (`0.0.0.0/0`) |
| **Configurer le stockage** | `30` Gio, `gp3` |
| **Détails avancés** → **Profil d'instance IAM** | `LabInstanceProfile` |
| **Détails avancés** → **Données utilisateur** | le bloc ci-dessous |

```bash
#!/bin/bash
git clone --depth 1 https://github.com/Rym28/kubernetes-training.git /home/ubuntu/formation
bash /home/ubuntu/formation/labs/00-Installation-Environnement/scripts/bootstrap-ec2.sh
```

Outils seuls : remplacez la dernière ligne par `AUTO_CREATE_CLUSTER=0 bash /home/ubuntu/formation/labs/00-Installation-Environnement/scripts/bootstrap-ec2.sh`.

#### Étape 3 : Lancer

Cliquez sur **Lancer l'instance**, puis passez à l'exercice 2.

### Option B : CloudShell et AWS CLI

#### Étape 1 : Ouvrir CloudShell

Dans la barre du haut de la console AWS, cliquez sur l'icône **CloudShell** (`>_`). Un terminal s'ouvre en bas de page, déjà connecté à votre Learner Lab : l'AWS CLI y est installée.

#### Étape 2 : Lancer le script

**CloudShell**

```bash
curl -fsSL https://raw.githubusercontent.com/Rym28/kubernetes-training/main/labs/00-Installation-Environnement/scripts/launch-bootstrap.sh | bash
```

Outils seuls : ajoutez `-s -- --tools-only` après `bash`.

Le script `launch-bootstrap.sh` enchaîne les appels d'API que la console fait pour vous à l'option A :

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

Le lien affiché ensuite ouvre directement le terminal de `bootstrap` (exercice 2).

### Option C : Terraform

Terraform n'est pas préinstallé dans CloudShell : vous l'y installez, sans droits administrateur. La configuration est dans `labs/00-Installation-Environnement/terraform/` (`main.tf`, `variables.tf`, `outputs.tf`).

#### Étape 1 : Installer Terraform dans CloudShell

Ouvrez **CloudShell** (étape 1 de l'option B), puis :

**CloudShell**

```bash
mkdir -p ~/.local/bin
curl -fsSL https://releases.hashicorp.com/terraform/1.9.8/terraform_1.9.8_linux_amd64.zip -o /tmp/terraform.zip
unzip -o /tmp/terraform.zip -d ~/.local/bin
export PATH="$HOME/.local/bin:$PATH"
terraform version
```

#### Étape 2 : Récupérer la configuration

**CloudShell**

```bash
git clone --depth 1 https://github.com/Rym28/kubernetes-training.git ~/formation
cd ~/formation/labs/00-Installation-Environnement/terraform
```

Ouvrez `main.tf` (`cat main.tf`) : vous y retrouvez, sous forme déclarative, chaque ligne du tableau de l'exercice 1.

#### Étape 3 : Planifier puis appliquer

**CloudShell**

```bash
terraform init
terraform plan
terraform apply
```

Répondez `yes`. Terraform crée 2 ressources : `aws_security_group.bootstrap` et `aws_instance.bootstrap`.

Outils seuls : `terraform apply -var 'auto_create_cluster=false'`. Autres variables (`variables.tf`) : `aws_region`, `instance_type`, `disk_size`, `key_name`.

#### Étape 4 : Lire les sorties

**CloudShell**

```bash
terraform output
```

`connect_url` ouvre le terminal de `bootstrap` dans le navigateur (exercice 2).

<div class="admonition warning" markdown>
<p class="admonition-title"><strong>Gardez l'état Terraform</strong></p>

`terraform.tfstate` est enregistré dans votre dossier personnel CloudShell, conservé d'une session à l'autre. C'est lui qui permettra le `terraform destroy` de fin de formation : ne supprimez pas `~/formation`.

</div>

---

## Exercice 2 : Se connecter à `bootstrap` et vérifier les outils

### Étape 1 : Ouvrir un terminal sur `bootstrap`

Attendez **1 minute** après le lancement, puis ouvrez le lien affiché par le lanceur (ou console **EC2** → **Instances** → `bootstrap` → **Se connecter** → onglet **EC2 Instance Connect**) → **Se connecter**. Un terminal s'ouvre dans le navigateur, sous l'utilisateur `ubuntu`.

### Étape 2 : Suivre l'installation

**bootstrap**

```bash
sudo tail -f /var/log/bootstrap-ec2.log
```

Comptez 3 minutes pour les outils, puis environ 10 minutes pour le cluster. Quittez le suivi avec `Ctrl+C` quand le journal affiche :

```text
==> Instance bootstrap prête. Journal complet : /var/log/bootstrap-ec2.log
```

Fermez ensuite la session (`exit`) et rouvrez-la (étape 1) : elle prend en compte le groupe `docker`, l'alias `k` et la complétion.

### Étape 3 : Vérifier les outils

**bootstrap**

```bash
docker --version
minikube version
kubectl version --client
terraform version
aws --version
helm version
aws sts get-caller-identity --query Arn --output text   # contient LabRole : rôle de l'instance
```

### Étape 4 : Vérifier le cluster (création automatique)

**bootstrap**

```bash
kubectl get nodes
```

```text
NAME           STATUS   ROLES           AGE   VERSION
k8s-control    Ready    control-plane   6m    v1.30.x
k8s-worker-1   Ready    <none>          4m    v1.30.x
k8s-worker-2   Ready    <none>          4m    v1.30.x
```

Outils seuls ? Le cluster n'existe pas encore : passez à l'[Atelier 01](../01-Installation-Cluster/README.md), en lançant ses commandes « Votre poste » sur `bootstrap` (dépôt déjà cloné dans `~/formation`).

---

## Exercice 3 : Travailler au quotidien depuis `bootstrap`

`bootstrap` joue le rôle de « votre poste » dans tous les ateliers : les commandes **Linux / macOS (Bash)** s'y appliquent, et les manifests sont dans `~/labs/`.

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
| **Le soir** | **bootstrap** : `cluster-stop --all` (arrête les 3 nœuds, puis `bootstrap` une minute plus tard) |
| **Le matin** | **Start Lab** ; **CloudShell** : la commande de l'option B (elle redémarre `bootstrap`, quelle que soit l'option qui l'a créée) ou console EC2 → `bootstrap` → **Démarrer l'instance** ; puis **bootstrap** : `cluster-create` |
| **Fin de formation** | 1. **bootstrap** : `cluster-destroy -y` (supprime les 3 nœuds) ; 2. supprimez `bootstrap` avec la méthode qui l'a créée (tableau ci-dessous) |

| Option de création | Suppression de `bootstrap` |
| :--- | :--- |
| A. Console | **EC2** → `bootstrap` → **État de l'instance** → **Résilier**, puis **Groupes de sécurité** → `bootstrap-sg` → **Supprimer** |
| B. CloudShell | `curl -fsSL https://raw.githubusercontent.com/Rym28/kubernetes-training/main/labs/00-Installation-Environnement/scripts/launch-bootstrap.sh \| bash -s -- --destroy` |
| C. Terraform | `cd ~/formation/labs/00-Installation-Environnement/terraform && terraform destroy` |

<div class="admonition warning" markdown>
<p class="admonition-title"><strong>Ne supprimez pas <code>bootstrap</code> avant le cluster</strong></p>

L'état Terraform du cluster (`terraform.tfstate`) et la clé SSH des nœuds sont sur le disque de `bootstrap`. L'arrêter les conserve ; la **résilier** les supprime, et les 3 nœuds ne peuvent plus être détruits qu'à la main dans la console.

</div>

---

## Dépannage

<details class="tip" markdown>
<summary><strong>Indice : « aucun rôle IAM n'est attaché à cette instance »</strong></summary>

Le profil `LabInstanceProfile` a été oublié (option A). Console **EC2** → `bootstrap` → **Actions** → **Sécurité** → **Modifier le rôle IAM** → `LabInstanceProfile` → **Mettre à jour**. Attendez 30 secondes, puis lancez `cluster-create` sur `bootstrap`.

</details>

<details class="tip" markdown>
<summary><strong>Indice : le lanceur CloudShell ou <code>terraform apply</code> échoue</strong></summary>

* « AWS refuse l'accès » ou `ExpiredToken` : le Learner Lab n'est pas démarré ou la session a expiré. Relancez **Start Lab**, puis rouvrez CloudShell.
* Profil `LabInstanceProfile` ou type d'instance refusé : vérifiez la région (`us-east-1` ou `us-west-2`) et essayez `t3.medium`.
* `InvalidGroup.Duplicate` / « bootstrap-sg already exists » : une instance a déjà été créée par une autre option. Supprimez-la avec sa méthode de création, ou utilisez-la telle quelle.
* `InvalidKeyPair.NotFound` (option C) : `terraform apply -var 'key_name='` (connexion par EC2 Instance Connect uniquement).

</details>

<details class="tip" markdown>
<summary><strong>Indice : <code>kubectl get nodes</code> répond « connection refused » ou affiche le mauvais cluster</strong></summary>

* La création du cluster est peut-être encore en cours : `sudo tail -n 30 /var/log/bootstrap-ec2.log`.
* Elle a échoué : relancez `cluster-create`, il reprend là où il s'est arrêté.
* Le contexte actif est `minikube` : `kubectl config use-context kubernetes-admin@kubernetes`.
* Un cluster a déjà été créé depuis un autre poste : son état Terraform y est resté. Détruisez-le depuis ce poste, puis relancez `cluster-create`.

</details>

<details class="tip" markdown>
<summary><strong>Indice : <code>docker</code> ou <code>minikube start</code> refuse l'accès au socket Docker</strong></summary>

Votre session date d'avant l'ajout de `ubuntu` au groupe `docker` : fermez-la (`exit`) et reconnectez-vous.

</details>

<details class="tip" markdown>
<summary><strong>Indice : EC2 Instance Connect n'arrive pas à se connecter</strong></summary>

* Attendez 1 à 2 minutes après le lancement.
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
