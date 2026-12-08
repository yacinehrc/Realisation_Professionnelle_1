import 'package:shelf/shelf.dart';
import 'package:shelf_router/shelf_router.dart';

import '../database/database_service.dart';
import 'api_documentation.dart';
import 'api_helpers.dart';
import 'article_handler.dart';
import 'auth_handler.dart';
import 'categorie_handler.dart';
import 'stock_handler.dart';
import 'taille_handler.dart';

class ApiHandler {
  // Tous les gestionnaires partagent la même instance du service SQLite.
  ApiHandler(this._dbService);

  final DatabaseService _dbService;

  Handler get router {
    final auth = AuthHandler(_dbService);
    final articles = ArticleHandler(_dbService);
    final categories = CategorieHandler(_dbService);
    final tailles = TailleHandler(_dbService);
    final stocks = StockHandler(_dbService);

    final routes = Router()
      ..get('/', _rootHandler)
      // Connexion
      ..post('/auth/login', auth.login)
      ..post('/auth/logout', auth.logout)
      // Tableau de bord
      ..get('/dashboard', _dashboardHandler)
      // Stocks
      ..get('/stocks', stocks.getAll)
      ..post('/stocks', stocks.create)
      ..put('/stocks/<id>', stocks.update)
      ..delete('/stocks/<id>', stocks.delete)
      // Articles
      ..get('/articles', articles.getAll)
      ..get('/articles/<id>', articles.getOne)
      ..post('/articles', articles.create)
      ..put('/articles/<id>', articles.update)
      ..delete('/articles/<id>', articles.delete)
      // Catégories
      ..get('/categories', categories.getAll)
      ..post('/categories', categories.create)
      ..put('/categories/<id>', categories.update)
      ..delete('/categories/<id>', categories.delete)
      // Tailles
      ..get('/tailles', tailles.getAll)
      ..post('/tailles', tailles.create)
      ..put('/tailles/<id>', tailles.update)
      ..delete('/tailles/<id>', tailles.delete);

    // Les erreurs sont traduites en premier, puis la connexion est vérifiée.
    return const Pipeline()
        .addMiddleware(handleErrors)
        .addMiddleware(requireAuth(_dbService, _isPublic))
        .addHandler(routes.call);
  }

  // Routes accessibles sans connexion.
  bool _isPublic(Request request) {
    final path = request.url.path;
    if (path.isEmpty || path == 'auth/login') return true;
    // Catalogue (bonus) : lecture des articles, catégories et tailles.
    final catalogue =
        path == 'articles' ||
        path.startsWith('articles/') ||
        path == 'categories' ||
        path == 'tailles';
    return request.method == 'GET' && catalogue;
  }

  Response _dashboardHandler(Request request) =>
      jsonResponse(_dbService.getDashboard());

  Response _rootHandler(Request request) => Response.ok(
    ApiDocumentation.htmlContent,
    headers: {'Content-Type': 'text/html; charset=utf-8'},
  );
}
