# Support de Cours et Ateliers pratiques

Cette page rassemble les supports de la **partie cours** de la formation **Kubernetes**. Ils complètent les ateliers pratiques et préparent l'[évaluation des acquis](evaluation.md).

<div class="admonition info" markdown>
<p class="admonition-title"><strong>Comment utiliser ces supports</strong></p>

Le support de présentation reprend les apports théoriques du formateur (environ 30 % du temps de formation). Les fiches PDF des ateliers sont la version imprimable des énoncés publiés dans l'onglet **Ateliers Pratiques**.

</div>

---

## Support de présentation

Le support de cours **Kubernetes — XW335** (152 diapositives) est consultable en lecture seule ci-dessous. Naviguez avec les boutons ou les flèches du clavier (cliquez d'abord sur la visionneuse).

[:material-file-pdf-box: Télécharger le support de cours (PDF)](assets/XW335_Kubernetes_Support-Cours.pdf){ .md-button .md-button--primary }
<div id="slide-viewer" class="slide-viewer" tabindex="0" data-total="152" data-base="../assets/slides/">
  <div class="sv-stage"><img class="sv-img" src="../assets/slides/slide-001.webp" alt="Diapositive 1" draggable="false"></div>
  <div class="sv-bar">
    <button type="button" class="sv-first md-button" title="Première diapositive">⏮</button>
    <button type="button" class="sv-prev md-button" title="Précédente">◀</button>
    <span class="sv-count"><input class="sv-input" type="number" min="1" value="1" aria-label="Numéro de diapositive"> / <span class="sv-total">152</span></span>
    <button type="button" class="sv-next md-button" title="Suivante">▶</button>
    <button type="button" class="sv-full md-button" title="Plein écran">⛶</button>
  </div>
</div>

---

## Plan du cours

Le cours suit les 5 modules du [programme officiel](https://www.doussou-formation.com/formation/formation-kubernetes/). Le tableau indique les ateliers qui mettent chaque module en pratique.

| # | Module | Notions abordées | Mise en pratique |
| :---: | :--- | :--- | :--- |
| 1 | **Introduction et concepts fondamentaux** | Conteneurisation ; principes et architecture de Kubernetes ; CLI et API ; PODs ; surveillance d'un cluster ; analyse et création de ressources | [Atelier 01](labs/01-provisionnement-cluster.md), [Atelier 02](labs/02-pods-trois-briques.md) |
| 2 | **Découverte des ressources Kubernetes** | Images de conteneurs ; déploiements (ReplicaSet, StatefulSet) ; Services ; applications à court et long terme ; résolution des problèmes de conteneurs et de PODs | [Atelier 03](labs/03-deploiements-resilience-rollback.md), [Atelier 04](labs/04-reseau-services-dns.md), [Atelier 06](labs/06-exploitation-observabilite-debugging.md) |
| 3 | **Approfondissement et notions avancées** | Réservation et limitation des ressources de calcul ; mises à jour ; externalisation des configurations ; PV et PVC ; classes de stockage ; introduction à Helm | [Atelier 03](labs/03-deploiements-resilience-rollback.md), [Atelier 05](labs/05-configuration-stockage-persistant.md), [Atelier 07](labs/07-securite-quotas-isolement-reseau.md) |
| 4 | **Outils de gestion et supervision** | Interface web Kubernetes ; création d'un cluster ; gestion des utilisateurs et des accès ; supervision avec Prometheus et Grafana | [Atelier 01](labs/01-provisionnement-cluster.md), [Atelier 06](labs/06-exploitation-observabilite-debugging.md), [Atelier 07](labs/07-securite-quotas-isolement-reseau.md) |
| 5 | **Révision et projet pratique** | Projet récapitulatif ; mise en pratique sur un cas réel | Projet fil rouge *Campus Summer Portal* |

---

## Fiches PDF des ateliers

| Atelier | Fiche PDF |
| :--- | :---: |
| Atelier 01 : Installation du Cluster | [:material-file-pdf-box: PDF](https://github.com/Rym28/Formation-Kubernetes---Doussou/raw/main/labs/01-Installation-Cluster/Atelier-01-Installation-Cluster.pdf) |
| Atelier 01bis : Installation depuis AWS CloudShell | [:material-file-pdf-box: PDF](https://github.com/Rym28/Formation-Kubernetes---Doussou/raw/main/labs/01bis-Installation-Cluster-CloudShell/Atelier-01bis-Installation-Cluster-CloudShell.pdf) |
| Atelier 02 : Les Pods | [:material-file-pdf-box: PDF](https://github.com/Rym28/Formation-Kubernetes---Doussou/raw/main/labs/02-Les%20Pods/Atelier-02-Les-Pods.pdf) |
| Atelier 03 : Déploiements — Résilience & Rollback | [:material-file-pdf-box: PDF](https://github.com/Rym28/Formation-Kubernetes---Doussou/raw/main/labs/03-Les%20Deploiements%20%26%20Scheduling/Atelier-03-Les-Deploiements-Scheduling.pdf) |
| Atelier 04 : Réseau, Services & Découverte DNS | [:material-file-pdf-box: PDF](https://github.com/Rym28/Formation-Kubernetes---Doussou/raw/main/labs/04-Les%20Services/Atelier-04-Les-Services.pdf) |
| Atelier 05 : Configuration & Stockage Persistant | [:material-file-pdf-box: PDF](https://github.com/Rym28/Formation-Kubernetes---Doussou/raw/main/labs/05-Les%20Volumes/Atelier-05-Les-Volumes.pdf) |
| Atelier 06 : Exploitation, Observabilité & Reverse Debugging | [:material-file-pdf-box: PDF](https://github.com/Rym28/Formation-Kubernetes---Doussou/raw/main/labs/06-Administration%20%26%20Supervision/Atelier-06-Administration-Supervision.pdf) |
| Atelier 07 : Ressources & Accès — Quotas, LimitRange et RBAC | [:material-file-pdf-box: PDF](https://github.com/Rym28/Formation-Kubernetes---Doussou/raw/main/labs/07-S%C3%A9curit%C3%A9%20Cluster/Atelier-07-Securite-Cluster.pdf) |
