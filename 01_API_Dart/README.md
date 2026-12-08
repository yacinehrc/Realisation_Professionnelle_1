# 01 — API REST Breloque (Dart)

![Documentation de l'API](../Images/27-breloque-documentation-api.png)

> **API REST** de gestion des stocks de la boutique **Breloque - Textile & Style**, écrite en **Dart** avec **Shelf** et **SQLite**.
>
> Elle gère les articles, catégories, tailles et quantités en stock, protège les routes de gestion par une **authentification par jeton** et est couverte par **73 tests automatisés**. Elle est consommée par le [tableau de bord React](../02_Dashboard_React/).

---

## Sommaire

- [Technologies utilisées](#technologies-utilisées)
- [Architecture du code](#architecture-du-code)
- [Modèle relationnel](#modèle-relationnel)
- [Installation et lancement](#installation-et-lancement)
- [Variables d'environnement](#variables-denvironnement)
- [Routes de l'API](#routes-de-lapi)
- [Format des requêtes](#format-des-requêtes)
- [Codes de retour](#codes-de-retour)
- [Authentification](#authentification)
- [Tests automatisés](#tests-automatisés)
- [Vérification manuelle avec curl](#vérification-manuelle-avec-curl)
- [Sécurité](#sécurité)
- [Arborescence](#arborescence)

---

## Technologies utilisées

| Outil | Version | Rôle |
| --- | --- | --- |
| **Dart** | 3.14 (SDK `^3.9.2` minimum) | Langage |
| **Shelf** | 1.4 | Serveur HTTP et middlewares |
| **shelf_router** | 1.1 | Routage des requêtes |
| **sqlite3** | 2.9 | Accès à la base SQLite |
| **bcrypt** | 1.2 | Hachage des mots de passe |
| **test** | 1.25 | Tests automatisés |
| **lints** | 6.0 | Règles d'analyse statique |

---

## Architecture du code

```
Requête HTTP
    │
    ▼
logRequests ──► corsHeaders ──► handleErrors ──► requireAuth ──► Router
 (journal)       (CORS)          (erreurs →       (jeton         │
                                  400/409/500)     Bearer)       ▼
                                                     Gestionnaire de la ressource
                                                                 │
                                                                 ▼
                                                      DatabaseService (SQLite)
```

| Fichier | Rôle |
| --- | --- |
| `bin/server.dart` | Point d'entrée : lit les variables d'environnement, initialise la base, démarre le serveur, arrêt propre sur `Ctrl+C` |
| `lib/api/api_handler.dart` | Déclaration des routes et liste des routes publiques |
| `lib/api/api_helpers.dart` | Middlewares (`handleErrors`, `corsHeaders`, `requireAuth`) et fonctions utilitaires (`jsonResponse`, `textResponse`, lecture du JSON) |
| `lib/api/auth_handler.dart` | Connexion, déconnexion, vérification du jeton |
| `lib/api/article_handler.dart` | CRUD des articles, filtre par catégorie |
| `lib/api/stock_handler.dart` | CRUD des lignes de stock, contrôle des valeurs |
| `lib/api/categorie_handler.dart` · `taille_handler.dart` | CRUD des référentiels |
| `lib/api/api_documentation.dart` | Page HTML servie sur `GET /` |
| `lib/database/database_service.dart` | Schéma, jeu d'exemples, création du compte administrateur et toutes les requêtes SQL |

---

## Modèle relationnel

```
categorie  1 ──── n  article  1 ──── n  stock  n ──── 1  taille

utilisateur  1 ──── n  session
```

| Table | Colonnes principales | Contraintes |
| --- | --- | --- |
| `categorie` | `id`, `libelle` | — |
| `taille` | `id`, `libelle` | — |
| `article` | `id`, `nom`, `description`, `prix`, `image`, `idCategorie` | `CHECK (prix >= 0)`, clé étrangère vers `categorie` |
| `stock` | `id`, `idArticle`, `idTaille`, `quantite`, `seuilAlerte` | `CHECK (>= 0)`, `UNIQUE (idArticle, idTaille)`, `ON DELETE CASCADE` sur l'article |
| `utilisateur` | `id`, `identifiant`, `motDePasse`, `nom` | `UNIQUE (identifiant)`, mot de passe en empreinte bcrypt |
| `session` | `token`, `idUtilisateur`, `expireLe` | `ON DELETE CASCADE` sur l'utilisateur |

> **Pourquoi des contraintes en base ?** Les contrôles sont faits dans l'API pour renvoyer un message clair, mais la base les garantit aussi : même une requête SQL écrite à la main ne peut pas créer un stock négatif ou un doublon. Les clés étrangères sont activées à chaque connexion (`PRAGMA foreign_keys = ON`), SQLite les désactivant par défaut.

Au premier démarrage, la base est remplie avec un **jeu d'exemples** : 4 catégories (T-shirt, Sweat, Pantalon, Veste), 5 tailles (XS à XL), 3 articles (T-shirt Essentiel, Sweat Breloque, Veste Workwear) et 6 lignes de stock, dont une rupture et trois stocks faibles pour illustrer le tableau de bord.

---

## Installation et lancement

Prérequis : le **SDK Dart** (poste Windows, PowerShell).

```powershell
winget install --id Google.DartSDK -e
```

**Premier démarrage** (base vide) :

```powershell
dart pub get
$env:ADMIN_LOGIN = "<identifiant>"
$env:ADMIN_PASSWORD = "<mot de passe d'au moins 12 caractères>"
dart run bin/server.dart
```

| Étape | Rôle |
| --- | --- |
| `dart pub get` | Télécharge les dépendances déclarées dans `pubspec.yaml` |
| `$env:ADMIN_*` | Définit le compte administrateur créé dans la base vide |
| `dart run bin/server.dart` | Crée `breloque.db` (schéma + exemples + compte) et démarre l'API |

**Démarrages suivants** : `dart run bin/server.dart` suffit, les variables `ADMIN_*` ne sont plus lues.

La documentation est servie sur `http://localhost:8080`. `Ctrl+C` arrête proprement le serveur et ferme la base.

> **Sous Linux**, remplacer `$env:VAR = "valeur"` par `export VAR="valeur"`.

---

## Variables d'environnement

| Variable | Rôle | Valeur par défaut |
| --- | --- | --- |
| `ADMIN_LOGIN` | Identifiant du compte administrateur | aucune (obligatoire sur une base vide) |
| `ADMIN_PASSWORD` | Mot de passe du compte administrateur (12 caractères minimum) | aucune (obligatoire sur une base vide) |
| `DB_PATH` | Chemin du fichier SQLite | `breloque.db` |
| `HOST` | Adresse d'écoute (`0.0.0.0` pour tout exposer) | `127.0.0.1` |
| `PORT` | Port d'écoute | `8080` |

Sans `ADMIN_LOGIN` / `ADMIN_PASSWORD` sur une base vide, ou avec un mot de passe trop court, l'API **refuse de démarrer** : aucun compte par défaut n'existe.

---

## Routes de l'API

| Méthode | Route | Rôle | Accès |
| --- | --- | --- | --- |
| `GET` | `/` | Documentation HTML de l'API | Public |
| `POST` | `/auth/login` | Connexion, renvoie un jeton | Public |
| `POST` | `/auth/logout` | Déconnexion, invalide le jeton | Connecté |
| `GET` | `/dashboard` | Indicateurs : articles, pièces, ruptures, stocks faibles, lignes à surveiller | Connecté |
| `GET`, `POST` | `/stocks` | Liste des stocks avec quantités, création | Connecté |
| `PUT`, `DELETE` | `/stocks/<id>` | Modification de la quantité et du seuil, suppression | Connecté |
| `POST` | `/articles`, `/categories`, `/tailles` | Création | Connecté |
| `PUT`, `DELETE` | `/articles/<id>`, `/categories/<id>`, `/tailles/<id>` | Modification, suppression | Connecté |
| `GET` | `/articles` (`?categorie=<id>`), `/articles/<id>` | Catalogue : liste filtrable, fiche avec tailles disponibles | Public |
| `GET` | `/categories`, `/tailles` | Listes de référence | Public |

---

## Format des requêtes

Les corps sont envoyés en **JSON** avec l'en-tête `Content-Type: application/json`.

| Route | Exemple de corps | Remarques |
| --- | --- | --- |
| `POST /auth/login` | `{"identifiant":"...","motDePasse":"..."}` | Réponse : `{"token":"...","nom":"..."}` |
| `POST /stocks` | `{"idArticle":1,"idTaille":5,"quantite":8,"seuilAlerte":3}` | `seuilAlerte` facultatif (5 par défaut) |
| `PUT /stocks/<id>` | `{"quantite":12,"seuilAlerte":3}` | Valeurs entières positives |
| `POST` / `PUT /articles` | `{"nom":"Polo Piqué","prix":34.9,"idCategorie":1}` | `description` et `image` facultatives |
| `POST` / `PUT /categories`, `/tailles` | `{"libelle":"Chemise"}` | Libellé non vide |

Exemple de réponse de `GET /dashboard` :

```json
{
  "articles": 3,
  "pieces": 42,
  "ruptures": 1,
  "stocksFaibles": 3,
  "aSurveiller": [
    { "id": 3, "article": "T-shirt Essentiel", "taille": "L", "quantite": 0, "seuilAlerte": 5 },
    { "id": 6, "article": "Veste Workwear", "taille": "L", "quantite": 2, "seuilAlerte": 5 },
    { "id": 5, "article": "Sweat Breloque", "taille": "L", "quantite": 3, "seuilAlerte": 5 },
    { "id": 4, "article": "Sweat Breloque", "taille": "M", "quantite": 5, "seuilAlerte": 5 }
  ]
}
```

*(valeurs obtenues avec le jeu d'exemples du premier démarrage)*

---

## Codes de retour

| Code | Signification |
| --- | --- |
| `200` / `201` | Lecture ou modification réussie / création réussie |
| `400` | Entrée invalide : JSON mal formé, champ manquant, valeur négative |
| `401` | Jeton absent, invalide ou expiré, identifiants incorrects |
| `404` | Ressource inexistante |
| `409` | Conflit : doublon, référence inexistante ou encore utilisée |
| `500` | Erreur interne (détail journalisé côté serveur, jamais renvoyé au client) |

Le middleware `handleErrors` traduit les erreurs SQLite en codes HTTP :

| Erreur SQLite | Code SQLite | Réponse |
| --- | --- | --- |
| Clé étrangère | `787` | `409 Référence inexistante ou encore utilisée.` |
| `UNIQUE` | `2067` | `409 Cette ligne existe déjà.` |
| `CHECK` | `275` | `400 Valeur refusée par la base.` |

---

## Authentification

1. Le client envoie l'identifiant et le mot de passe à `POST /auth/login`.
2. L'API compare le mot de passe à son **empreinte bcrypt** ; le mot de passe n'est jamais stocké en clair.
3. En cas de succès, un **jeton aléatoire de 32 octets** (`Random.secure`) est enregistré dans la table `session` avec une expiration à **8 heures**.
4. Le client envoie ce jeton dans l'en-tête `Authorization: Bearer <jeton>` ; le middleware `requireAuth` répond `401` à toute requête de gestion sans jeton valide.
5. `POST /auth/logout` supprime la session : le jeton est immédiatement refusé.

---

## Tests automatisés

Les tests envoient des requêtes au routeur **sans ouvrir de port**, sur une base SQLite **en mémoire** : ils ne touchent jamais au fichier `breloque.db`. Le compte de test reçoit un mot de passe tiré au hasard à chaque exécution.

```powershell
dart analyze
dart test
```

| Groupe | Cas vérifiés |
| --- | --- |
| Compte administrateur | Refus de démarrer sans variables, ou avec un mot de passe trop court |
| Connexion | `200` et jeton, `401` si mot de passe ou identifiant faux, `400` si champ manquant, jeton refusé après déconnexion |
| Routes de gestion sans jeton | Les 15 routes protégées renvoient `401` |
| Tableau de bord | Les quatre compteurs et les lignes à surveiller |
| Stocks | Création, `400` si valeur négative, `409` si doublon ou référence absente, modification et suppression, `404` |
| Articles | CRUD complet, `400` si nom, prix ou catégorie invalides, `409`, suppression en cascade des stocks |
| Catégories et tailles | CRUD, `400` si libellé vide, `409` si encore utilisée |
| Catalogue public | Accès sans jeton, filtre, fiche et disponibilités, `400` sur identifiant ou filtre invalide, `404` |
| Divers | Chemin inconnu `404`, messages texte annoncés en `text/plain; charset=utf-8` |

Résultat : **73 tests réussis**.

---

## Vérification manuelle avec curl

Sous Windows PowerShell 5.1, `curl` désigne une autre commande : il faut appeler `curl.exe`, et écrire chaque guillemet du JSON sous la forme `\"`.

```powershell
curl.exe -i http://localhost:8080/stocks
$token = (curl.exe -s -X POST http://localhost:8080/auth/login -H "Content-Type: application/json" -d '{\"identifiant\":\"<identifiant>\",\"motDePasse\":\"<mot de passe>\"}' | ConvertFrom-Json).token
curl.exe -i http://localhost:8080/dashboard -H "Authorization: Bearer $token"
curl.exe -i -X POST http://localhost:8080/auth/logout -H "Authorization: Bearer $token"
```

| Requête | Réponse attendue |
| --- | --- |
| `GET /stocks` sans jeton | `401 Connexion requise` |
| `GET /dashboard` avec jeton | `200` et les indicateurs en JSON |
| `POST /stocks` avec `"quantite":-3` | `400` |
| `DELETE /categories/1` (catégorie utilisée) | `409` |
| `GET /articles/999` | `404` |
| `GET /stocks` après déconnexion | `401` |

> **Corps contenant des espaces ou des accents.** PowerShell 5.1 coupe ces arguments avant de les transmettre à `curl.exe`. Utiliser plutôt `Invoke-RestMethod` avec un corps encodé en UTF-8.

---

## Sécurité

| Mesure | Mise en œuvre |
| --- | --- |
| **Mots de passe** | Empreintes bcrypt uniquement |
| **Compte administrateur** | Fourni par variables d'environnement, 12 caractères minimum, aucun identifiant dans le code |
| **Sessions** | Jeton aléatoire de 32 octets, expiration à 8 heures, révocation à la déconnexion |
| **Contrôle d'accès** | Middleware `401` sur toutes les routes de gestion, seul le catalogue est en lecture publique |
| **Injection SQL** | Requêtes paramétrées (`?`), aucune valeur concaténée dans le SQL |
| **Messages d'erreur** | Détails techniques journalisés sur `stderr`, message générique renvoyé au client |
| **Écoute réseau** | `127.0.0.1` par défaut : l'API n'est pas exposée sur le réseau sans action volontaire |
| **Données hors dépôt** | `*.db`, `.env`, `.dart_tool/` et `build/` exclus par `.gitignore` |

---

## Arborescence

```
01_API_Dart/
├── bin/
│   └── server.dart                   # Point d'entrée
├── lib/
│   ├── api/
│   │   ├── api_handler.dart          # Routeur et routes publiques
│   │   ├── api_helpers.dart          # Middlewares et utilitaires
│   │   ├── api_documentation.dart    # Page HTML de documentation
│   │   ├── auth_handler.dart         # Connexion / déconnexion
│   │   ├── article_handler.dart      # Articles
│   │   ├── stock_handler.dart        # Stocks
│   │   ├── categorie_handler.dart    # Catégories
│   │   └── taille_handler.dart       # Tailles
│   └── database/
│       └── database_service.dart     # Schéma, exemples, requêtes SQL
├── test/
│   ├── api_routes_test.dart          # Tests des routes
│   └── support/api_test_client.dart  # Client de test sans port réseau
├── analysis_options.yaml             # Règles d'analyse
├── pubspec.yaml                      # Dépendances
├── pubspec.lock                      # Versions exactes installées
└── README.md
```

---

*Réalisé par [Yacine Harrache](https://github.com/yacinehrc) — Étudiant en 2ème année | EPSI Lille*
