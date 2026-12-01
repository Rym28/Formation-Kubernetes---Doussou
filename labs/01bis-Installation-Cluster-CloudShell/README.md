# Atelier 01bis : Installation du Cluster depuis AWS CloudShell — sans rien sur votre poste

### Objectifs Pédagogiques :
* **Lancer** depuis **AWS CloudShell**, dans votre navigateur, le poste de travail EC2 **`bootstrap`**, outillé automatiquement (Docker, Minikube, `kubectl`, Terraform, AWS CLI, Helm).
* **Obtenir** par script un cluster **Kubeadm** multi-nœuds (1 control plane, 2 workers, CNI **Calico**) provisionné par **Terraform**.
* **Administrer** le cluster depuis CloudShell avec `ssh bootstrap` et `kubectl`, et maîtriser son coût (arrêt, redémarrage, destruction).

<div class="admonition info" markdown>
<p class="admonition-title"><strong>Pour qui ? Variante de l'Atelier 01</strong></p>

Suivez cet atelier **à la place** de l'[Atelier 01](../01-Installation-Cluster/README.md) si votre poste ne permet pas de le réaliser : **SSH (port 22) bloqué** par le réseau de l'entreprise, Git ou Docker absents, aucun droit d'installation. Vous n'utilisez que votre **navigateur** : la page du Learner Lab et **AWS CloudShell**, un terminal Linux fourni par AWS dans la console, avec l'AWS CLI déjà connectée à votre compte.

Le cluster obtenu est **identique** à celui de l'Atelier 01 : les ateliers 02 à 09 fonctionnent sans adaptation, en **Option B** (voir l'étape 1 de l'exercice 3).

</div>

<div class="admonition note" markdown>
<p class="admonition-title"><strong>Environnement : AWS CloudShell</strong></p>

Le libellé en gras au-dessus de chaque bloc indique le terminal à utiliser : **AWS CloudShell** (le terminal de la console AWS) ou **Terminal `bootstrap`** (ouvert depuis CloudShell avec `ssh bootstrap`). Rien ne se tape sur votre poste.

</div>

---

## Contexte Métier

Le **Campus Summer Portal** (frontend Nginx, API Spring Boot, base PostgreSQL) s'éprouve sur un cluster **multi-nœuds** : 1 Control Plane et 2 Workers. Sur les postes les plus verrouillés de l'équipe, même le SSH sortant est bloqué : tout passe alors par **AWS CloudShell**. Le SSH vers `bootstrap` part des serveurs d'AWS, et non de votre poste : le pare-feu de l'entreprise ne le voit pas.

```text
Votre navigateur  ->  AWS CloudShell  ->  ssh bootstrap  ->  cluster kubeadm (k8s-control, k8s-worker-1, k8s-worker-2)
```

| Qui ? | Fait quoi ? |
| :--- | :--- |
| **Vous** (CloudShell) | Copiez les identifiants de CloudShell dans un fichier, puis lancez `launch-bootstrap.sh`, en une seule commande. |
| **Le lanceur** (dans CloudShell) | Appelle l'API AWS avec `curl`, crée `bootstrap` avec une adresse IP fixe, autorise la clé SSH de CloudShell et crée le raccourci `ssh bootstrap`. |
| **`bootstrap-ec2.sh`** (premier démarrage de `bootstrap`) | Installe Docker, Minikube, `kubectl` v1.30, Terraform, AWS CLI v2, Helm ; clone le dépôt dans `~/formation`. |
| **`create-cluster.sh`** (lancé par `bootstrap-ec2.sh`) | Crée les 3 nœuds avec Terraform, puis assemble le cluster : `kubeadm init`, Calico, `kubeadm join`, composants de la formation. |

<div class="admonition note" markdown>
<p class="admonition-title"><strong>Budget AWS Academy : 50 $ pour toute la formation</strong></p>

`bootstrap` (`t3.large`, environ 0,08 $/h) et les 3 nœuds du cluster sont facturés tant qu'ils tournent : arrêtez-les chaque soir (étape 1 de l'exercice 4). CloudShell est gratuit.

</div>

---

