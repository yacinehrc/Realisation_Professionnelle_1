import 'package:shelf/shelf.dart';

import '../database/database_service.dart';
import 'api_helpers.dart';

class TailleHandler {
  TailleHandler(this._dbService);

  final DatabaseService _dbService;

  Response getAll(Request request) =>
      jsonResponse(_dbService.getTailles().toList());

  Future<Response> create(Request request) async {
    final data = await readJson(request);
    _dbService.addTaille(libelle: readText(data, 'libelle'));
    return textResponse('Taille créée.\n', statusCode: 201);
  }

  Future<Response> update(Request request) async {
    final id = readId(request);
    final data = await readJson(request);
    final libelle = readText(data, 'libelle');
    return _dbService.updateTaille(id: id, libelle: libelle)
        ? textResponse('Taille modifiée.\n')
        : textResponse('Taille introuvable.\n', statusCode: 404);
  }

  // Une taille utilisée dans un stock est protégée par SQLite (409).
  Response delete(Request request) =>
      _dbService.deleteTaille(id: readId(request))
      ? textResponse('Taille supprimée.\n')
      : textResponse('Taille introuvable.\n', statusCode: 404);
}
