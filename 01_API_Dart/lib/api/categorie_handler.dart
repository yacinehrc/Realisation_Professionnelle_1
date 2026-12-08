import 'package:shelf/shelf.dart';

import '../database/database_service.dart';
import 'api_helpers.dart';

class CategorieHandler {
  // Le gestionnaire réutilise le service initialisé par l'application.
  CategorieHandler(this._dbService);

  final DatabaseService _dbService;

  Response getAll(Request request) =>
      jsonResponse(_dbService.getCategories().toList());

  Future<Response> create(Request request) async {
    final data = await readJson(request);
    _dbService.addCategorie(libelle: readText(data, 'libelle'));
    return textResponse('Catégorie créée.\n', statusCode: 201);
  }

  Future<Response> update(Request request) async {
    // L'identifiant vient de l'URL, le nouveau libellé du corps JSON.
    final id = readId(request);
    final data = await readJson(request);
    final libelle = readText(data, 'libelle');
    return _dbService.updateCategorie(id: id, libelle: libelle)
        ? textResponse('Catégorie modifiée.\n')
        : textResponse('Catégorie introuvable.\n', statusCode: 404);
  }

  // Une catégorie utilisée par un article est protégée par SQLite (409).
  Response delete(Request request) =>
      _dbService.deleteCategorie(id: readId(request))
      ? textResponse('Catégorie supprimée.\n')
      : textResponse('Catégorie introuvable.\n', statusCode: 404);
}