## Exercice 1 : Ouvrir AWS CloudShell

### Étape 1 : Démarrer le Learner Lab

1. Sur **AWS Academy**, ouvrez le cours **AWS Academy Learner Lab** → **Modules** → **Launch AWS Academy Learner Lab**.

    ![AWS Academy : Modules puis Launch AWS Academy Learner Lab](../01-Installation-Cluster/img/aws-academy-modules.png)

2. Cliquez sur **Start Lab** et attendez que le voyant passe au **vert**.

    ![Voyant vert Ready](../01-Installation-Cluster/img/img_1.png)

3. Cliquez sur **AWS**, le lien à gauche du voyant : la **console AWS** s'ouvre dans un nouvel onglet.

### Étape 2 : Ouvrir CloudShell

1. En haut à droite de la console, vérifiez la région : **N. Virginia** (`us-east-1`). Sinon, sélectionnez-la.
2. Cliquez sur l'icône **CloudShell** (`>_`) de la barre du haut, ou tapez « CloudShell » dans la barre de recherche. Un terminal s'ouvre en bas de la page après quelques secondes.
3. Vérifiez qu'il est connecté à votre compte du Learner Lab :

**AWS CloudShell**

```bash
aws sts get-caller-identity --query Arn --output text
```

Résultat attendu : une ligne qui contient `voclabs` (ou `LabRole`).

<div class="admonition tip" markdown>
<p class="admonition-title"><strong>Copier-coller dans CloudShell</strong></p>

Collez avec `Ctrl+Maj+V` (ou clic droit → **Coller**). Pour une commande de plusieurs lignes, CloudShell demande une confirmation : cliquez sur **Paste**.

</div>

---

## Exercice 2 : Le cluster multi-nœuds Kubeadm avec `bootstrap`

### Étape 1 : Lancer `bootstrap` et la création du cluster

**AWS CloudShell**

```bash
( eval "$(aws configure export-credentials --format env)" && \
  printf '[default]\naws_access_key_id = %s\naws_secret_access_key = %s\naws_session_token = %s\n' \
  "$AWS_ACCESS_KEY_ID" "$AWS_SECRET_ACCESS_KEY" "$AWS_SESSION_TOKEN" > ~/.bootstrap-credentials ) && \
curl -fsSL https://raw.githubusercontent.com/Rym28/Formation-Kubernetes---Doussou/main/labs/01-Installation-Cluster/scripts/launch-bootstrap.sh | AWS_SHARED_CREDENTIALS_FILE=~/.bootstrap-credentials bash
```

Les trois premières lignes copient les identifiants de CloudShell dans le fichier `~/.bootstrap-credentials` : aucune clé à recopier. La dernière lance le **lanceur de l'Atelier 01**, qui lit ce fichier. En deux minutes environ, il :

1. crée le groupe de sécurité `bootstrap-sg` (SSH) ;
2. lance l'instance `bootstrap` (Ubuntu 24.04, `t3.large`, 30 Gio, rôle IAM **`LabInstanceProfile`**) et lui attribue une **adresse IP fixe** (Elastic IP) ;
3. crée la clé SSH de CloudShell (`~/.ssh/bootstrap_ed25519`), l'autorise sur `bootstrap` et ajoute le raccourci **`bootstrap`** à `~/.ssh/config` ;
4. affiche le journal d'installation de l'instance (étape 2).

Le lanceur a été écrit pour l'Atelier 01 : quand il affiche « `ssh bootstrap` fonctionne depuis votre poste », comprenez « depuis CloudShell ».

Vous pilotez ensuite `bootstrap` avec `ssh`, depuis CloudShell, sans PEM ni mot de passe :

| Commande **AWS CloudShell** | Effet |
| :--- | :--- |
| `ssh bootstrap` | Ouvre un terminal sur `bootstrap` (sortie : `exit`) |
| `ssh bootstrap <commande>` | Exécute une commande sur `bootstrap`, par exemple `ssh bootstrap kubectl get nodes` |

<div class="admonition tip" markdown>
<p class="admonition-title"><strong>Commande relançable</strong></p>

