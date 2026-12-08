import 'dart:convert';
import 'dart:math';

import 'package:bcrypt/bcrypt.dart';
import 'package:sqlite3/sqlite3.dart';

class DatabaseService {
  DatabaseService({
    this.path = 'breloque.db',
    this.adminIdentifiant,
    this.adminPassword,
  });

  // Le chemin est configurable, avec un fichier local par défaut.
  final String path;
  // Compte administrateur créé au premier démarrage, sur une base vide.
  // Aucune valeur par défaut : elles viennent des variables d'environnement
  // ADMIN_LOGIN et ADMIN_PASSWORD, jamais du code source.
  final String? adminIdentifiant;
  final String? adminPassword;
  late final Database _db;

  // Longueur minimale imposée au mot de passe du premier compte.
  static const longueurMinMotDePasse = 12;

  // Colonnes communes à la liste et à la fiche d'un article.
  static const _articleSelect = '''
    SELECT
      a.id,
      a.nom,
      a.description,
      a.prix,
      a.image,
      a.idCategorie,
      c.libelle AS categorie
    FROM article a
    JOIN categorie c ON a.idCategorie = c.id
  ''';

  void initialize() {
    _db = sqlite3.open(path);
    // SQLite désactive les clés étrangères par défaut pour chaque connexion.
    _db.execute('PRAGMA foreign_keys = ON');

    // Les tables de référence sont créées avant les tables qui les utilisent.
    _db.execute('''
      CREATE TABLE IF NOT EXISTS categorie (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        libelle TEXT NOT NULL
      );
    ''');
    _db.execute('''
      CREATE TABLE IF NOT EXISTS taille (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        libelle TEXT NOT NULL
      );
    ''');
    _db.execute('''
      CREATE TABLE IF NOT EXISTS article (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        nom TEXT NOT NULL,
        description TEXT,
        prix REAL NOT NULL CHECK (prix >= 0),
        image TEXT,
        idCategorie INTEGER NOT NULL,
        FOREIGN KEY (idCategorie) REFERENCES categorie (id)
      );
    ''');
    _db.execute('''
      CREATE TABLE IF NOT EXISTS stock (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        idArticle INTEGER NOT NULL,
        idTaille INTEGER NOT NULL,
        quantite INTEGER NOT NULL CHECK (quantite >= 0),
        seuilAlerte INTEGER NOT NULL DEFAULT 5 CHECK (seuilAlerte >= 0),
        UNIQUE (idArticle, idTaille),
        FOREIGN KEY (idArticle) REFERENCES article (id) ON DELETE CASCADE,
        FOREIGN KEY (idTaille) REFERENCES taille (id)
      );
    ''');
    _db.execute('''
      CREATE TABLE IF NOT EXISTS utilisateur (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        identifiant TEXT NOT NULL UNIQUE,
        motDePasse TEXT NOT NULL,
        nom TEXT NOT NULL
      );
    ''');
    _db.execute('''
      CREATE TABLE IF NOT EXISTS session (
        token TEXT PRIMARY KEY,
        idUtilisateur INTEGER NOT NULL,
        expireLe TEXT NOT NULL,
        FOREIGN KEY (idUtilisateur) REFERENCES utilisateur (id) ON DELETE CASCADE
      );
    ''');

    // N'insérer les exemples qu'une fois, sur une base encore vide.
    final count = _db.select('SELECT COUNT(*) AS count FROM categorie');
    if (count.first['count'] == 0) _insertExamples();

    // Créer le compte administrateur s'il n'existe aucun utilisateur.
    final users = _db.select('SELECT COUNT(*) AS count FROM utilisateur');
    if (users.first['count'] == 0) _createAdmin();
  }

  void _createAdmin() {
    final identifiant = adminIdentifiant?.trim() ?? '';
    final motDePasse = adminPassword ?? '';
    // Refuser de démarrer plutôt que de créer un compte au mot de passe connu.
    if (identifiant.isEmpty || motDePasse.length < longueurMinMotDePasse) {
      throw StateError(
        'Aucun utilisateur en base : définir ADMIN_LOGIN et ADMIN_PASSWORD '
        '(au moins $longueurMinMotDePasse caractères) au premier démarrage.',
      );
    }
    addUtilisateur(
      identifiant: identifiant,
      motDePasse: motDePasse,
      nom: 'Administrateur',
    );
  }

