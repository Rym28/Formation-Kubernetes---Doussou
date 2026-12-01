# Démonstration : architecture de Kubernetes

Démonstration du **chapitre 1** (module 1 du programme : *principes et architecture de Kubernetes*). En une dizaine de minutes, on retrouve chaque composant du plan de contrôle sur un vrai cluster, puis on suit le voyage d'un pod en arrêtant le scheduler.

| Version | Environnement | Durée | Fiche |
| :--- | :--- | :---: | :--- |
| **Cluster AWS** | Cluster kubeadm à 3 nœuds de l'[Atelier 01](labs/01-provisionnement-cluster.md) | 10 min | [:material-web: Version HTML (boutons Copier)](assets/demo/XW335_Demo_Architecture_AWS.html){ .md-button .md-button--primary } [:material-file-pdf-box: PDF](assets/demo/XW335_Demo_Architecture_AWS.pdf){ .md-button } |
| **Minikube** | Cluster local à 1 nœud sur le poste (Docker Desktop), sans compte AWS | 10 min | [:material-web: Version HTML (boutons Copier)](assets/demo/XW335_Demo_Architecture_Minikube.html){ .md-button .md-button--primary } [:material-file-pdf-box: PDF](assets/demo/XW335_Demo_Architecture_Minikube.pdf){ .md-button } |
| **KillerCoda** | Playground Kubernetes dans le navigateur, sans installation | 12 min | [:material-file-pdf-box: PDF](assets/demo/XW335_Demo_Architecture_KillerCoda.pdf){ .md-button } |

## Déroulé

1. **Les composants** : `kubectl get nodes`, puis les pods de `kube-system` (etcd, API Server, scheduler, controller-manager, calico, kube-proxy, coredns).
2. **etcd, la mémoire du cluster** : chaque pod est une clé `/registry/pods/…`.
3. **Panne du scheduler** : le manifeste statique retiré, un nouveau pod reste `Pending` sans nœud ; remis en place, le pod est placé et démarre.

<div class="admonition tip" markdown>
<p class="admonition-title"><strong>Refaire la démonstration vous-même</strong></p>

Sur votre cluster de l'Atelier 01, suivez la fiche AWS ; sur votre Minikube, la fiche Minikube (les commandes dans le nœud commencent par `minikube ssh --`). Remettez impérativement le scheduler en place à la fin : sans lui, plus aucun nouveau pod ne démarre.

</div>
