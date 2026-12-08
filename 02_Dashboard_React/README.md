# 02 — Tableau de bord Breloque (React)

![Tableau de bord Breloque](../Images/26-breloque-tableau-de-bord.png)

> **Site d'administration** de la boutique **Breloque - Textile & Style**, développé en **React** avec **Vite** et **React Router**.
>
> Le personnel s'y connecte pour consulter l'état du stock, repérer les ruptures et gérer les articles, catégories, tailles et quantités. Toutes les données proviennent de l'[API REST Dart](../01_API_Dart/).

---

## Sommaire

- [Technologies utilisées](#technologies-utilisées)
- [Fonctionnement](#fonctionnement)
- [Installation et lancement](#installation-et-lancement)
- [Configuration](#configuration)
- [Pages](#pages)
- [Gestion de la session](#gestion-de-la-session)
- [Gestion des erreurs](#gestion-des-erreurs)
- [Vérification et compilation](#vérification-et-compilation)
- [Sécurité](#sécurité)
- [Arborescence](#arborescence)

---

## Technologies utilisées

| Outil | Version | Rôle |
| --- | --- | --- |
| **React** | 19 | Bibliothèque d'interface |
| **React Router** (`react-router-dom`) | 7 | Navigation entre les pages, routes protégées |
| **Vite** | 8 | Serveur de développement et compilation |
| **ESLint** | 10 | Analyse statique (règles React Hooks et React Refresh) |
| **Node.js** | LTS | Environnement d'exécution des outils |

Aucune bibliothèque d'appel HTTP ni de gestion d'état n'est ajoutée : les appels utilisent `fetch` et l'état reste local aux pages (`useState`, `useEffect`).

---

## Fonctionnement

```
         ┌──────────────────────── Navigateur ────────────────────────┐
         │                                                            │
         │   Pages React  ──►  src/api.js  ──►  fetch(VITE_API_URL)   │
         │        ▲               │                                   │
         │        │        sessionStorage                             │
         │        │       (jeton + nom)                               │
         └────────┼───────────────┼───────────────────────────────────┘
                  │               │  Authorization: Bearer <jeton>
                  │               ▼
                  └──── JSON ── API REST Dart (port 8080)
```

| Fichier | Rôle |
| --- | --- |
| `src/main.jsx` | Point d'entrée : monte l'application dans un `BrowserRouter` |
| `src/App.jsx` | Déclaration des routes, mise en page commune (menu), protection des pages |
| `src/api.js` | **Unique point d'accès à l'API** : ajout du jeton, lecture des erreurs, une fonction par route |
| `src/useActions.js` | Hook commun aux pages : lance une action, affiche le message de réussite ou l'erreur, recharge les données |
| `src/pages/` | Une page par écran |
| `src/index.css` | Styles de l'application |

---

## Installation et lancement

Prérequis : **Node.js** et l'**API lancée** au préalable (voir le [README de l'API](../01_API_Dart/README.md)).

```powershell
winget install --id OpenJS.NodeJS.LTS -e
```

```powershell
npm install
npm run dev
```

| Commande | Rôle |
| --- | --- |
| `npm install` | Installe les dépendances listées dans `package.json` (versions figées par `package-lock.json`) |
| `npm run dev` | Démarre le serveur de développement Vite avec rechargement à chaud |

Le site est accessible sur `http://localhost:5173`. La connexion se fait avec le compte administrateur défini au premier démarrage de l'API.

---

## Configuration

| Variable | Rôle | Valeur par défaut |
| --- | --- | --- |
| `VITE_API_URL` | Adresse de l'API REST | `http://localhost:8080` |

Pour une API à une autre adresse, créer un fichier `.env.local` (exclu du dépôt) :

```ini
VITE_API_URL=http://192.168.1.50:8080
```

> **Pourquoi le préfixe `VITE_` ?** Vite n'expose au code du navigateur que les variables qui commencent par `VITE_`, pour éviter de publier par erreur un secret présent dans l'environnement. La valeur est intégrée au moment de la compilation.

---

## Pages

| Page | Route | Fonction | Routes de l'API utilisées |
| --- | --- | --- | --- |
| **Connexion** | `/login` | Formulaire identifiant / mot de passe | `POST /auth/login` |
| **Tableau de bord** | `/` | Quatre indicateurs (articles, pièces en stock, ruptures, stocks faibles) et tableau des lignes à surveiller | `GET /dashboard` |
| **Stocks** | `/stocks` | Quantité et seuil modifiables directement sur chaque ligne, ajout d'un stock (article + taille), suppression | `/stocks`, `GET /articles`, `GET /tailles` |
| **Articles** | `/articles` | Liste filtrable par catégorie, formulaire d'ajout et de modification (nom, catégorie, prix, description, image), suppression | `/articles`, `GET /categories` |
| **Catégories** | `/categories` | Renommage, ajout, suppression | `/categories` |
| **Tailles** | `/tailles` | Renommage, ajout, suppression | `/tailles` |

Les pages **Catégories** et **Tailles** utilisent le même composant `Referentiel`, paramétré avec les fonctions d'API correspondantes : une seule page à maintenir pour deux référentiels.

Dans le tableau de bord, les lignes en **rupture** (quantité à 0) apparaissent en **rouge**, et les **stocks faibles** (sous le seuil d'alerte) en **orange**.

---

## Gestion de la session

1. La page de connexion appelle `POST /auth/login` ; le **jeton** et le **nom** renvoyés sont conservés dans `sessionStorage`.
2. `src/api.js` ajoute l'en-tête `Authorization: Bearer <jeton>` à chaque appel.
3. Toutes les pages sauf `/login` sont enveloppées dans une route protégée : sans session, l'utilisateur est redirigé vers `/login`.
4. Si l'API répond **`401`** (jeton expiré après 8 heures ou révoqué), le jeton est effacé, un événement `session-terminee` est émis et l'application revient à la page de connexion.
5. Le bouton **Déconnexion** appelle `POST /auth/logout` puis oublie la session, **même si l'API ne répond pas**.

> **Pourquoi `sessionStorage` plutôt que `localStorage` ?** Le jeton est effacé à la fermeture de l'onglet : une session oubliée sur un poste partagé de la boutique ne reste pas ouverte.

---

## Gestion des erreurs

| Situation | Comportement |
| --- | --- |
| Erreur renvoyée par l'API (`400`, `404`, `409`) | Le message texte de l'API est affiché tel quel (par exemple `Référence inexistante ou encore utilisée.` sur une catégorie encore utilisée) |
| Session expirée (`401`) | Retour automatique à la page de connexion |
| Suppression | Confirmation demandée avant l'envoi (`Supprimer « … » et tous ses stocks ?` pour un article) |
| Saisie d'une quantité | Contrôle côté navigateur (`lireEntier`) : entier positif obligatoire, l'API vérifie à nouveau |
| Action réussie | Message de confirmation et rechargement des données de la page |

---

## Vérification et compilation

```powershell
npm run lint
npm run build
npm run preview
```

| Commande | Rôle | Résultat attendu |
| --- | --- | --- |
| `npm run lint` | Analyse statique ESLint | Aucune erreur |
| `npm run build` | Compilation optimisée dans `dist/` | Compilation réussie |
| `npm run preview` | Sert localement le contenu de `dist/` pour le vérifier | Site identique à la version de développement |

Le dossier `dist/` contient uniquement des fichiers statiques (HTML, CSS, JavaScript) : il peut être servi par n'importe quel serveur web, par exemple un hôte virtuel Apache sur le [serveur Debian](https://github.com/yacinehrc/Serveur_BTS_SIO).

---

## Sécurité

| Mesure | Mise en œuvre |
| --- | --- |
| **Pages protégées** | Redirection vers `/login` sans session, aucune donnée de gestion chargée avant connexion |
| **Jeton** | Conservé dans `sessionStorage`, effacé à la déconnexion, sur `401` et à la fermeture de l'onglet |
| **Aucun secret dans le code** | Aucun identifiant ni mot de passe dans les sources, adresse de l'API par variable d'environnement |
| **Affichage** | Contenu rendu par React (échappement automatique), aucune insertion de HTML brut |
| **Fichiers hors dépôt** | `node_modules`, `dist`, `.env` et `.env.*` exclus par `.gitignore` |

---

## Arborescence

```
02_Dashboard_React/
├── public/
│   └── logo-breloque.png             # Logo et icône de l'onglet
├── src/
│   ├── pages/
│   │   ├── Login.jsx                 # Connexion
│   │   ├── TableauDeBord.jsx         # Indicateurs et lignes à surveiller
│   │   ├── Stocks.jsx                # Gestion des stocks
│   │   ├── Articles.jsx              # Gestion des articles
│   │   └── Referentiel.jsx           # Catégories et tailles
│   ├── api.js                        # Appels à l'API et gestion du jeton
│   ├── App.jsx                       # Routes et mise en page
│   ├── useActions.js                 # Hook d'actions et contrôle de saisie
│   ├── main.jsx                      # Point d'entrée
│   └── index.css                     # Styles
├── index.html                        # Page HTML de base
├── vite.config.js                    # Configuration de Vite
├── eslint.config.js                  # Règles ESLint
├── package.json                      # Dépendances et scripts
├── package-lock.json                 # Versions exactes installées
└── README.md
```

---

*Réalisé par [Yacine Harrache](https://github.com/yacinehrc) — Étudiant en 2ème année | EPSI Lille*