  void _insertExamples() {
    _db.execute(
      "INSERT INTO categorie (libelle) "
      "VALUES ('T-shirt'), ('Sweat'), ('Pantalon'), ('Veste')",
    );
    _db.execute(
      "INSERT INTO taille (libelle) "
      "VALUES ('XS'), ('S'), ('M'), ('L'), ('XL')",
    );

    // Associe chaque libellé à l'identifiant généré par SQLite.
    final categories = {
      for (final row in getCategories())
        row['libelle'] as String: row['id'] as int,
    };
    final tailles = {
      for (final row in getTailles())
        row['libelle'] as String: row['id'] as int,
    };

    final tshirt = addArticle(
      nom: 'T-shirt Essentiel',
      description: 'T-shirt en coton bio, coupe droite.',
      prix: 19.90,
      idCategorie: categories['T-shirt']!,
    );
    addStock(idArticle: tshirt, idTaille: tailles['S']!, quantite: 12);
    addStock(idArticle: tshirt, idTaille: tailles['M']!, quantite: 20);
    addStock(idArticle: tshirt, idTaille: tailles['L']!, quantite: 0);

    final sweat = addArticle(
      nom: 'Sweat Breloque',
      description: 'Sweat molletonné brodé du logo Breloque.',
      prix: 49.90,
      idCategorie: categories['Sweat']!,
    );
    addStock(idArticle: sweat, idTaille: tailles['M']!, quantite: 5);
    addStock(idArticle: sweat, idTaille: tailles['L']!, quantite: 3);

    final veste = addArticle(
      nom: 'Veste Workwear',
      description: 'Veste en toile épaisse, quatre poches.',
      prix: 89.00,
      idCategorie: categories['Veste']!,
    );
    addStock(idArticle: veste, idTaille: tailles['L']!, quantite: 2);
  }

  // ---------- Catégories ----------

  ResultSet getCategories() {
    return _db.select('SELECT * FROM categorie ORDER BY libelle');
  }

  void addCategorie({required String libelle}) {
    _db.execute('INSERT INTO categorie (libelle) VALUES (?)', [libelle]);
  }

  bool updateCategorie({required int id, required String libelle}) {
    _db.execute('UPDATE categorie SET libelle = ? WHERE id = ?', [libelle, id]);
    return _db.updatedRows > 0;
  }

  bool deleteCategorie({required int id}) {
    _db.execute('DELETE FROM categorie WHERE id = ?', [id]);
    return _db.updatedRows > 0;
  }

  // ---------- Tailles ----------

  ResultSet getTailles() {
    // Triées par id pour garder l'ordre XS, S, M, L, XL.
    return _db.select('SELECT * FROM taille ORDER BY id');
  }

  void addTaille({required String libelle}) {
    _db.execute('INSERT INTO taille (libelle) VALUES (?)', [libelle]);
  }

  bool updateTaille({required int id, required String libelle}) {
    _db.execute('UPDATE taille SET libelle = ? WHERE id = ?', [libelle, id]);
    return _db.updatedRows > 0;
  }

  bool deleteTaille({required int id}) {
    _db.execute('DELETE FROM taille WHERE id = ?', [id]);
    return _db.updatedRows > 0;
  }

  // ---------- Articles ----------

  ResultSet getArticles({int? idCategorie}) {
    if (idCategorie == null) {
      return _db.select('$_articleSelect ORDER BY a.nom');
    }
    return _db.select(
      '$_articleSelect WHERE a.idCategorie = ? ORDER BY a.nom',
      [idCategorie],
    );
  }

  Map<String, Object?>? getArticle({required int id}) {
    final rows = _db.select('$_articleSelect WHERE a.id = ?', [id]);
    if (rows.isEmpty) return null;

    // Les tailles proposées pour cet article, sans révéler les quantités.
    final tailles = _db.select(
      '''
      SELECT t.id AS idTaille, t.libelle AS taille, s.quantite > 0 AS disponible
      FROM stock s
      JOIN taille t ON s.idTaille = t.id
      WHERE s.idArticle = ?
      ORDER BY t.id
      ''',
      [id],
    );

    return {
      ...rows.first,
      'tailles': [
        for (final row in tailles)
          {
            'idTaille': row['idTaille'],
            'taille': row['taille'],
            // SQLite renvoie 1 ou 0 : on le convertit en vrai booléen JSON.
            'disponible': row['disponible'] == 1,
          },
      ],
    };
  }

  int addArticle({
    required String nom,
    String? description,
    required double prix,
    String? image,
    required int idCategorie,
  }) {
    _db.execute(
      'INSERT INTO article (nom, description, prix, image, idCategorie) '
      'VALUES (?, ?, ?, ?, ?)',
      [nom, description, prix, image, idCategorie],
    );
    // Renvoie l'identifiant créé, utile pour ajouter ensuite les stocks.
    return _db.lastInsertRowId;
  }

  bool updateArticle({
    required int id,
    required String nom,
    String? description,
    required double prix,
    String? image,
    required int idCategorie,
  }) {
    _db.execute(
      'UPDATE article SET nom = ?, description = ?, prix = ?, image = ?, '
      'idCategorie = ? WHERE id = ?',
      [nom, description, prix, image, idCategorie, id],
    );
    return _db.updatedRows > 0;
  }

