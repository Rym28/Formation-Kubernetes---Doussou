# Atelier 01 : Installation du Cluster — De Minikube au cluster multi-nœuds Kubeadm

### Objectifs Pédagogiques :
* **Installer** un cluster local mono-nœud avec **Minikube**.
* **Lancer** depuis **votre poste**, sans rien y installer, le poste de travail EC2 **`bootstrap`**, outillé automatiquement (Docker, Minikube, `kubectl`, Terraform, AWS CLI, Helm).
* **Obtenir** par script un cluster **Kubeadm** multi-nœuds (1 control plane, 2 workers, CNI **Calico**) provisionné par **Terraform**.
* **Administrer** le cluster depuis votre poste avec `ssh bootstrap` et `kubectl`, et maîtriser son coût (arrêt, redémarrage, destruction).

<div class="admonition info" markdown>
<p class="admonition-title"><strong>Compatibilité OS</strong></p>

Tout se fait depuis **votre poste** (Windows, macOS ou Linux). À l'exercice 2, vous n'installez rien : le lanceur n'utilise que des outils déjà fournis par le système (**PowerShell**, `curl` et `ssh` sous Windows 10/11 ; **Bash**, `curl` et `ssh` sous Linux et macOS). Terraform, l'AWS CLI et les outils Kubernetes sont installés sur l'instance `bootstrap` (Ubuntu 24.04), que vous pilotez par `ssh`.

**SSH bloqué par votre réseau, ou rien d'utilisable sur votre poste ?** Suivez l'[Atelier 01bis](../01bis-Installation-Cluster-CloudShell/README.md) : le même cluster, lancé et piloté uniquement depuis AWS CloudShell, dans votre navigateur.

</div>

<div class="admonition note" markdown>
<p class="admonition-title"><strong>Environnement : votre poste</strong></p>

Le libellé en gras au-dessus de chaque bloc indique le terminal à utiliser : **Windows (PowerShell)**, **Linux / macOS**, ou **Votre poste** quand la commande est identique partout.

</div>

---

## Contexte Métier

Le **Campus Summer Portal** (frontend Nginx, API Spring Boot, base PostgreSQL) se développe sur **Minikube**, mais s'éprouve sur un cluster **multi-nœuds** : 1 Control Plane et 2 Workers. Les postes de l'équipe étant souvent verrouillés, ce cluster se pilote depuis un **poste de travail dans le cloud**, l'instance EC2 **`bootstrap`**, identique pour tous et recréable en quelques minutes.

| Qui ? | Fait quoi ? |
| :--- | :--- |
| **Vous** (votre poste) | Lancez `bootstrap` avec `launch-bootstrap.ps1` (Windows) ou `launch-bootstrap.sh` (Linux / macOS). |
| **Le lanceur** (sur votre poste) | Appelle l'API AWS avec `curl` et les identifiants du Learner Lab lus dans `~/.aws/credentials`, crée `bootstrap` avec une adresse IP fixe, autorise la clé SSH de votre poste et crée le raccourci `ssh bootstrap`. |
| **`bootstrap-ec2.sh`** (premier démarrage de `bootstrap`) | Installe Docker, Minikube, `kubectl` v1.30, Terraform, AWS CLI v2, Helm ; clone le dépôt dans `~/formation`. |
| **`create-cluster.sh`** (lancé par `bootstrap-ec2.sh`) | Crée les 3 nœuds avec Terraform, puis assemble le cluster : `kubeadm init`, Calico, `kubeadm join`, composants de la formation. |

<div class="admonition note" markdown>
<p class="admonition-title"><strong>Budget AWS Academy : 50 $ pour toute la formation</strong></p>

`bootstrap` (`t3.large`, environ 0,08 $/h) et les 3 nœuds du cluster sont facturés tant qu'ils tournent : arrêtez-les chaque soir (étape 8 de l'exercice 2).

</div>

---

