import 'package:bcrypt/bcrypt.dart';
import 'package:shelf/shelf.dart';

import '../database/database_service.dart';
import 'api_helpers.dart';

// Lit le jeton envoyé dans l'en-tête « Authorization: Bearer <jeton> ».
String? readToken(Request request) {
  final header = request.headers['authorization'];
  if (header == null || !header.startsWith('Bearer ')) return null;
  return header.substring('Bearer '.length);
}

// Refuse toute requête non publique sans jeton de session valide.
Middleware requireAuth(
  DatabaseService dbService,
  bool Function(Request) isPublic,
) =>
    (innerHandler) => (request) {
      if (isPublic(request)) return innerHandler(request);

      final token = readToken(request);
      final utilisateur = token == null
          ? null
          : dbService.getSessionUtilisateur(token: token);
      if (utilisateur == null) {
        return textResponse('Connexion requise.\n', statusCode: 401);
      }
      return innerHandler(request);
    };

class AuthHandler {
  AuthHandler(this._dbService);

  final DatabaseService _dbService;

  Future<Response> login(Request request) async {
    final data = await readJson(request);
    final identifiant = readText(data, 'identifiant');
    // Le mot de passe n'est pas « nettoyé » : les espaces comptent.
    final motDePasse = data['motDePasse'];
    if (motDePasse is! String || motDePasse.isEmpty) {
      throw const FormatException('Champ manquant ou invalide : motDePasse');
    }

    final utilisateur = _dbService.getUtilisateur(identifiant: identifiant);
    // Même message dans les deux cas, pour ne pas révéler si l'identifiant existe.
    if (utilisateur == null ||
        !BCrypt.checkpw(motDePasse, utilisateur['motDePasse'] as String)) {
      return textResponse(
        'Identifiant ou mot de passe incorrect.\n',
        statusCode: 401,
      );
    }

    final token = _dbService.createSession(
      idUtilisateur: utilisateur['id'] as int,
    );
    return jsonResponse({'token': token, 'nom': utilisateur['nom']});
  }

  Response logout(Request request) {
    final token = readToken(request);
    if (token != null) _dbService.deleteSession(token: token);
    return textResponse('Déconnexion effectuée.\n');
  }
}
