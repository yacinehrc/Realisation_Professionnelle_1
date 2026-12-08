import 'dart:convert';
import 'dart:math';

import 'package:dart_apirest/api/api_handler.dart';
import 'package:dart_apirest/database/database_service.dart';
import 'package:shelf/shelf.dart';

// Mot de passe tiré au hasard à chaque test : aucun secret écrit dans le dépôt.
String _motDePasseAleatoire() {
  final random = Random.secure();
  return base64Url.encode(List<int>.generate(18, (_) => random.nextInt(256)));
}

class ApiTestClient {
  ApiTestClient() : this._(_motDePasseAleatoire());

  ApiTestClient._(this.motDePasse)
    : database = DatabaseService(
        path: ':memory:',
        adminIdentifiant: identifiant,
        adminPassword: motDePasse,
      )..initialize() {
    // Utilise le même routeur que le serveur, sans démarrer de serveur réseau.
    handler = ApiHandler(database).router;
  }

  // Compte administrateur de la base de test, en mémoire uniquement.
  static const identifiant = 'admin-test';
  final String motDePasse;

  final DatabaseService database;
  late final Handler handler;

  Future<Response> send(
    String method,
    String path, {
    String? body,
    String? token,
  }) async {
    return handler(
      Request(
        method,
        Uri.parse('http://localhost$path'),
        body: body,
        headers: {if (token != null) 'Authorization': 'Bearer $token'},
      ),
    );
  }

  // Se connecte avec le compte de test et renvoie le jeton.
  Future<String> login() async {
    final response = await send(
      'POST',
      '/auth/login',
      body: jsonEncode({'identifiant': identifiant, 'motDePasse': motDePasse}),
    );
    final data = jsonDecode(await response.readAsString());
    return data['token'] as String;
  }

  void close() => database.dispose();
}