## Exercice 1 : Le cluster local avec Minikube

### Étape 1 : Vérifier Docker et Minikube

Prérequis : 2 vCPU, 4 Go de RAM libres et **Docker Desktop** démarré.

**Votre poste**

```bash
docker ps
minikube version
```

<div class="admonition info" markdown>
<p class="admonition-title"><strong>Poste verrouillé (pas de Docker, pas de droits admin) ?</strong></p>

Passez directement à l'**exercice 2** : Minikube est aussi installé sur `bootstrap` (`ssh bootstrap minikube start --driver=docker`).

</div>

### Étape 2 : Installer Minikube (si `minikube` n'est pas reconnu)

| Système | Commande |
| :--- | :--- |
| Windows (PowerShell) | `winget install Kubernetes.minikube` |
| macOS | `brew install minikube` |
| Linux | `curl -LO https://storage.googleapis.com/minikube/releases/latest/minikube-linux-amd64 && sudo install minikube-linux-amd64 /usr/local/bin/minikube` |

### Étape 3 : Démarrer le cluster

**Votre poste**

```bash
minikube start --cpus=2 --memory=4096 --driver=docker
kubectl get nodes
```

Résultat attendu : un seul nœud, `minikube`, à l'état `Ready`.

---

## Exercice 2 : Le cluster multi-nœuds Kubeadm avec `bootstrap`

### Étape 1 : Démarrer le Learner Lab

1. Sur **AWS Academy**, ouvrez le cours **AWS Academy Learner Lab** → **Modules** → **Launch AWS Academy Learner Lab**.

    ![AWS Academy : Modules puis Launch AWS Academy Learner Lab](img/aws-academy-modules.png)

2. Cliquez sur **Start Lab** et attendez que le voyant passe au **vert**.

    ![Voyant vert Ready](img/img_1.png)

Inutile d'ouvrir la console AWS : tout se fait depuis votre poste.

### Étape 2 : Enregistrer les identifiants AWS du Learner Lab

Sur la page du Learner Lab, cliquez sur **AWS Details**, puis, en face de **AWS CLI**, sur **Show**. Copiez tout le bloc affiché :

```text
[default]
aws_access_key_id=ASIA...
aws_secret_access_key=...
aws_session_token=...
```

Collez-le dans le fichier `credentials` du dossier `.aws` de votre dossier personnel, à la place de son contenu s'il existe déjà, puis enregistrez. Le lanceur lit ce fichier lui-même : l'AWS CLI n'est pas nécessaire.

**Windows (PowerShell)**

```powershell
New-Item -ItemType Directory -Force $HOME\.aws | Out-Null
notepad $HOME\.aws\credentials
```

Le Bloc-notes propose de créer le fichier : répondez **Oui**, collez le bloc, puis **Fichier** → **Enregistrer**.

**Linux / macOS**

```bash
mkdir -p ~/.aws
nano ~/.aws/credentials
```

Collez le bloc, enregistrez avec `Ctrl+O` puis `Entrée`, et quittez avec `Ctrl+X`.

<div class="admonition warning" markdown>
<p class="admonition-title"><strong>Identifiants valables le temps d'une session</strong></p>

Ils changent à chaque **Start Lab** : recopiez le nouveau bloc dans ce fichier à chaque session. Ils donnent accès à votre compte AWS : ne les partagez pas et ne les committez jamais.

</div>

### Étape 3 : Lancer `bootstrap` et la création du cluster

**Windows (PowerShell)**

```powershell
irm https://raw.githubusercontent.com/Rym28/Formation-Kubernetes---Doussou/main/labs/01-Installation-Cluster/scripts/launch-bootstrap.ps1 | iex
```

**Linux / macOS**

```bash
curl -fsSL https://raw.githubusercontent.com/Rym28/Formation-Kubernetes---Doussou/main/labs/01-Installation-Cluster/scripts/launch-bootstrap.sh | bash
```