Si `bootstrap` existe déjà, le lanceur la redémarre au lieu d'en créer une seconde : c'est aussi la commande du matin. Le fichier d'identifiants est régénéré à chaque lancement.

</div>

<details class="tip" markdown>
<summary><strong>Indice : le lanceur échoue</strong></summary>

* « AWS refuse les identifiants » : la session du Learner Lab est arrêtée ou expirée. Relancez **Start Lab**, rouvrez la console et CloudShell (exercice 1), puis relancez la commande.
* `export-credentials` inconnu : l'AWS CLI de CloudShell est trop ancienne. Menu **Actions** → **Restart**, puis relancez la commande.
* Type d'instance refusé : remplacez la fin de la commande, `| AWS_SHARED_CREDENTIALS_FILE=~/.bootstrap-credentials bash`, par `| AWS_SHARED_CREDENTIALS_FILE=~/.bootstrap-credentials bash -s -- --type t3.medium`.

</details>

### Étape 2 : Suivre l'installation

Le lanceur affiche déjà le journal. Comptez 3 minutes pour les outils, puis environ 10 minutes pour le cluster. L'installation est finie à la ligne :

```text
==> Instance bootstrap prête. Journal complet : /var/log/bootstrap-ec2.log
```

<div class="admonition warning" markdown>
<p class="admonition-title"><strong>CloudShell se ferme après 20 à 30 minutes d'inactivité</strong></p>

L'installation continue sur `bootstrap`. Rouvrez CloudShell (icône `>_`) et reprenez le suivi (`Ctrl+C` pour en sortir) :

**AWS CloudShell**

```bash
ssh bootstrap sudo tail -n 30 -f /var/log/bootstrap-ec2.log
```

Votre dossier personnel de CloudShell (clé SSH, raccourci `ssh bootstrap`) est conservé d'une session à l'autre, **dans la même région**.

</div>

<details class="tip" markdown>
<summary><strong>Indice : <code>ssh bootstrap</code> ne répond pas</strong></summary>

* `Could not resolve hostname bootstrap` : le raccourci n'existe pas dans ce CloudShell (autre région que `us-east-1`, ou CloudShell réinitialisé) ; relancez la commande de l'étape 1.
* `Permission denied (publickey)` : relancez la commande de l'étape 1, qui réautorise la clé de CloudShell.
* `Connection timed out` : `bootstrap` est arrêtée ; relancez la commande de l'étape 1.

</details>

### Étape 3 : Vérifier les outils et le cluster

**AWS CloudShell**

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
| Raccordement des Workers | `sudo kubeadm join <IP_PRIVEE_CONTROL>:6443 --token … --discovery-token-ca-cert-hash sha256:…` | Les 2 workers |
| Composants de la formation | `setup-addons.sh` (StorageClass `local-path`, Helm, alias `k`) | `k8s-control` |
| Kubeconfig | Copie de `/etc/kubernetes/admin.conf` dans `~/.kube/config` | `bootstrap` |

Le script est relançable : chaque étape déjà faite est sautée.

</details>

<details class="tip" markdown>
<summary><strong>Indice : le journal affiche « La création du cluster a échoué »</strong></summary>

Relancez la création : `ssh bootstrap cluster-create`. Elle reprend là où elle s'est arrêtée. Si l'erreur mentionne `InvalidGroup.Duplicate`, suivez l'indice du même nom à l'étape 5 de l'exercice 2 de l'Atelier 01, en tapant ses commandes dans le terminal `bootstrap`.

</details>

---

## Exercice 3 : Travailler sur le cluster

### Étape 1 : Ouvrir le terminal `bootstrap`

**AWS CloudShell**

```bash
ssh bootstrap
```

Le prompt devient `ubuntu@bootstrap`. Tout y est prêt : `kubectl` et `helm` pointent sur le cluster, le dépôt de la formation est dans `~/formation`, et le raccourci `~/labs/` mène aux énoncés et aux manifests. `exit` vous ramène dans CloudShell.

**Terminal `bootstrap`**

```bash
kubectl get nodes
ls ~/labs/
```

