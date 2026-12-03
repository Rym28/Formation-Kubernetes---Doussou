# Vue d'Ensemble des Travaux Pratiques

<div class="admonition note">
<p class="admonition-title">Parcours Pratique Progressif</p>
<p>Les ateliers pratiques suivent une progression : chacun ajoute une brique à l'application fil rouge <b>Campus Summer Portal</b>, de la création du cluster jusqu'à la sécurisation de la plateforme en production.</p>
</div>

<div class="admonition tip">
<p class="admonition-title">Des ateliers rejouables indépendamment</p>
<p>À partir de l'Atelier 03, chaque atelier commence par une <b>Étape 0</b> qui crée le namespace <code>campus-dev</code> s'il n'existe pas et applique les manifests de départ (<i>starter</i>). Vous pouvez donc reprendre un atelier sans avoir terminé les précédents, ou le recommencer de zéro avec l'encadré « Repartir de zéro ».</p>
</div>

---

## Comment utiliser les indices d'aide ?

Dans chaque atelier, vous trouverez des blocs d'indices progressifs pliables :

??? tip "Exemple d'indice interactif (Cliquez pour tester)"
    Bravo ! En cliquant sur cette boîte, vous découvrez des explications méthodologiques, des pistes de réflexion ou des commandes de secours pour vous débloquer de manière autonome.

---

## Parcours des Ateliers

### Jour 1 — Fondamentaux : Cluster, Pods & Déploiements

| Atelier | Titre de l'atelier | Concepts Clés Traités |
| :---: | :--- | :--- |
| **[Atelier 01](01-provisionnement-cluster.md)** | **Installation du Cluster** | Ex. 1 : cluster local Minikube. Ex. 2 : poste de travail EC2 `bootstrap` lancé depuis votre poste sans rien installer (`curl` et `ssh` du système, rôle IAM `LabInstanceProfile`), qui crée par script le cluster multi-nœuds Kubeadm (Terraform, `kubeadm init`/`join`, Calico, Helm) ; pilotage et budget avec `ssh bootstrap`. |
| **[Atelier 01bis](01bis-cluster-cloudshell.md)** | **Installation depuis AWS CloudShell** | Variante de l'Atelier 01 quand le poste ne permet rien (SSH bloqué, rien à installer) : même cluster Kubeadm, lancé et piloté uniquement depuis le navigateur avec AWS CloudShell et `ssh bootstrap`. |
| **[Atelier 02](02-pods-trois-briques.md)** | **Les Pods : les Trois Briques du Campus Summer Portal** | Manifest d'un Pod, cycle de vie, `describe`, `port-forward`, diagnostic d'une erreur classique, flux déclaratif `--dry-run=client`, `kubectl exec`, limites du pod isolé, pilotage graphique avec Lens (FreeLens). |
| **[Atelier 03](03-deploiements-resilience-rollback.md)** | **Déploiements — Résilience & Rollback** | Base PostgreSQL de développement, contrôleur `Deployment`, ReplicaSets, Self-healing, mise à l'échelle impérative et déclarative, RollingUpdate (`maxSurge`/`maxUnavailable`), historique des révisions et Rollback, tâches ponctuelles (`Job`) et planifiées (`CronJob`) : rapport des candidatures et sauvegarde de la base. |

---

### Jour 2 — Ressources : Services, Configuration, Stockage & Accès

| Atelier | Titre de l'atelier | Concepts Clés Traités |
| :---: | :--- | :--- |
| **[Atelier 04](04-reseau-services-dns.md)** | **Réseau, Services & Découverte DNS** | IP volatiles des pods, Service `ClusterIP` et Endpoints, découverte DNS, Service `NodePort` et ses 3 ports, accès depuis le navigateur. |
| **[Atelier 05](05-configuration-stockage-persistant.md)** | **Configuration & Stockage Persistant (PV / PVC / PostgreSQL)** | `ConfigMap` (literal/file), `Secret` encodé base64, `PersistentVolume` et `PersistentVolumeClaim`, PostgreSQL et crash-test de persistance SQL, `StorageClass` et provisionnement dynamique (sauvegardes planifiées conservées), `StatefulSet` et Service headless (bases de recette). |
| **[Atelier 07](07-securite-quotas-isolement-reseau.md)** | **Ressources & Accès — Quotas, LimitRange et RBAC** | LimitRange et ResourceQuota (réserver et plafonner les ressources de calcul), ServiceAccount, Role et RoleBinding, audit des droits avec `kubectl auth can-i`. |

---

### Jour 3 — Gestion, Supervision & Projet

| Atelier | Titre de l'atelier | Concepts Clés Traités |
| :---: | :--- | :--- |
| **[Atelier 06](06-exploitation-observabilite-debugging.md)** | **Exploitation, Observabilité & Reverse Debugging** | `kubectl logs` et événements, `kubectl exec`, méthode de dépannage (`CrashLoopBackOff`, `OOMKilled`), Node Problem Detector et `cordon`, Metrics Server, Prometheus et Grafana. |
| **[Atelier 08](08-helm.md)** | **Helm — Packager et livrer le Campus Summer Portal** | Structure d'un chart (`Chart.yaml`, `values.yaml`, `templates/`), `helm template`, release, `helm install` / `upgrade` / `rollback` / `uninstall`, fichier de valeurs. |
| **[Atelier 09](09-projet-recapitulatif.md)** | **Projet Récapitulatif — Le Campus Summer Portal en production** | Déploiement autonome en binôme dans `campus-prod` : socle (Secret, ConfigMap, quotas), base persistante, API fournie, NodePort, sauvegarde planifiée, auto-évaluation et crash-test. |
| **[Atelier 10](10-kustomize.md)** | **Kustomize — Une base, trois environnements (bonus)** | Base et overlays `dev`, `staging`, `prod`, patches, `kubectl kustomize`, `kubectl apply -k`. Facultatif, 45 min. |

---

## Prérequis Techniques
Consultez le [Guide d'installation de l'environnement](../setup-environnement.md) avant de démarrer le premier atelier.

En cas d'indisponibilité de la session AWS, les ateliers à partir du 03 peuvent être réalisés en secours sur **Minikube** : chaque atelier signale les étapes qui diffèrent.
