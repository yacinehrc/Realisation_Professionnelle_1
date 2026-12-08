import 'package:shelf/shelf.dart';

import '../database/database_service.dart';
import 'api_helpers.dart';

class StockHandler {
  StockHandler(this._dbService);

  final DatabaseService _dbService;

  // Renvoie les quantités exactes : route réservée aux personnes connectées.
  Response getAll(Request request) =>
      jsonResponse(_dbService.getStocks().toList());

  Future<Response> create(Request request) async {
    final data = await readJson(request);
    _dbService.addStock(
      // Les clés étrangères SQLite vérifieront l'article et la taille.
      idArticle: readInt(data, 'idArticle'),
      idTaille: readInt(data, 'idTaille'),
      quantite: _readPositif(data, 'quantite'),
      seuilAlerte: _readSeuil(data),
    );
    return textResponse('Stock créé.\n', statusCode: 201);
  }

  // Pour une autre taille, on crée une autre ligne plutôt que de la modifier.
  Future<Response> update(Request request) async {
    final id = readId(request);
    final data = await readJson(request);
    final updated = _dbService.updateStock(
      id: id,
      quantite: _readPositif(data, 'quantite'),
      seuilAlerte: _readSeuil(data),
    );
    return updated
        ? textResponse('Stock modifié.\n')
        : textResponse('Stock introuvable.\n', statusCode: 404);
  }

  Response delete(Request request) =>
      _dbService.deleteStock(id: readId(request))
      ? textResponse('Stock supprimé.\n')
      : textResponse('Stock introuvable.\n', statusCode: 404);

  int _readPositif(Map<String, dynamic> data, String field) {
    final value = readInt(data, field);
    // Vérifié ici pour un message clair, et aussi par le CHECK de la table.
    if (value < 0) {
      throw FormatException('Le champ $field ne peut pas être négatif.');
    }
    return value;
  }

  // Le seuil est facultatif : 5 par défaut.
  int _readSeuil(Map<String, dynamic> data) =>
      data['seuilAlerte'] == null ? 5 : _readPositif(data, 'seuilAlerte');
}