Aux ateliers suivants, suivez l'**Option B** des énoncés, mais **restez sur `bootstrap`** au lieu de vous connecter à `k8s-control` : `~/labs/` y existe aussi. Ignorez les commandes `$env:KUBECONFIG` / `export KUBECONFIG` de l'Option A.

<div class="admonition info" markdown>
<p class="admonition-title"><strong>Le dépôt <code>~/formation</code> est un clone Git</strong></p>

Il est mis à jour automatiquement (`git pull`) chaque fois que la commande de lancement redémarre `bootstrap`, le matin. Pour récupérer une mise à jour en cours de journée, dans le terminal `bootstrap` : `cd ~/formation && git pull`. Si `git pull` refuse à cause de vos modifications, `git status` les liste ; `git stash` les met de côté le temps de la mise à jour, `git stash pop` les remet.

</div>

<div class="admonition tip" markdown>
<p class="admonition-title"><strong>Modifier un fichier YAML</strong></p>

Dans le terminal `bootstrap`, ouvrez le fichier avec `nano fichier.yaml`, enregistrez avec `Ctrl+O` puis `Entrée`, et quittez avec `Ctrl+X`.

</div>

### Étape 2 : Ouvrir une application dans votre navigateur

Les NodePorts du cluster (`30088`, `30300`…) sont ouverts sur Internet. Affichez les IP publiques des nœuds :

**AWS CloudShell**

```bash
aws ec2 describe-instances --filters Name=tag:Name,Values=k8s-control,k8s-worker-1,k8s-worker-2 Name=instance-state-name,Values=running --query "Reservations[].Instances[].[Tags[?Key=='Name']|[0].Value,PublicIpAddress]" --output table
```

Ouvrez ensuite `http://<IP publique d'un nœud>:<NodePort>` dans votre navigateur, par exemple `http://<IP>:30088` pour le frontend des ateliers 04 à 07.

<div class="admonition note" markdown>
<p class="admonition-title"><strong>Pas de <code>kubectl port-forward</code> vers votre navigateur</strong></p>

Un tunnel `kubectl port-forward` lancé sur `bootstrap` s'ouvre sur `bootstrap`, pas sur votre poste. Quand un énoncé en propose un, passez par un NodePort, ou par le chemin de secours de l'étape 3.

</div>

### Étape 3 : Secours si le NodePort est bloqué

La page ne s'ouvre pas (délai dépassé) alors que l'application fonctionne ? Vérifiez d'abord que le problème vient bien de votre réseau : depuis CloudShell, la page répond.

**AWS CloudShell**

```bash
curl -s -o /dev/null -w "%{http_code}\n" http://<IP publique d'un nœud>:30088
```

Résultat attendu : `200`. Le cluster est en bon état : c'est le réseau de votre entreprise qui bloque les ports `30000-32767`. Faites alors passer l'application par le port **80**, le port web standard, presque toujours autorisé, sur l'adresse fixe de `bootstrap`.

1. Ouvrez le port 80 de `bootstrap` (une seule fois) et affichez son adresse :

    **AWS CloudShell**

    ```bash
    aws ec2 authorize-security-group-ingress --group-name bootstrap-sg --protocol tcp --port 80 --cidr 0.0.0.0/0
    aws ec2 describe-instances --filters Name=tag:Name,Values=bootstrap Name=instance-state-name,Values=running --query "Reservations[0].Instances[0].PublicIpAddress" --output text
    ```

    *Si la première commande répond `InvalidPermission.Duplicate`, le port est déjà ouvert : continuez.*