Le lanceur lit les identifiants de l'étape 2, sans rien vous demander. En deux minutes environ, il :

1. crée le groupe de sécurité `bootstrap-sg` (SSH) ;
2. lance l'instance `bootstrap` (Ubuntu 24.04, `t3.large`, 30 Gio, rôle IAM **`LabInstanceProfile`**) et lui attribue une **adresse IP fixe** (Elastic IP) ;
3. crée la clé SSH de votre poste (`~/.ssh/bootstrap_ed25519`), l'autorise sur `bootstrap` et ajoute le raccourci **`bootstrap`** à `~/.ssh/config` ;
4. affiche le journal d'installation de l'instance (étape 4).

Vous pilotez ensuite `bootstrap` avec `ssh`, sans PEM ni mot de passe :

| Commande **Votre poste** | Effet |
| :--- | :--- |
| `ssh bootstrap` | Ouvre un terminal sur `bootstrap` (sortie : `exit`) |
| `ssh bootstrap <commande>` | Exécute une commande sur `bootstrap`, par exemple `ssh bootstrap kubectl get nodes` |

<div class="admonition tip" markdown>
<p class="admonition-title"><strong>Commande relançable</strong></p>

Si `bootstrap` existe déjà, le lanceur la redémarre au lieu d'en créer une seconde : c'est aussi la commande du matin.

</div>

<details class="tip" markdown>
<summary><strong>Indice : le lanceur échoue</strong></summary>

* « Identifiants introuvables » : le fichier `~/.aws/credentials` n'existe pas ou ne contient pas les 3 lignes `aws_…` sous `[default]`. Refaites l'étape 2. Sous Windows, vérifiez que le Bloc-notes n'a pas ajouté `.txt` au nom : `Get-ChildItem $HOME\.aws`.
* « AWS refuse les identifiants » : le Learner Lab n'est pas démarré (voyant rouge) ou le fichier contient un ancien bloc. Relancez **Start Lab**, recopiez le nouveau bloc (étape 2), puis relancez le lanceur.
* « curl trop ancien » : faites les mises à jour du système (Windows 10 version 1803 ou plus récente ; `curl` 7.75 ou plus récent sous Linux / macOS).
* « `ssh` introuvable » (Windows) : **Paramètres** → **Applications** → **Fonctionnalités facultatives** → ajoutez **Client OpenSSH**.
* « ne répond pas en SSH » : le réseau de votre entreprise filtre peut-être le port 22 sortant. Essayez depuis un autre réseau (partage de connexion du téléphone).
* Type d'instance refusé : essayez `t3.medium`.

    **Windows (PowerShell)**

    ```powershell
    & ([scriptblock]::Create((irm https://raw.githubusercontent.com/Rym28/Formation-Kubernetes---Doussou/main/labs/01-Installation-Cluster/scripts/launch-bootstrap.ps1))) -Type t3.medium
    ```

    **Linux / macOS**

    ```bash
    curl -fsSL https://raw.githubusercontent.com/Rym28/Formation-Kubernetes---Doussou/main/labs/01-Installation-Cluster/scripts/launch-bootstrap.sh | bash -s -- --type t3.medium
    ```

</details>

### Étape 4 : Suivre l'installation

Le lanceur affiche déjà le journal. Si vous l'avez quitté (`Ctrl+C`), reprenez le suivi (`Ctrl+C` pour en sortir, l'installation continue) :

**Votre poste**

```bash
ssh bootstrap sudo tail -n 30 -f /var/log/bootstrap-ec2.log
```

Comptez 3 minutes pour les outils, puis environ 10 minutes pour le cluster. L'installation est finie à la ligne :

```text
==> Instance bootstrap prête. Journal complet : /var/log/bootstrap-ec2.log
```

<details class="tip" markdown>
<summary><strong>Indice : <code>ssh bootstrap</code> ne répond pas</strong></summary>

