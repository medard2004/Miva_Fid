# Guide de Formation : Première Mise en Ligne & Architecture Cloud
> **Projet :** MivaFid (Flutter Web/Mobile + Laravel API + Reverb + Queues)  
> **Auteur :** Antigravity AI  
> **Budget mensuel estimé :** ~4,50 € / mois (1 Nom de domaine + 1 VPS Hetzner CX22)  
> **Fichiers PDF générés :** `docs/Guide_Mise_En_Ligne_MivaFid.pdf` et `MivaFid-doc/Guide_Mise_En_Ligne_MivaFid.pdf`

---

## Sommaire
1. [Introduction & Vue d'Ensemble](#1-introduction--vue-densemble)
2. [Le Dictionnaire Vulgarisé du Déploiement](#2-le-dictionnaire-vulgarisé-du-déploiement)
3. [Cloudflare : Le Cerveau & Bouclier de ton Domaine](#3-cloudflare--le-cerveau--bouclier-de-ton-domaine)
4. [Hetzner & Coolify : Ton Heroku Privé à 4 € / mois](#4-hetzner--coolify--ton-heroku-privé-à-4--mois)
5. [La Base de Données : Pourquoi sur le VPS au Lancement ?](#5-la-base-de-données--pourquoi-sur-le-vps-au-lancement)
6. [Feuille de Route : Les 7 Étapes Pratiques](#6-feuille-de-route--les-7-étapes-pratiques)
7. [Checklist de Sécurité & Mise en Production](#7-checklist-de-sécurité--mise-en-production)

---

## 1. Introduction & Vue d'Ensemble

Mettre une application en ligne pour la première fois peut sembler impressionnant. On entend parler d'adresses IP, de DNS, de SSL/TLS, de Reverse Proxy, de Workers et de WebSockets. Pourtant, le principe fondamental d'Internet est simple : **connecter des utilisateurs qui font des requêtes à des machines qui leur répondent.**

Pour **MivaFid**, ton projet s'articule autour de 4 éléments clés :
1. **Frontend 1 (Landing Page) & Frontend 2 (App Web / Client Flutter) :**  
   Fichiers statiques (HTML/CSS/JS/Flutter Web). Ils ne nécessitent pas de serveur d'exécution lourd. Hébergement parfait et gratuit sur **Vercel**.
2. **Backend API (`restaurant-loyalty-api` en Laravel) :**  
   Exécute la logique métier, la gestion des QR codes, les points de fidélité et l'authentification.
3. **Temps Réel & Tâches de Fond (Laravel Reverb & Queues) :**  
   Reverb maintient des connexions WebSockets persistantes pour notifier instantanément les commerçants lors des scans. Les Queues gèrent l'envoi asynchrone des push Firebase et des emails sans ralentir l'API.
4. **Base de Données (PostgreSQL ou MySQL) :**  
   Stocke les commerçants, clients, cartes de fidélité et transactions.

### Le Schéma d'Architecture Global

```
                                [ Utilisateurs Finaux ]
                         (Navigateur Web, Apps Flutter iOS / Android)
                                           │
                                           ▼ (Requêtes HTTPS)
                                [ 🛡️ CLOUDFLARE ]
                    (Gestionnaire DNS, SSL Gratuit, CDN & Anti-DDoS)
                                           │
                    ┌──────────────────────┴──────────────────────┐
                    │                                             │
                    ▼                                             ▼
            [ ▲ VERCEL ]                              [ 🏢 VPS HETZNER (CX22) ]
        (Hébergement Statique)                        (Géré avec COOLIFY ~4€/m)
   ┌────────────────────────────────┐            ┌────────────────────────────────┐
   │ • mivafid.com (Landing Page)   │            │ • api.mivafid.com (Laravel API)│
   │ • app.mivafid.com (Flutter Web)│            │ • ws.mivafid.com (Reverb WS)   │
   └────────────────────────────────┘            │ • Workers Queue (FCM Push)     │
                                                 │ • Base de Données (PostgreSQL) │
                                                 └────────────────────────────────┘
```

---

## 2. Le Dictionnaire Vulgarisé du Déploiement

### 1. L'Adresse IP (L'adresse postale de la machine)
Chaque machine connectée à Internet possède un identifiant unique (ex: `159.69.120.45`). C'est l'adresse physique que les ordinateurs utilisent pour se trouver.

### 2. Le DNS (L'annuaire universel d'Internet)
Comme les humains retiennent mal les suites de chiffres, le **Domain Name System (DNS)** fait le lien entre un nom lisible et une adresse IP.
* **Enregistrement A (Address) :** Fait pointer un nom vers une **adresse IP**.  
  *Exemple :* `api.mivafid.com ➔ 159.69.120.45`
* **Enregistrement CNAME (Canonical Name) :** Fait pointer un nom vers un **autre nom**.  
  *Exemple :* `app.mivafid.com ➔ cname.vercel-dns.com` (Idéal pour Vercel).
* **Enregistrement TXT :** Contient du texte brut pour vérifier que vous êtes bien le propriétaire du domaine (Google Search Console, Firebase, etc.).

### 3. Les Sous-domaines (Pourquoi un seul domaine suffit)
Quand vous achetez `mivafid.com`, vous possédez **le domaine principal ET tous ses préfixes possibles**. Vous n'avez pas besoin d'acheter un deuxième domaine :
* `mivafid.com` ➔ Landing page (sur Vercel)
* `app.mivafid.com` ➔ Application client Flutter Web (sur Vercel)
* `pro.mivafid.com` ➔ Dashboard restaurateur (sur Vercel ou VPS)
* `api.mivafid.com` ➔ API Laravel (sur Hetzner)

### 4. SSL / TLS et HTTPS (Le cadenas de sécurité)
HTTP transmet les données en clair. **HTTPS** chiffre les échanges avec un certificat de sécurité (délivré gratuitement par Let's Encrypt ou Cloudflare).

### 5. Le Reverse Proxy (Le concierge du serveur)
Sur un serveur, plusieurs applications cohabitent (Laravel sur le port 8000, Reverb sur le 8080, Coolify sur le 8000). Le **Reverse Proxy** (Nginx / Traefik) intercepte les requêtes arrivant sur les ports publics 80 et 443 et les redirige vers le bon service interne.

### 6. Daemon & Worker vs Requête HTTP Classique
* Une requête HTTP classique est **éphémère** : l'utilisateur demande une page, Laravel s'exécute en 50 ms, renvoie la réponse et s'éteint.
* **Laravel Reverb (WebSockets)** et **Queue Workers** sont des **Daemons** : ils doivent tourner **en continu 24h/24** en mémoire vive pour écouter les connexions entrantes et vider les files d'attente.

---

## 3. Cloudflare : Le Cerveau & Bouclier de ton Domaine

### C'est quoi concrètement ?
Cloudflare est un réseau mondial intermédiaire entre tes utilisateurs et tes serveurs.

### Ses atouts majeurs (100% Gratuit) :
1. **Protection anti-DDoS :** Bloque les attaques malveillantes avant qu'elles n'atteignent ton VPS.
2. **Certificats SSL Universels :** Activation HTTPS en un clic sans configuration compliquée.
3. **CDN (Content Delivery Network) :** Cache mondial pour charger tes assets et images instantanément.
4. **Masquage d'IP :** Protège l'adresse IP réelle de ton serveur Hetzner contre les scans de vulnérabilités.

### Le concept fondamental : Nuage Orange vs Nuage Gris
* 🟠 **Nuage Orange (Proxied) :** Le trafic passe par Cloudflare. La sécurité, le cache et la protection DDoS sont actifs. *(À activer pour ta Landing page, ton App Vercel et ton API Laravel).*
* ⚪ **Nuage Gris (DNS Only) :** Le trafic contourne le proxy et va directement à l'IP. Nécessaire pour les protocoles réseau non-HTTP (SSH, ports non standards).

### Tableau DNS à configurer dans Cloudflare pour MivaFid :
| Type | Nom | Cible | Proxy | Utilisation |
| :--- | :--- | :--- | :--- | :--- |
| `CNAME` | `@` (racine) | `cname.vercel-dns.com` | 🟠 Orange | Landing Page (Projet Vercel 1) |
| `CNAME` | `www` | `cname.vercel-dns.com` | 🟠 Orange | Redirection www |
| `CNAME` | `app` | `cname.vercel-dns.com` | 🟠 Orange | Flutter Web / App (Projet Vercel 2) |
| `A` | `api` | `IP_HETZNER` | 🟠 Orange | API Laravel |
| `A` | `coolify` | `IP_HETZNER` | ⚪ Gris | Accès au dashboard Coolify |

---

## 4. Hetzner & Coolify : Ton Heroku Privé à 4 € / mois

### Pourquoi Hetzner Cloud ?
Pour seulement **~3,80 € / mois**, le VPS **Hetzner CX22** fournit :
* **2 cœurs vCPU**
* **4 Go de RAM**
* **40 Go de disque NVMe haute vitesse**
* **20 To de trafic réseau inclus**

### Pourquoi Coolify ?
Installer Nginx, PHP, MySQL, Certbot et Supervisor à la main peut être long et propice aux erreurs.  
**Coolify** est une plateforme open-source qui automatise tout :
* Déploiement automatique lors d'un `git push`.
* Gestion native des daemons (`php artisan reverb:start` et `php artisan queue:work`).
* Création en 1 clic d'une base de données PostgreSQL ou MySQL.
* Gestion automatique des certificats SSL Let's Encrypt.

### Commande d'installation sur le VPS Ubuntu 24.04 :
```bash
curl -fsSL https://cdn.coollabs.io/coolify/install.sh | bash
```
L'interface est accessible immédiatement sur `http://IP_DE_TON_SERVEUR:8000`.

---

## 5. La Base de Données : Pourquoi sur le VPS au Lancement ?

### Le piège des offres "Serverless" gratuites (Neon, Supabase)
1. **La Latence Réseau (30 à 80 ms) :**  
   Si Laravel est chez Hetzner (Allemagne) et la base chez Neon (AWS Irlande), chaque requête SQL subit un aller-retour Internet. Une page exécutant 10 requêtes prendra 500 ms de latence pure avant même de commencer à traiter les données.
2. **Le Cold Start (Mise en veille) :**  
   Les tiers gratuits s'endorment après quelques minutes d'inactivité. Le premier client qui scanne un QR code le matin subirait un temps d'attente de 3 à 5 secondes.

### Comparatif : Base sur VPS vs Cloud Managé
| Critère | Base sur le VPS Hetzner (Local) | Neon / Supabase Free |
| :--- | :--- | :--- |
| **Latence** | **< 0.5 ms** (Socket local / `127.0.0.1`) | 30 à 80 ms |
| **Coût additionnel** | **0 €** (Inclus dans les 4€ du VPS) | Gratuit avec quotas, puis 25$/mois |
| **Mise en veille** | **Aucune** (Active 24/7 en RAM) | Oui (après inactivité) |
| **Simplicité** | Gérée en 1 clic dans Coolify | Dashboard externe |

### Comment sécuriser les données à 0 € :
* Utiliser les sauvegardes automatiques de Coolify ou le package `spatie/laravel-backup`.
* Configurer une exportation quotidienne automatique vers un bucket **Cloudflare R2** (10 Go gratuits à vie).

---

## 6. Feuille de Route : Les 7 Étapes Pratiques

1. **Acheter le domaine unique :** Ex. `mivafid.com` (~9€/an chez Cloudflare, OVH ou Infomaniak).
2. **Configurer Cloudflare :** Changer les NameServers chez le registrar pour pointer vers Cloudflare.
3. **Commander le VPS Hetzner :** Créer un serveur CX22 (Ubuntu 24.04) dans la console Hetzner.
4. **Installer Coolify :** Exécuter la commande `curl -fsSL https://cdn.coollabs.io/coolify/install.sh | bash`.
5. **Déployer l'API Laravel & la Base :**  
   * Dans Coolify, créer une base PostgreSQL.
   * Lier le repo GitHub `restaurant-loyalty-api`.
   * Renseigner le `.env` de production.
   * Ajouter les daemons pour `reverb:start` et `queue:work`.
6. **Connecter les Frontends Vercel :**  
   * Landing page sur `mivafid.com` (CNAME vers `cname.vercel-dns.com`).
   * App Flutter Web sur `app.mivafid.com`.
7. **Tester le flux complet (Smoke Test) :**  
   * Vérifier le chargement HTTPS de la landing page.
   * Ouvrir l'application client.
   * Tester un scan QR et l'émission d'un événement WebSockets Reverb vers le dashboard commerçant.

---

## 7. Checklist de Sécurité & Mise en Production

| Point de Contrôle | Action Requise | Objectif |
| :--- | :--- | :--- |
| `APP_DEBUG=false` | Vérifier impérativement dans le `.env` de production. | Empêche l'affichage des identifiants et traces d'erreur aux utilisateurs. |
| `APP_ENV=production` | Configurer dans le `.env`. | Active le cache des routes, de la config et optimise les performances. |
| Clés Firebase JSON | Ne jamais pousser sur GitHub ; les renseigner en variable sécurisée sur Coolify. | Protège l'accès à Firebase Cloud Messaging. |
| Firewall Hetzner | N'ouvrir que les ports 22 (SSH), 80 (HTTP) et 443 (HTTPS). | Bloque les tentatives d'intrusion directe sur la base de données. |
| CORS Laravel | Restreindre aux seuls domaines `mivafid.com` et `app.mivafid.com`. | Empêche les requêtes non autorisées depuis des sites tiers. |
| Backups Automatisés | Programmer une sauvegarde chiffrée chaque nuit vers Cloudflare R2. | Garantit la restauration immédiate en cas d'incident. |