2. Lancez le tunnel vers le Service, sur le port 80 de `bootstrap`, et **laissez le terminal ouvert**. Regardez votre prompt pour choisir la bonne commande :

    **AWS CloudShell** (prompt `cloudshell-user@…`)

    ```bash
    ssh -t bootstrap sudo kubectl --kubeconfig /home/ubuntu/.kube/config port-forward --address 0.0.0.0 -n campus-dev svc/campus-frontend-svc 80:80
    ```

    **Terminal `bootstrap`** (prompt `ubuntu@bootstrap:~$`, vous y êtes déjà : pas de `ssh`)

    ```bash
    sudo kubectl --kubeconfig /home/ubuntu/.kube/config port-forward --address 0.0.0.0 -n campus-dev svc/campus-frontend-svc 80:80
    ```

    Résultat attendu (le terminal reste occupé tant que le tunnel est ouvert) :

    ```text
    Forwarding from 0.0.0.0:80 -> 80
    ```

    | Partie de la commande | Rôle |
    | :--- | :--- |
    | `sudo` | Seul root peut écouter sur un port inférieur à 1024, comme le port 80. |
    | `--kubeconfig /home/ubuntu/.kube/config` | Avec `sudo`, `kubectl` tourne en root et ne trouve plus votre configuration : on lui donne son chemin. |
    | `port-forward` | Ouvre un tunnel vers le Service, à travers l'API Server. |
    | `--address 0.0.0.0` | Le tunnel accepte les connexions venues d'Internet, et pas seulement celles de `bootstrap` lui-même. |
    | `-n campus-dev svc/campus-frontend-svc` | Le namespace et le Service visés. |
    | `80:80` | Port de `bootstrap` : port du Service. Le port s'écrit **à la fin**, jamais en option (`-80` est refusé). |

3. Ouvrez `http://<IP de bootstrap>` dans votre navigateur (sans numéro de port). `Ctrl+C` ferme le tunnel.

| Application | Fin de la commande de l'étape 2 |
| :--- | :--- |
| Frontend du portail (ateliers 04 à 07) | `-n campus-dev svc/campus-frontend-svc 80:80` |
| Portail installé par Helm (atelier 08) | `-n campus-helm svc/campus-frontend-svc 80:80` |
| Grafana (atelier 06) | `-n monitoring svc/grafana 80:3000` |

<div class="admonition warning" markdown>
<p class="admonition-title"><strong>Un seul tunnel à la fois, à fermer après usage</strong></p>

Le port 80 ne sert qu'une application à la fois : fermez le tunnel (`Ctrl+C`) avant d'en ouvrir un autre. Le tunnel s'arrête aussi quand CloudShell se ferme pour inactivité : relancez la commande. En fin de formation, refermez le port :

**AWS CloudShell**

```bash
aws ec2 revoke-security-group-ingress --group-name bootstrap-sg --protocol tcp --port 80 --cidr 0.0.0.0/0
```

</div>

<details class="tip" markdown>
<summary><strong>Indice : le tunnel ne répond pas</strong></summary>

* `unknown shorthand flag` : une option est mal écrite, par exemple `-80`. Copiez la commande de l'étape 2 telle quelle : le port se donne à la fin, sous la forme `80:80`.
* `ssh: Could not resolve hostname bootstrap` : vous avez lancé la commande **AWS CloudShell** alors que vous êtes déjà dans le terminal `bootstrap`. Prenez la commande **Terminal `bootstrap`**, sans `ssh`.
* `bind: permission denied` ou `unable to listen on port 80` : `sudo` manque au début de la commande.
* `The connection to the server localhost:8080 was refused` : `--kubeconfig /home/ubuntu/.kube/config` manque après `sudo kubectl`.
* `address already in use` : un tunnel occupe déjà le port 80 ; fermez-le avec `Ctrl+C` dans son terminal (ou `sudo pkill -f "port-forward"` dans le terminal `bootstrap`).
* `Error from server (NotFound)` : le Service n'existe pas encore dans ce namespace ; vérifiez avec `kubectl get svc -A` (terminal `bootstrap`).
* La page ne s'ouvre toujours pas : vérifiez que l'adresse commence par `http://` (et non `https://`) et qu'elle est bien celle de `bootstrap`, pas celle d'un nœud.
* Le port 80 est lui aussi bloqué : seul un autre réseau (partage de connexion du téléphone) permet alors d'afficher les pages.

</details>

---

## Exercice 4 : Maîtriser le budget

### Étape 1 : Arrêter, reprendre, supprimer