* `Could not resolve hostname bootstrap` : le raccourci n'a pas été créé ; relancez la commande de l'étape 3.
* `Permission denied (publickey)` : relancez la commande de l'étape 3, qui réautorise la clé de votre poste.
* `Connection timed out` : `bootstrap` est arrêtée (relancez la commande de l'étape 3) ou le port 22 sortant est filtré par votre réseau.

</details>

### Étape 5 : Vérifier les outils et le cluster

**Votre poste**

```bash
ssh bootstrap "docker --version; minikube version --short; kubectl version --client; terraform version; helm version --short"
ssh bootstrap kubectl get nodes -o wide
ssh bootstrap kubectl get pods -n kube-system
ssh bootstrap kubectl get pods -n calico-system
ssh bootstrap kubectl get storageclass
```

Résultat attendu : les 3 nœuds sont `Ready`, les pods `coredns` (namespace `kube-system`) et `calico-node` (namespace `calico-system`) sont `Running`, et la StorageClass `local-path` est marquée `(default)`.

```text
NAME           STATUS   ROLES           AGE   VERSION
k8s-control    Ready    control-plane   6m    v1.30.x
k8s-worker-1   Ready    <none>          4m    v1.30.x
k8s-worker-2   Ready    <none>          4m    v1.30.x
```

<details class="example" markdown>
<summary><strong>Ce que <code>create-cluster.sh</code> a fait à votre place</strong></summary>

| Étape | Commande clé | Où |
| :--- | :--- | :--- |
| 3 instances EC2 (`k8s-control`, `k8s-worker-1`, `k8s-worker-2`) | `terraform apply` | `bootstrap` |
| `containerd`, `kubeadm`, `kubelet`, `kubectl` | `bootstrap.sh` (User Data des nœuds) | Les 3 nœuds |
| Initialisation du Control Plane | `sudo kubeadm init --pod-network-cidr=192.168.0.0/16 --apiserver-cert-extra-sans=<IP_PUBLIQUE_CONTROL>` | `k8s-control` |
| Plugin réseau (CNI) | `kubectl create -f …/calico.yaml` | `k8s-control` |
| Raccordement des Workers | `sudo kubeadm join <IP_PRIVEE_CONTROL>:6443 --token … --discovery-token-ca-cert-hash sha256:…` (généré par `kubeadm token create --print-join-command`) | Les 2 workers |
| Composants de la formation | `setup-addons.sh` (StorageClass `local-path`, Helm, alias `k`) | `k8s-control` |
| Kubeconfig | Copie de `/etc/kubernetes/admin.conf` dans `~/.kube/config` | `bootstrap` |

Le script est relançable : chaque étape déjà faite est sautée.

</details>

<details class="tip" markdown>
<summary><strong>Indice : le journal affiche « La création du cluster a échoué »</strong></summary>

* Relancez la création : `ssh bootstrap cluster-create`. Elle reprend là où elle s'est arrêtée.
* `InvalidGroup.Duplicate: The security group 'k8s-formation-sg' already exists` : un cluster a déjà été créé ailleurs (par une ancienne instance `bootstrap`), et son état Terraform n'est pas sur celle-ci. Ouvrez un terminal avec `ssh bootstrap`, supprimez ses restes avec les commandes ci-dessous (l'AWS CLI de `bootstrap` utilise le rôle `LabInstanceProfile`), puis relancez `cluster-create` et sortez avec `exit` :

    **Terminal `bootstrap`**

    ```bash
    IDS=$(aws ec2 describe-instances --filters Name=tag:Project,Values=Kubernetes-Administration Name=instance-state-name,Values=pending,running,stopping,stopped --query "Reservations[].Instances[].InstanceId" --output text)
    [ -n "$IDS" ] && aws ec2 terminate-instances --instance-ids $IDS >/dev/null && aws ec2 wait instance-terminated --instance-ids $IDS
    for A in $(aws ec2 describe-addresses --filters Name=tag:Project,Values=Kubernetes-Administration --query "Addresses[].AllocationId" --output text); do aws ec2 release-address --allocation-id "$A"; done
    aws ec2 delete-security-group --group-name k8s-formation-sg
    ```

