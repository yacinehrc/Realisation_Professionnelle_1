import 'dart:convert';

import 'package:dart_apirest/database/database_service.dart';
import 'package:shelf/shelf.dart';
import 'package:test/test.dart';

import 'support/api_test_client.dart';

// Décode le corps JSON d'une réponse.
Future<dynamic> lireJson(Response response) async =>
    jsonDecode(await response.readAsString());

// Données d'exemple créées par DatabaseService au démarrage :
// - catégories : 1 T-shirt, 2 Sweat, 3 Pantalon (inutilisée), 4 Veste ;
// - tailles : 1 XS (inutilisée), 2 S, 3 M, 4 L, 5 XL ;
// - articles : 1 T-shirt Essentiel, 2 Sweat Breloque, 3 Veste Workwear ;
// - stocks : 1 (art. 1, S, 12), 2 (art. 1, M, 20), 3 (art. 1, L, 0),
//            4 (art. 2, M, 5), 5 (art. 2, L, 3), 6 (art. 3, L, 2).
void main() {
  late ApiTestClient api;

  // Chaque test repart des données d'exemple.
  setUp(() => api = ApiTestClient());
  tearDown(() => api.close());

  group('Compte administrateur', () {
    test('une base vide sans ADMIN_LOGIN ni ADMIN_PASSWORD est refusée', () {
      final db = DatabaseService(path: ':memory:');
      expect(db.initialize, throwsStateError);
    });

    test('un mot de passe trop court est refusé', () {
      final db = DatabaseService(
        path: ':memory:',
        adminIdentifiant: 'admin-test',
        adminPassword: 'court',
      );
      expect(db.initialize, throwsStateError);
    });
  });

  group('Connexion', () {
    test('POST /auth/login renvoie 200, un jeton et le nom', () async {
      final response = await api.send(
        'POST',
        '/auth/login',
        body: jsonEncode({
          'identifiant': ApiTestClient.identifiant,
          'motDePasse': api.motDePasse,
        }),
      );

      expect(response.statusCode, 200);
      final data = await lireJson(response);
      expect(data['token'], isA<String>());
      expect(data['token'], isNotEmpty);
      expect(data['nom'], 'Administrateur');
    });

    test('un mauvais mot de passe renvoie 401', () async {
      final response = await api.send(
        'POST',
        '/auth/login',
        body: jsonEncode({
          'identifiant': ApiTestClient.identifiant,
          'motDePasse': 'faux',
        }),
      );
      expect(response.statusCode, 401);
    });

    test('un identifiant inconnu renvoie 401', () async {
      final response = await api.send(
        'POST',
        '/auth/login',
        body: jsonEncode({
          'identifiant': 'inconnu',
          'motDePasse': api.motDePasse,
        }),
      );
      expect(response.statusCode, 401);
    });

    test('un champ manquant renvoie 400', () async {
      final response = await api.send(
        'POST',
        '/auth/login',
        body: jsonEncode({'identifiant': ApiTestClient.identifiant}),
      );
      expect(response.statusCode, 400);
    });

    test('POST /auth/logout renvoie 200 et le jeton est refusé', () async {
      final token = await api.login();
      final logout = await api.send('POST', '/auth/logout', token: token);
      expect(logout.statusCode, 200);

      final response = await api.send('GET', '/stocks', token: token);
      expect(response.statusCode, 401);
    });

    test('un jeton inventé renvoie 401', () async {
      final response = await api.send('GET', '/stocks', token: 'faux-jeton');
      expect(response.statusCode, 401);
    });
  });

  group('Routes de gestion sans jeton', () {
    const routes = [
      ('POST', '/auth/logout'),
      ('GET', '/dashboard'),
      ('GET', '/stocks'),
      ('POST', '/stocks'),
      ('PUT', '/stocks/1'),
      ('DELETE', '/stocks/1'),
      ('POST', '/articles'),
      ('PUT', '/articles/1'),
      ('DELETE', '/articles/1'),
      ('POST', '/categories'),
      ('PUT', '/categories/1'),
      ('DELETE', '/categories/1'),
      ('POST', '/tailles'),
      ('PUT', '/tailles/1'),
      ('DELETE', '/tailles/1'),
    ];

    for (final (method, path) in routes) {
      test('$method $path renvoie 401', () async {
        final response = await api.send(method, path, body: '{}');
        expect(response.statusCode, 401);
      });
    }
  });

  group('Tableau de bord', () {
    test('GET /dashboard renvoie les quatre compteurs', () async {
      final token = await api.login();
      final response = await api.send('GET', '/dashboard', token: token);

      expect(response.statusCode, 200);
      final data = await lireJson(response);
      expect(data['articles'], 3);
      expect(data['pieces'], 42);
      expect(data['ruptures'], 1);
      expect(data['stocksFaibles'], 3);
      // La rupture et les trois stocks faibles sont à surveiller.
      expect(data['aSurveiller'], hasLength(4));
    });
  });

  group('Stocks', () {
    late String token;
    setUp(() async => token = await api.login());

    Future<Response> postStock(Map<String, Object> data) =>
        api.send('POST', '/stocks', token: token, body: jsonEncode(data));

    test('GET /stocks renvoie les quantités et les seuils', () async {
      final response = await api.send('GET', '/stocks', token: token);

      expect(response.statusCode, 200);
      final data = await lireJson(response) as List;
      expect(data, hasLength(6));
      for (final ligne in data) {
        expect(ligne['quantite'], isA<int>());
        expect(ligne['seuilAlerte'], isA<int>());
      }
    });

    test('POST /stocks crée une ligne (201)', () async {
      final response = await postStock({
        'idArticle': 1,
        'idTaille': 5,
        'quantite': 8,
        'seuilAlerte': 3,
      });
      expect(response.statusCode, 201);

      final liste = await lireJson(
        await api.send('GET', '/stocks', token: token),
      );
      expect(liste, hasLength(7));
    });

    test('POST /stocks refuse une quantité négative (400)', () async {
      final response = await postStock({
        'idArticle': 1,
        'idTaille': 5,
        'quantite': -3,
      });
      expect(response.statusCode, 400);
    });

    test('POST /stocks refuse un seuil négatif (400)', () async {
      final response = await postStock({
        'idArticle': 1,
        'idTaille': 5,
        'quantite': 3,
        'seuilAlerte': -1,
      });
      expect(response.statusCode, 400);
    });

    test('POST /stocks refuse un doublon (409)', () async {
      // Le T-shirt Essentiel a déjà une ligne en taille S.
      final response = await postStock({
        'idArticle': 1,
        'idTaille': 2,
        'quantite': 4,
      });
      expect(response.statusCode, 409);
    });

    test('POST /stocks refuse un article inexistant (409)', () async {
      final response = await postStock({
        'idArticle': 99,
        'idTaille': 2,
        'quantite': 4,
      });
      expect(response.statusCode, 409);
    });

    test('POST /stocks refuse une taille inexistante (409)', () async {
      final response = await postStock({
        'idArticle': 1,
        'idTaille': 99,
        'quantite': 4,
      });
      expect(response.statusCode, 409);
    });

    test('PUT /stocks/<id> modifie la quantité et le seuil (200)', () async {
      final response = await api.send(
        'PUT',
        '/stocks/3',
        token: token,
        body: jsonEncode({'quantite': 15, 'seuilAlerte': 4}),
      );
      expect(response.statusCode, 200);

      final liste =
          await lireJson(await api.send('GET', '/stocks', token: token))
              as List;
      final ligne = liste.firstWhere((l) => l['id'] == 3);
      expect(ligne['quantite'], 15);
      expect(ligne['seuilAlerte'], 4);
    });

    test('PUT /stocks/<id> inconnu renvoie 404', () async {
      final response = await api.send(
        'PUT',
        '/stocks/999',
        token: token,
        body: jsonEncode({'quantite': 15}),
      );
      expect(response.statusCode, 404);
    });

    test('DELETE /stocks/<id> supprime la ligne (200)', () async {
      final response = await api.send('DELETE', '/stocks/1', token: token);
      expect(response.statusCode, 200);

      final liste = await lireJson(
        await api.send('GET', '/stocks', token: token),
      );
      expect(liste, hasLength(5));
    });

    test('DELETE /stocks/<id> inconnu renvoie 404', () async {
      final response = await api.send('DELETE', '/stocks/999', token: token);
      expect(response.statusCode, 404);
    });
  });

  group('Articles', () {
    late String token;
    setUp(() async => token = await api.login());

    const polo = {'nom': 'Polo Piqué', 'prix': 34.9, 'idCategorie': 1};

    Future<Response> envoyerArticle(
      String method,
      String path,
      Map<String, Object?> data,
    ) => api.send(method, path, token: token, body: jsonEncode(data));

    test('POST /articles crée un article (201)', () async {
      final response = await envoyerArticle('POST', '/articles', polo);
      expect(response.statusCode, 201);

      final liste = await lireJson(await api.send('GET', '/articles')) as List;
      expect(liste, hasLength(4));
      expect(liste.map((a) => a['nom']), contains('Polo Piqué'));
    });

    test('POST /articles refuse un nom vide (400)', () async {
      final response = await envoyerArticle('POST', '/articles', {
        ...polo,
        'nom': '   ',
      });
      expect(response.statusCode, 400);
    });

    test('POST /articles refuse un prix négatif (400)', () async {
      final response = await envoyerArticle('POST', '/articles', {
        ...polo,
        'prix': -5,
      });
      expect(response.statusCode, 400);
    });

    test('POST /articles refuse un prix non numérique (400)', () async {
      final response = await envoyerArticle('POST', '/articles', {
        ...polo,
        'prix': 'gratuit',
      });
      expect(response.statusCode, 400);
    });

    test('POST /articles refuse une catégorie manquante (400)', () async {
      final response = await envoyerArticle('POST', '/articles', {
        'nom': 'Polo Piqué',
        'prix': 34.9,
      });
      expect(response.statusCode, 400);
    });

    test('POST /articles refuse une catégorie inexistante (409)', () async {
      final response = await envoyerArticle('POST', '/articles', {
        ...polo,
        'idCategorie': 99,
      });
      expect(response.statusCode, 409);
    });

    test('PUT /articles/<id> modifie l\'article (200)', () async {
      final response = await envoyerArticle('PUT', '/articles/1', {
        'nom': 'T-shirt Essentiel',
        'prix': 24.9,
        'idCategorie': 1,
      });
      expect(response.statusCode, 200);

      final article = await lireJson(await api.send('GET', '/articles/1'));
      expect(article['prix'], 24.9);
    });

    test('PUT /articles/<id> inconnu renvoie 404', () async {
      final response = await envoyerArticle('PUT', '/articles/999', polo);
      expect(response.statusCode, 404);
    });

    test('PUT /articles/<id> refuse un prix invalide (400)', () async {
      final response = await envoyerArticle('PUT', '/articles/1', {
        ...polo,
        'prix': -1,
      });
      expect(response.statusCode, 400);
    });

    test('PUT /articles/<id> refuse une catégorie inexistante (409)', () async {
      final response = await envoyerArticle('PUT', '/articles/1', {
        ...polo,
        'idCategorie': 99,
      });
      expect(response.statusCode, 409);
    });

    test('DELETE /articles/<id> supprime aussi ses stocks (200)', () async {
      final response = await api.send('DELETE', '/articles/1', token: token);
      expect(response.statusCode, 200);

      // L'article 1 avait trois lignes de stock : il en reste trois sur six.
      final stocks =
          await lireJson(await api.send('GET', '/stocks', token: token))
              as List;
      expect(stocks, hasLength(3));
      expect(stocks.where((s) => s['idArticle'] == 1), isEmpty);
    });

    test('DELETE /articles/<id> inconnu renvoie 404', () async {
      final response = await api.send('DELETE', '/articles/999', token: token);
      expect(response.statusCode, 404);
    });
  });

  // Les catégories et les tailles suivent exactement le même contrat.
  const ressources = [
    // (chemin, id inutilisé, id encore utilisé)
    ('categories', 3, 1), // Pantalon libre, T-shirt utilisé par un article
    ('tailles', 1, 4), // XS libre, L utilisée dans un stock
  ];

  for (final (chemin, idLibre, idUtilise) in ressources) {
    group('/$chemin', () {
      late String token;
      setUp(() async => token = await api.login());

      Future<Response> envoyer(String method, String path, [Object? data]) =>
          api.send(
            method,
            path,
            token: token,
            body: data == null ? null : jsonEncode(data),
          );

      test('POST /$chemin crée une ligne (201)', () async {
        final response = await envoyer('POST', '/$chemin', {
          'libelle': 'Nouveau',
        });
        expect(response.statusCode, 201);

        final liste = await lireJson(await api.send('GET', '/$chemin')) as List;
        expect(liste.map((l) => l['libelle']), contains('Nouveau'));
      });

      test('POST /$chemin refuse un libellé vide (400)', () async {
        final response = await envoyer('POST', '/$chemin', {'libelle': ' '});
        expect(response.statusCode, 400);
      });

      test('PUT /$chemin/<id> modifie le libellé (200)', () async {
        final response = await envoyer('PUT', '/$chemin/$idLibre', {
          'libelle': 'Renommé',
        });
        expect(response.statusCode, 200);

        final liste = await lireJson(await api.send('GET', '/$chemin')) as List;
        final ligne = liste.firstWhere((l) => l['id'] == idLibre);
        expect(ligne['libelle'], 'Renommé');
      });

      test('PUT /$chemin/<id> refuse un libellé vide (400)', () async {
        final response = await envoyer('PUT', '/$chemin/$idLibre', {
          'libelle': '',
        });
        expect(response.statusCode, 400);
      });

      test('PUT /$chemin/<id> inconnu renvoie 404', () async {
        final response = await envoyer('PUT', '/$chemin/999', {
          'libelle': 'Renommé',
        });
        expect(response.statusCode, 404);
      });

      test('DELETE /$chemin/<id> inutilisé renvoie 200', () async {
        final response = await envoyer('DELETE', '/$chemin/$idLibre');
        expect(response.statusCode, 200);
      });

      test('DELETE /$chemin/<id> inconnu renvoie 404', () async {
        final response = await envoyer('DELETE', '/$chemin/999');
        expect(response.statusCode, 404);
      });

      test('DELETE /$chemin/<id> encore utilisé renvoie 409', () async {
        final response = await envoyer('DELETE', '/$chemin/$idUtilise');
        expect(response.statusCode, 409);
      });
    });
  }

  group('Catalogue public', () {
    test('GET /articles fonctionne sans jeton', () async {
      final response = await api.send('GET', '/articles');

      expect(response.statusCode, 200);
      expect(response.headers['content-type'], contains('application/json'));
      expect(await lireJson(response), hasLength(3));
    });

    test('GET /articles?categorie=2 ne renvoie que les sweats', () async {
      final response = await api.send('GET', '/articles?categorie=2');

      expect(response.statusCode, 200);
      final liste = await lireJson(response) as List;
      expect(liste, hasLength(1));
      expect(liste.first['nom'], 'Sweat Breloque');
    });

    test('GET /articles?categorie=abc renvoie 400', () async {
      final response = await api.send('GET', '/articles?categorie=abc');
      expect(response.statusCode, 400);
    });

    test('GET /articles/<id> renvoie la fiche et ses tailles', () async {
      final response = await api.send('GET', '/articles/1');

      expect(response.statusCode, 200);
      final article = await lireJson(response);
      expect(article['nom'], 'T-shirt Essentiel');
      // Les quantités exactes ne sont pas exposées, seulement la disponibilité.
      expect(article['tailles'], [
        {'idTaille': 2, 'taille': 'S', 'disponible': true},
        {'idTaille': 3, 'taille': 'M', 'disponible': true},
        {'idTaille': 4, 'taille': 'L', 'disponible': false},
      ]);
    });

    test('GET /articles/abc renvoie 400', () async {
      final response = await api.send('GET', '/articles/abc');
      expect(response.statusCode, 400);
    });

    test('GET /articles/999 renvoie 404', () async {
      final response = await api.send('GET', '/articles/999');
      expect(response.statusCode, 404);
    });

    test('GET /categories fonctionne sans jeton', () async {
      final response = await api.send('GET', '/categories');

      expect(response.statusCode, 200);
      expect(await lireJson(response), hasLength(4));
    });

    test('GET /tailles renvoie les tailles dans l\'ordre', () async {
      final response = await api.send('GET', '/tailles');

      expect(response.statusCode, 200);
      final liste = await lireJson(response) as List;
      expect(liste.map((t) => t['libelle']), ['XS', 'S', 'M', 'L', 'XL']);
    });
  });

  group('Divers', () {
    test('un chemin inconnu avec jeton renvoie 404', () async {
      final token = await api.login();
      final response = await api.send('GET', '/inconnu', token: token);
      expect(response.statusCode, 404);
    });

    test('un message accentué est annoncé en text/plain', () async {
      final token = await api.login();
      final response = await api.send(
        'POST',
        '/categories',
        token: token,
        body: jsonEncode({'libelle': 'Chemise'}),
      );

      expect(response.statusCode, 201);
      expect(response.headers['content-type'], 'text/plain; charset=utf-8');
      expect(await response.readAsString(), 'Catégorie créée.\n');
    });
  });
}
