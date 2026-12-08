import 'package:shelf/shelf.dart';

import '../database/database_service.dart';
import 'api_helpers.dart';

class ArticleHandler {
  ArticleHandler(this._dbService);

  final DatabaseService _dbService;

  // GET /articles ou GET /articles?categorie=2
  Response getAll(Request request) {
    final filtre = request.url.queryParameters['categorie'];
    int? idCategorie;
    if (filtre != null) {
      idCategorie = int.tryParse(filtre);
      if (idCategorie == null) {
        throw const FormatException('Paramètre categorie invalide.');
      }
    }
    return jsonResponse(
      _dbService.getArticles(idCategorie: idCategorie).toList(),
    );
  }

  // GET /articles/<id> : la fiche avec ses tailles disponibles.
  Response getOne(Request request) {
    final article = _dbService.getArticle(id: readId(request));
    return article == null
        ? textResponse('Article introuvable.\n', statusCode: 404)
        : jsonResponse(article);
  }

  Future<Response> create(Request request) async {
    final data = await readJson(request);
    _dbService.addArticle(
      nom: readText(data, 'nom'),
      description: readOptionalText(data, 'description'),
      prix: _readPrix(data),
      image: readOptionalText(data, 'image'),
      // SQLite vérifiera que la catégorie existe (sinon 409).
      idCategorie: readInt(data, 'idCategorie'),
    );
    return textResponse('Article créé.\n', statusCode: 201);
  }

  Future<Response> update(Request request) async {
    final id = readId(request);
    final data = await readJson(request);
    final updated = _dbService.updateArticle(
      id: id,
      nom: readText(data, 'nom'),
      description: readOptionalText(data, 'description'),
      prix: _readPrix(data),
      image: readOptionalText(data, 'image'),
      idCategorie: readInt(data, 'idCategorie'),
    );
    return updated
        ? textResponse('Article modifié.\n')
        : textResponse('Article introuvable.\n', statusCode: 404);
  }

  // Les lignes de stock de l'article sont supprimées avec lui (CASCADE).
  Response delete(Request request) =>
      _dbService.deleteArticle(id: readId(request))
      ? textResponse('Article supprimé.\n')
      : textResponse('Article introuvable.\n', statusCode: 404);

  double _readPrix(Map<String, dynamic> data) {
    final prix = data['prix'];
    // JSON peut envoyer 20 (entier) ou 19.9 (décimal) : num accepte les deux.
    if (prix is! num || prix < 0) {
      throw const FormatException('Champ manquant ou invalide : prix');
    }
    return prix.toDouble();
  }
}