</details>

### Étape 6 : Récupérer les énoncés et le kubeconfig

Le **kubeconfig** est le fichier qui donne à `kubectl` l'adresse de l'API Server et votre certificat d'administrateur. Le script l'a préparé sur `bootstrap`, avec l'IP publique de `k8s-control` (fixe : Elastic IP).

Les ateliers suivants appliquent des fichiers du dépôt depuis votre poste. Téléchargez-le (archive ZIP, Git n'est pas nécessaire), puis copiez-y le kubeconfig avec `scp` :

**Windows (PowerShell)**

```powershell
Invoke-WebRequest -UseBasicParsing https://github.com/Rym28/Formation-Kubernetes---Doussou/archive/refs/heads/main.zip -OutFile formation.zip
Expand-Archive formation.zip .
Rename-Item Formation-Kubernetes---Doussou-main formation
cd formation
scp bootstrap:formation/labs/01-Installation-Cluster/terraform/kubeconfig.yaml labs\01-Installation-Cluster\terraform\kubeconfig.yaml
```

**Linux / macOS**

```bash
curl -fsSL https://github.com/Rym28/Formation-Kubernetes---Doussou/archive/refs/heads/main.tar.gz | tar xz
mv Formation-Kubernetes---Doussou-main formation
cd formation
scp bootstrap:formation/labs/01-Installation-Cluster/terraform/kubeconfig.yaml labs/01-Installation-Cluster/terraform/kubeconfig.yaml
```

*Git est installé sur votre poste ? `git clone https://github.com/Rym28/Formation-Kubernetes---Doussou.git formation` remplace les trois premières lignes.*

Résultat attendu : le fichier commence par `apiVersion: v1` et contient `server: https://<IP publique>:6443` (vérification : `Get-Content labs\01-Installation-Cluster\terraform\kubeconfig.yaml -TotalCount 5` ou `head -5 labs/01-Installation-Cluster/terraform/kubeconfig.yaml`).

<details class="tip" markdown>
<summary><strong>Indice : la récupération échoue</strong></summary>

* **`Rename-Item` ou `mv` : le dossier `formation` existe déjà** : vous avez déjà téléchargé le dépôt. Supprimez l'ancien dossier (après avoir sauvegardé vos fichiers) ou placez-vous dedans et lancez seulement la commande `scp`.
* **`scp` : `Could not resolve hostname bootstrap`** : l'alias `bootstrap` n'est pas encore configuré sur votre poste. Relancez la commande de l'étape 3.
* **`scp` : `No such file or directory`** : la création du cluster n'est pas terminée. Suivez le journal (étape 4) jusqu'à `Instance bootstrap prête`, puis relancez `scp`.

</details>

<div class="admonition warning" markdown>
<p class="admonition-title"><strong>Ce fichier donne tous les droits sur votre cluster</strong></p>

Ne committez et ne partagez jamais `kubeconfig.yaml`.

</div>

### Étape 7 : Piloter le cluster depuis votre poste

#### 7.1 Vérifier `kubectl`

**Votre poste**

```bash
kubectl version --client
```

Commande non reconnue ? Installez-la (`winget install Kubernetes.kubectl`, `brew install kubectl`, ou [procédure Linux](https://kubernetes.io/docs/tasks/tools/install-kubectl-linux/)), puis rouvrez votre terminal.

<div class="admonition info" markdown>
<p class="admonition-title"><strong>Rien à installer sur votre poste ?</strong></p>

Travaillez dans le terminal `ssh bootstrap` : `kubectl` et Helm y sont configurés sur le cluster, et le dépôt est cloné dans `~/formation`.

</div>

#### 7.2 Pointer `kubectl` sur le cluster

Depuis la racine du dépôt (`formation`) :

**Windows (PowerShell)**

```powershell
$env:KUBECONFIG = "$PWD\labs\01-Installation-Cluster\terraform\kubeconfig.yaml"
kubectl get nodes
```

**Linux / macOS**

```bash
export KUBECONFIG=$PWD/labs/01-Installation-Cluster/terraform/kubeconfig.yaml
kubectl get nodes
```

Résultat attendu : les 3 nœuds `Ready`, cette fois depuis votre poste.

<div class="admonition warning" markdown>
<p class="admonition-title"><strong>Une variable par terminal</strong></p>

Redéfinissez `KUBECONFIG` dans chaque nouveau terminal, depuis la racine du dépôt, aux ateliers suivants également.

</div>

<details class="tip" markdown>
<summary><strong>Indice : <code>kubectl</code> ne joint pas le cluster</strong></summary>

* **`localhost:8080` refusé** : `KUBECONFIG` pointe vers un fichier absent, en général parce que la commande a été lancée depuis un autre dossier que la racine du dépôt. Vérifiez avec `Test-Path $env:KUBECONFIG` (PowerShell) ou `ls $KUBECONFIG` (Bash).
* **Délai dépassé (`i/o timeout`)** : les nœuds sont arrêtés (section « Reprendre le travail » en fin d'atelier), ou le réseau de votre entreprise filtre le port `6443`. Dans ce dernier cas, travaillez dans le terminal `ssh bootstrap`.
* **Erreur `x509`** : le cluster a été recréé ; refaites la commande `scp` de l'étape 6.

</details>

<div class="admonition note" markdown>
<p class="admonition-title"><strong>Ouvrir une application dans votre navigateur</strong></p>

Les NodePorts du cluster Kubeadm (`30088`, `30090`…) sont ouverts sur Internet : utilisez `http://<IP publique d'un nœud>:30088`. Un `kubectl port-forward` lancé sur votre poste s'ouvre, lui, sur `http://localhost:<port>`.

</div>

### Étape 8 : Maîtriser le budget

| Moment | Commande **Votre poste** |
| :--- | :--- |
| **Le soir** | `ssh bootstrap cluster-stop --all` (arrête les 3 nœuds, puis `bootstrap` une minute plus tard) |
| **Le matin** | Section « Reprendre le travail » à la fin de l'atelier |
| **Fin de formation** | 1. `ssh bootstrap cluster-destroy -y` (supprime les 3 nœuds) ; 2. la commande ci-dessous (supprime `bootstrap`, son adresse IP fixe et `bootstrap-sg`) |

**Windows (PowerShell)**

```powershell
& ([scriptblock]::Create((irm https://raw.githubusercontent.com/Rym28/Formation-Kubernetes---Doussou/main/labs/01-Installation-Cluster/scripts/launch-bootstrap.ps1))) -Destroy
```

**Linux / macOS**

```bash
curl -fsSL https://raw.githubusercontent.com/Rym28/Formation-Kubernetes---Doussou/main/labs/01-Installation-Cluster/scripts/launch-bootstrap.sh | bash -s -- --destroy
```

<div class="admonition warning" markdown>
<p class="admonition-title"><strong>Ne supprimez pas <code>bootstrap</code> avant le cluster</strong></p>

L'état Terraform du cluster (`terraform.tfstate`) et la clé SSH des nœuds sont sur le disque de `bootstrap`. L'arrêter les conserve ; la **résilier** les supprime, et les 3 nœuds ne peuvent plus être détruits que par les commandes de l'indice `InvalidGroup.Duplicate` (étape 5), lancées depuis une nouvelle instance `bootstrap`.

</div>

---

## Critères de Validation (Checklist)

- [ ] `minikube status` indique un cluster en fonctionnement *(sauf poste verrouillé)*.
- [ ] `ssh bootstrap aws sts get-caller-identity --query Arn --output text` contient `LabRole`.
- [ ] Depuis votre poste, `kubectl get nodes` affiche `k8s-control`, `k8s-worker-1` et `k8s-worker-2` à l'état `Ready`.
- [ ] Depuis votre poste, `kubectl get pods -n kube-system` (`coredns`) et `kubectl get pods -n calico-system` (`calico-node`) : tous `Running`.
- [ ] Depuis votre poste, `kubectl get storageclass` affiche `local-path (default)`.

---

## Reprendre le travail : chaque matin ou après expiration de la session AWS Academy

La session du Learner Lab dure 4 heures. Quand elle expire, ou le matin après `ssh bootstrap cluster-stop --all`, vos instances, leurs disques et tout le cluster sont conservés. Ne recréez rien : les commandes ci-dessous ne font que redémarrer ce qui est arrêté.

### Étape 1 : Redémarrer le Learner Lab

Sur **AWS Academy** : **Modules** → **Launch AWS Academy Learner Lab** → **Start Lab**. Attendez le voyant **vert**, puis recopiez le nouveau bloc **AWS Details** → **AWS CLI** → **Show** dans `~/.aws/credentials` (étape 2 de l'exercice 2).

### Étape 2 : Redémarrer `bootstrap`

**Windows (PowerShell)**

```powershell
irm https://raw.githubusercontent.com/Rym28/Formation-Kubernetes---Doussou/main/labs/01-Installation-Cluster/scripts/launch-bootstrap.ps1 | iex
```

**Linux / macOS**

```bash
curl -fsSL https://raw.githubusercontent.com/Rym28/Formation-Kubernetes---Doussou/main/labs/01-Installation-Cluster/scripts/launch-bootstrap.sh | bash
```

Résultat attendu : `bootstrap existe déjà (…) : redémarrage`, puis `« ssh bootstrap » fonctionne depuis votre poste` et `Dépôt ~/formation de bootstrap mis à jour (git pull)` : le dépôt cloné sur `bootstrap` récupère les dernières versions des énoncés et des manifests.

### Étape 3 : Redémarrer les nœuds du cluster

**Votre poste**

```bash
ssh bootstrap cluster-create
```

Le script redémarre les 3 nœuds arrêtés et saute les étapes déjà faites : comptez 2 à 3 minutes. Résultat attendu : `Cluster prêt`.

### Étape 4 : Reprendre la main depuis votre poste

Le kubeconfig de la veille reste valable : `k8s-control` garde son IP publique (Elastic IP). Depuis la racine du dépôt (`formation`) :

**Windows (PowerShell)**

```powershell
$env:KUBECONFIG = "$PWD\labs\01-Installation-Cluster\terraform\kubeconfig.yaml"
kubectl get nodes
```

**Linux / macOS**

```bash
export KUBECONFIG=$PWD/labs/01-Installation-Cluster/terraform/kubeconfig.yaml
kubectl get nodes
```

Résultat attendu : les 3 nœuds `Ready` (comptez 1 à 2 minutes après le redémarrage), avec vos objets des ateliers précédents toujours en place.

<details class="tip" markdown>
<summary><strong>Indice : la reprise échoue</strong></summary>

* **« AWS refuse les identifiants »** : la session n'est pas démarrée ou `~/.aws/credentials` contient l'ancien bloc. Refaites l'étape 1.
* **Nœuds `NotReady` après 5 minutes** : `ssh bootstrap kubectl get pods -n calico-system`, puis relancez `ssh bootstrap cluster-create`.
* **Erreur `x509` ou kubeconfig perdu** : refaites la commande `scp` de l'étape 6 de l'exercice 2.

</details>

---

👉 Rendez-vous à l'[Atelier 02 : Les Pods](../02-Les%20Pods/README.md).