| Moment | Commande **AWS CloudShell** |
| :--- | :--- |
| **Le soir** | `ssh bootstrap cluster-stop --all` (arrête les 3 nœuds, puis `bootstrap` une minute plus tard) |
| **Le matin** | Section « Reprendre le travail » à la fin de l'atelier |
| **Fin de formation** | 1. `ssh bootstrap cluster-destroy -y` (supprime les 3 nœuds) ; 2. la commande ci-dessous (supprime `bootstrap`, son adresse IP fixe et `bootstrap-sg`) |

**AWS CloudShell**

```bash
( eval "$(aws configure export-credentials --format env)" && \
  printf '[default]\naws_access_key_id = %s\naws_secret_access_key = %s\naws_session_token = %s\n' \
  "$AWS_ACCESS_KEY_ID" "$AWS_SECRET_ACCESS_KEY" "$AWS_SESSION_TOKEN" > ~/.bootstrap-credentials ) && \
curl -fsSL https://raw.githubusercontent.com/Rym28/Formation-Kubernetes---Doussou/main/labs/01-Installation-Cluster/scripts/launch-bootstrap.sh | AWS_SHARED_CREDENTIALS_FILE=~/.bootstrap-credentials bash -s -- --destroy
```

<div class="admonition warning" markdown>
<p class="admonition-title"><strong>Ne supprimez pas <code>bootstrap</code> avant le cluster</strong></p>

L'état Terraform du cluster (`terraform.tfstate`) et la clé SSH des nœuds sont sur le disque de `bootstrap`. L'arrêter les conserve ; la **résilier** les supprime, et les 3 nœuds ne peuvent plus être supprimés par `cluster-destroy`.

</div>

---

## Critères de Validation (Checklist)

- [ ] Dans CloudShell, `aws sts get-caller-identity --query Arn --output text` contient `voclabs` ou `LabRole`.
- [ ] Dans CloudShell, `ssh bootstrap kubectl get nodes` affiche `k8s-control`, `k8s-worker-1` et `k8s-worker-2` à l'état `Ready`.
- [ ] Dans CloudShell, `ssh bootstrap kubectl get pods -n calico-system` : tous les pods `calico-node` sont `Running`.
- [ ] Dans CloudShell, `ssh bootstrap kubectl get storageclass` affiche `local-path (default)`.
- [ ] Dans le terminal `bootstrap`, `ls ~/labs/` liste les dossiers des ateliers.

---

## Reprendre le travail : chaque matin ou après expiration de la session AWS Academy

La session du Learner Lab dure 4 heures. Quand elle expire, ou le matin après `ssh bootstrap cluster-stop --all`, vos instances, leurs disques et tout le cluster sont conservés. Ne recréez rien : les commandes ci-dessous ne font que redémarrer ce qui est arrêté.

### Étape 1 : Redémarrer le Learner Lab et CloudShell

**Start Lab**, voyant **vert**, lien **AWS**, puis CloudShell en région `us-east-1` (exercice 1).

### Étape 2 : Redémarrer `bootstrap`

Relancez la commande de l'étape 1 de l'exercice 2, sans rien changer. Résultat attendu : `bootstrap existe déjà (…) : redémarrage`, puis `Dépôt ~/formation de bootstrap mis à jour (git pull)`.

### Étape 3 : Redémarrer les nœuds du cluster

**AWS CloudShell**

```bash
ssh bootstrap cluster-create
```

Le script redémarre les 3 nœuds arrêtés et saute les étapes déjà faites : comptez 2 à 3 minutes. Résultat attendu : `Cluster prêt`. Vérifiez ensuite avec `ssh bootstrap kubectl get nodes` : vos objets des ateliers précédents sont toujours en place.

<details class="tip" markdown>
<summary><strong>Indice : la reprise échoue</strong></summary>

* **« AWS refuse les identifiants »** : la session n'est pas démarrée. Refaites l'étape 1, puis l'étape 2.
* **Nœuds `NotReady` après 5 minutes** : `ssh bootstrap kubectl get pods -n calico-system`, puis relancez `ssh bootstrap cluster-create`.
* **`Could not resolve hostname bootstrap`** : CloudShell est ouvert dans une autre région que `us-east-1`.

</details>

---

👉 Rendez-vous à l'[Atelier 02 : Les Pods](../02-Les%20Pods/README.md).