  bool deleteArticle({required int id}) {
    _db.execute('DELETE FROM article WHERE id = ?', [id]);
    return _db.updatedRows > 0;
  }

  // ---------- Stocks ----------

  ResultSet getStocks() {
    // Les jointures exposent le nom de l'article et le libellé de la taille.
    return _db.select('''
      SELECT
        s.id,
        s.idArticle,
        a.nom AS article,
        s.idTaille,
        t.libelle AS taille,
        s.quantite,
        s.seuilAlerte
      FROM stock s
      JOIN article a ON s.idArticle = a.id
      JOIN taille t ON s.idTaille = t.id
      ORDER BY a.nom, t.id;
    ''');
  }

  void addStock({
    required int idArticle,
    required int idTaille,
    required int quantite,
    int seuilAlerte = 5,
  }) {
    _db.execute(
      'INSERT INTO stock (idArticle, idTaille, quantite, seuilAlerte) '
      'VALUES (?, ?, ?, ?)',
      [idArticle, idTaille, quantite, seuilAlerte],
    );
  }

  bool updateStock({
    required int id,
    required int quantite,
    required int seuilAlerte,
  }) {
    _db.execute('UPDATE stock SET quantite = ?, seuilAlerte = ? WHERE id = ?', [
      quantite,
      seuilAlerte,
      id,
    ]);
    return _db.updatedRows > 0;
  }

  bool deleteStock({required int id}) {
    _db.execute('DELETE FROM stock WHERE id = ?', [id]);
    return _db.updatedRows > 0;
  }

  // ---------- Utilisateurs et sessions ----------

  void addUtilisateur({
    required String identifiant,
    required String motDePasse,
    required String nom,
  }) {
    // Seule l'empreinte bcrypt est stockée, jamais le mot de passe en clair.
    final hash = BCrypt.hashpw(motDePasse, BCrypt.gensalt());
    _db.execute(
      'INSERT INTO utilisateur (identifiant, motDePasse, nom) VALUES (?, ?, ?)',
      [identifiant, hash, nom],
    );
  }

  Row? getUtilisateur({required String identifiant}) {
    final rows = _db.select('SELECT * FROM utilisateur WHERE identifiant = ?', [
      identifiant,
    ]);
    return rows.isEmpty ? null : rows.first;
  }

  String createSession({required int idUtilisateur}) {
    // 32 octets tirés au hasard : un jeton impossible à deviner.
    final random = Random.secure();
    final token = base64Url.encode(
      List<int>.generate(32, (_) => random.nextInt(256)),
    );
    // La session expire 8 heures après la connexion.
    _db.execute(
      "INSERT INTO session (token, idUtilisateur, expireLe) "
      "VALUES (?, ?, datetime('now', '+8 hours'))",
      [token, idUtilisateur],
    );
    return token;
  }

  Row? getSessionUtilisateur({required String token}) {
    // Une session expirée est ignorée, comme si elle n'existait pas.
    final rows = _db.select(
      '''
      SELECT u.id, u.identifiant, u.nom
      FROM session s
      JOIN utilisateur u ON s.idUtilisateur = u.id
      WHERE s.token = ? AND s.expireLe > datetime('now')
      ''',
      [token],
    );
    return rows.isEmpty ? null : rows.first;
  }

  void deleteSession({required String token}) {
    _db.execute('DELETE FROM session WHERE token = ?', [token]);
  }

  // ---------- Tableau de bord ----------

  Map<String, Object?> getDashboard() {
    // Quatre compteurs calculés en une seule requête.
    final totaux = _db.select('''
      SELECT
        (SELECT COUNT(*) FROM article) AS articles,
        (SELECT COALESCE(SUM(quantite), 0) FROM stock) AS pieces,
        (SELECT COUNT(*) FROM stock WHERE quantite = 0) AS ruptures,
        (SELECT COUNT(*) FROM stock
          WHERE quantite > 0 AND quantite <= seuilAlerte) AS stocksFaibles
    ''').first;

    // Les lignes à surveiller : en rupture ou sous leur seuil d'alerte.
    final aSurveiller = _db.select('''
      SELECT s.id, a.nom AS article, t.libelle AS taille,
             s.quantite, s.seuilAlerte
      FROM stock s
      JOIN article a ON s.idArticle = a.id
      JOIN taille t ON s.idTaille = t.id
      WHERE s.quantite <= s.seuilAlerte
      ORDER BY s.quantite, a.nom
    ''');

    return {...totaux, 'aSurveiller': aSurveiller.toList()};
  }

  void dispose() {
    // Libère la connexion SQLite lors de l'arrêt du serveur.
    _db.dispose();
  }
}
