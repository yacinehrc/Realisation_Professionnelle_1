# Réalisation Professionnelle 1 — Breloque - Textile & Style

![Tableau de bord Breloque](./Images/26-breloque-tableau-de-bord.png)

> Application de **gestion des stocks** pour la boutique de vêtements **Breloque - Textile & Style**, réalisée dans le cadre du **BTS SIO option SLAM**.
>
> Elle se compose d'une **API REST en Dart** (Shelf + SQLite), sécurisée par jeton et couverte par **73 tests automatisés**, et d'un **tableau de bord d'administration en React** (Vite + React Router) qui consomme cette API.

---

## Sommaire

- [Introduction](#introduction)
- [Contenu du dépôt](#contenu-du-dépôt)
- [Architecture](#architecture)
- [Technologies utilisées](#technologies-utilisées)
- [Modèle relationnel](#modèle-relationnel)
- [Démarrage rapide](#démarrage-rapide)
- [Fonctionnalités](#fonctionnalités)
- [Sécurité](#sécurité)
- [Vérifications](#vérifications)
- [Difficultés rencontrées](#difficultés-rencontrées)
- [Perspectives d'évolution](#perspectives-dévolution)
- [Arborescence du dépôt](#arborescence-du-dépôt)
- [Projet lié](#projet-lié)
- [Conclusion](#conclusion)

---

## Introduction

La boutique **Breloque - Textile & Style** vend des vêtements déclinés en plusieurs tailles (T-shirts, sweats, pantalons, vestes). Le personnel a besoin d'un outil pour :

| Besoin | Réponse apportée |
| --- | --- |
| **Connaître l'état du stock** | Tableau de bord : nombre d'articles, pièces en stock, ruptures, stocks faibles |
| **Repérer les ruptures** | Lignes à surveiller mises en évidence (rouge : rupture, orange : sous le seuil d'alerte) |
| **Gérer le catalogue** | Création, modification et suppression des articles, catégories et tailles |
| **Ajuster les quantités** | Quantité et seuil d'alerte modifiables pour chaque article dans chaque taille |
| **Protéger les données** | Accès réservé au personnel connecté, mots de passe hachés, sessions limitées dans le temps |

Le projet est découpé en deux parties indépendantes, chacune dans son propre dossier : le **back-end** (API) et le **front-end** (tableau de bord).

---

## Contenu du dépôt

| Dossier | Contenu | Documentation |
| --- | --- | --- |
| [`01_API_Dart/`](./01_API_Dart/) | API REST en Dart (Shelf, SQLite, bcrypt), avec ses tests automatisés | [README de l'API](./01_API_Dart/README.md) |
| [`02_Dashboard_React/`](./02_Dashboard_React/) | Tableau de bord d'administration en React (Vite, React Router) | [README du tableau de bord](./02_Dashboard_React/README.md) |
| [`Images/`](./Images/) | Captures d'écran utilisées dans la documentation | — |

---

## Architecture

```
Navigateur ──► Tableau de bord React (Vite, port 5173)
                    │  fetch + en-tête « Authorization: Bearer <jeton> »
                    ▼
               API REST Dart / Shelf (port 8080)
                    │  requêtes SQL paramétrées
                    ▼
               Base SQLite (breloque.db)
```

| Flux | Source → Destination | Port |
| --- | --- | --- |
| Interface d'administration | Navigateur → serveur Vite | `5173/tcp` |
| Appels à l'API | Tableau de bord → API Dart | `8080/tcp` |
| Accès aux données | API Dart → fichier SQLite | — (fichier local) |

Le serveur HTTP est fourni par **Shelf** : aucun Apache ni Nginx n'est nécessaire pour faire tourner l'API. Par défaut, elle n'écoute que sur `127.0.0.1`. Les en-têtes **CORS** autorisent le tableau de bord, servi sur un autre port, à l'appeler.

---

## Technologies utilisées

| Outil | Version | Rôle |
| --- | --- | --- |
| **Dart** | 3.14 | Langage de l'API |
| **Shelf** + **shelf_router** | 1.4 / 1.1 | Serveur HTTP et routage |
| **SQLite** (paquet `sqlite3`) | 2.9 | Base de données |
| **bcrypt** | 1.2 | Hachage des mots de passe |
| **package:test** + **lints** | 1.25 / 6.0 | Tests automatisés et analyse statique |
| **React** + **React Router** | 19 / 7 | Tableau de bord d'administration |
| **Vite** | 8 | Serveur de développement et compilation |
| **ESLint** | 10 | Analyse statique du code JavaScript |

---

## Modèle relationnel

```
categorie  1 ──── n  article  1 ──── n  stock  n ──── 1  taille

utilisateur  1 ──── n  session
```

| Table | Contenu |
| --- | --- |
| `categorie` | T-shirt, Sweat, Pantalon, Veste |
| `taille` | XS, S, M, L, XL |
| `article` | Nom, description, prix, photo, catégorie |
| `stock` | Un article dans une taille : quantité et seuil d'alerte |
| `utilisateur` | Identifiant, empreinte bcrypt du mot de passe, nom |
| `session` | Jeton de connexion et date d'expiration |

Les règles métier sont garanties par la base elle-même : prix, quantités et seuils positifs (`CHECK`), une seule ligne de stock par article et par taille (`UNIQUE`), clés étrangères activées (`PRAGMA foreign_keys = ON`), suppression des stocks avec leur article (`ON DELETE CASCADE`).

---

## Démarrage rapide

Prérequis : le **SDK Dart** et **Node.js** (poste Windows, PowerShell).

```powershell
winget install --id Google.DartSDK -e
winget install --id OpenJS.NodeJS.LTS -e
```

**1. API** — dans un premier terminal :

```powershell
cd 01_API_Dart
dart pub get
$env:ADMIN_LOGIN = "<identifiant>"
$env:ADMIN_PASSWORD = "<mot de passe d'au moins 12 caractères>"
dart run bin/server.dart
```

**2. Tableau de bord** — dans un second terminal :

```powershell
cd 02_Dashboard_React
npm install
npm run dev
```

| Service | Adresse |
| --- | --- |
| Documentation de l'API | `http://localhost:8080` |
| Tableau de bord | `http://localhost:5173` |

> **Premier démarrage uniquement.** Les variables `ADMIN_LOGIN` et `ADMIN_PASSWORD` servent à créer le compte administrateur dans une base vide. Les démarrages suivants n'en ont plus besoin. Le détail de chaque partie se trouve dans son README.

---

## Fonctionnalités

| Page du tableau de bord | Fonction | Routes de l'API utilisées |
| --- | --- | --- |
| **Connexion** | Formulaire identifiant / mot de passe | `POST /auth/login` |
| **Tableau de bord** | Quatre indicateurs et lignes à surveiller | `GET /dashboard` |
| **Stocks** | Quantité et seuil modifiables par ligne, ajout, suppression | `/stocks` |
| **Articles** | Liste filtrable par catégorie, ajout, modification, suppression | `/articles`, `GET /categories` |
| **Catégories, Tailles** | Renommage, ajout, suppression | `/categories`, `/tailles` |

La route `GET /` de l'API sert une page de documentation qui récapitule les routes et le format JSON attendu :

![Documentation de l'API](./Images/27-breloque-documentation-api.png)

---

## Sécurité

| Mesure | Mise en œuvre |
| --- | --- |
| **Mots de passe** | Empreintes bcrypt uniquement, jamais stockés en clair |
| **Compte administrateur** | Fourni par variables d'environnement au premier démarrage, 12 caractères minimum, aucun identifiant dans le code |
| **Sessions** | Jeton aléatoire de 32 octets (`Random.secure`), expiration à 8 heures, révocation à la déconnexion |
| **Contrôle d'accès** | Middleware `401` sur toutes les routes de gestion, seul le catalogue est en lecture publique |
| **Injection SQL** | Requêtes paramétrées (`?`), aucune valeur concaténée dans le SQL |
| **Messages d'erreur** | Erreurs de base traduites en `400` / `409`, détails techniques journalisés côté serveur uniquement |
| **Côté navigateur** | Jeton conservé dans `sessionStorage` (effacé à la fermeture de l'onglet), retour à la connexion sur `401` |
| **Données hors dépôt** | Base `breloque.db`, `.env`, `node_modules` et fichiers compilés exclus par `.gitignore` |

---

## Vérifications

| Partie | Commande | Résultat attendu |
| --- | --- | --- |
| **API** | `dart analyze` · `dart test` (dans `01_API_Dart`) | Aucun problème d'analyse, 73 tests réussis |
| **Tableau de bord** | `npm run lint` · `npm run build` (dans `02_Dashboard_React`) | Aucune erreur, compilation réussie |

---

## Difficultés rencontrées

**Écoute de l'API sous Windows.** L'écoute sur toutes les interfaces (`0.0.0.0`) était refusée par Windows (erreur 10013). L'API écoute désormais sur `127.0.0.1` par défaut, l'adresse restant réglable avec la variable `HOST`.

**JSON et curl sous Windows PowerShell 5.1.** PowerShell coupe à l'espace un argument contenant à la fois des guillemets et une espace avant de le transmettre à `curl.exe` : un corps comme `{"nom":"Polo Piqué"}` arrivait tronqué et l'API répondait `400 Corps JSON invalide`. Ces requêtes sont envoyées avec `Invoke-RestMethod` et un corps encodé en UTF-8.

**Type des réponses accentuées.** Shelf annonce `application/octet-stream` dès qu'un message texte contient un caractère non ASCII (« Stock modifié. »). Une fonction `textResponse` fixe explicitement `text/plain; charset=utf-8` sur toutes les réponses texte, et un test le vérifie.

---

## Perspectives d'évolution

- **Déploiement sur le serveur Debian** — API compilée lancée par un service systemd sur `127.0.0.1`, site React compilé servi par un hôte virtuel Apache qui relaie `/api/` vers l'API (`mod_proxy`), base SQLite ajoutée à la sauvegarde nocturne
- **Gestion des droits** — table de droits par utilisateur et par ressource, gestion des comptes réservée à l'administrateur, changement de mot de passe
- **Journalisation applicative** — historique des connexions et des modifications, consultable depuis le tableau de bord
- **Limitation des tentatives de connexion** — blocage temporaire d'un identifiant après plusieurs échecs
- **Catalogue public** — page en lecture seule exploitant les routes publiques de l'API

---

## Arborescence du dépôt

```
Realisation_Professionnelle_1/
├── 01_API_Dart/                      # API REST Breloque (Dart, Shelf, SQLite)
│   ├── bin/server.dart               # Démarrage du serveur, variables d'environnement
│   ├── lib/
│   │   ├── api/                      # Routeur, authentification, gestionnaires par ressource
│   │   └── database/                 # Service SQLite : schéma, exemples, requêtes
│   ├── test/                         # Tests automatisés des routes
│   ├── pubspec.yaml                  # Dépendances Dart
│   └── README.md
├── 02_Dashboard_React/               # Tableau de bord d'administration (React, Vite)
│   ├── src/
│   │   ├── api.js                    # Appels à l'API et gestion du jeton
│   │   ├── App.jsx                   # Navigation et pages protégées
│   │   └── pages/                    # Connexion, tableau de bord, stocks, articles, référentiels
│   ├── public/                       # Logo
│   ├── package.json                  # Dépendances JavaScript
│   └── README.md
├── Images/                           # Captures d'écran
└── README.md
```

---

## Projet lié

| Dépôt | Contenu |
| --- | --- |
| [Serveur_BTS_SIO](https://github.com/yacinehrc/Serveur_BTS_SIO) | Serveur **Debian 13** sécurisé (SSH par clé, Fail2Ban) hébergeant GLPI, supervisé par Beszel et sauvegardé automatiquement : cible prévue pour le déploiement de Breloque |

---

## Conclusion

Ce projet aboutit à une application complète de gestion des stocks, découpée en une API REST sécurisée et un tableau de bord qui la consomme.

Ce projet a permis :

- de concevoir un modèle relationnel et de faire porter les règles métier par la base (`CHECK`, `UNIQUE`, clés étrangères)
- de développer une API REST en Dart, avec routage, middlewares et codes de retour HTTP adaptés
- de sécuriser une application : mots de passe hachés, authentification par jeton, requêtes paramétrées
- de couvrir une API par des tests automatisés isolés de la base réelle
- de réaliser un tableau de bord React consommant cette API, avec gestion de la session et des erreurs
- de diagnostiquer et corriger des problèmes réels propres à l'environnement Windows

---

*Réalisé par [Yacine Harrache](https://github.com/yacinehrc) — Étudiant en 2ème année | EPSI Lille*
