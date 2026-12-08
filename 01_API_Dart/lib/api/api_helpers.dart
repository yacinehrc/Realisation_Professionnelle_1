import 'dart:convert';
import 'dart:io';

import 'package:shelf/shelf.dart';
import 'package:shelf_router/shelf_router.dart';
import 'package:sqlite3/sqlite3.dart';

Middleware get handleErrors =>
    (innerHandler) => (request) async {
      try {
        return await innerHandler(request);
      } on FormatException catch (error) {
        // Une entrée invalide est une erreur imputable à la requête cliente.
        return textResponse(error.message, statusCode: 400);
      } on SqliteException catch (error, stackTrace) {
        switch (error.extendedResultCode) {
          case 787: // clé étrangère : référence inexistante ou encore utilisée
            return textResponse(
              'Référence inexistante ou encore utilisée.',
              statusCode: 409,
            );
          case 2067: // UNIQUE : la ligne existe déjà
            return textResponse('Cette ligne existe déjà.', statusCode: 409);
          case 275: // CHECK : valeur refusée par la base (valeur négative)
            return textResponse('Valeur refusée par la base.', statusCode: 400);
        }
        // Journaliser le détail côté serveur sans le révéler dans la réponse.
        stderr.writeln('Database error: $error\n$stackTrace');
        return textResponse('Erreur interne du serveur.', statusCode: 500);
      } catch (error, stackTrace) {
        stderr.writeln('API error: $error\n$stackTrace');
        return textResponse('Erreur interne du serveur.', statusCode: 500);
      }
    };

// Autorise le site React, servi sur un autre port, à appeler l'API.
Middleware get corsHeaders {
  const headers = {
    'Access-Control-Allow-Origin': '*',
    'Access-Control-Allow-Methods': 'GET, POST, PUT, DELETE, OPTIONS',
    'Access-Control-Allow-Headers': 'Content-Type, Authorization',
  };
  return (innerHandler) => (request) async {
    // Le navigateur envoie une requête OPTIONS avant les requêtes avec jeton.
    if (request.method == 'OPTIONS') {
      return Response.ok(null, headers: headers);
    }
    final response = await innerHandler(request);
    return response.change(headers: headers);
  };
}

// Réponse texte avec un type explicite : sans lui, Shelf annonce
// « application/octet-stream » dès que le message contient un accent.
Response textResponse(String message, {int statusCode = 200}) => Response(
  statusCode,
  body: message,
  headers: {'Content-Type': 'text/plain; charset=utf-8'},
);

// Toutes les réponses JSON partagent le même format.
Response jsonResponse(Object data) => Response.ok(
  jsonEncode(data),
  headers: {'Content-Type': 'application/json; charset=utf-8'},
);

Future<Map<String, dynamic>> readJson(Request request) async {
  final Object? data;
  try {
    // Le corps Shelf est asynchrone et doit être décodé avant validation.
    data = jsonDecode(await request.readAsString());
  } on FormatException {
    throw const FormatException('Corps JSON invalide.');
  }
  if (data is! Map<String, dynamic>) {
    throw const FormatException('Un objet JSON est attendu.');
  }
  return data;
}

int readId(Request request) {
  // Un identifiant absent ou non numérique est traité comme une entrée invalide.
  final id = int.tryParse(request.params['id'] ?? '');
  if (id == null) throw const FormatException('Identifiant invalide.');
  return id;
}

// Champ texte obligatoire et non vide.
String readText(Map<String, dynamic> data, String field) {
  final value = data[field];
  if (value is! String || value.trim().isEmpty) {
    throw FormatException('Champ manquant ou invalide : $field');
  }
  return value.trim();
}

// Champ texte facultatif : absent, null ou vide donne null.
String? readOptionalText(Map<String, dynamic> data, String field) {
  final value = data[field];
  if (value == null) return null;
  if (value is! String) {
    throw FormatException('Champ invalide : $field');
  }
  return value.trim().isEmpty ? null : value.trim();
}

// Champ entier obligatoire.
int readInt(Map<String, dynamic> data, String field) {
  final value = data[field];
  if (value is! int) {
    throw FormatException('Champ manquant ou invalide : $field');
  }
  return value;
}
