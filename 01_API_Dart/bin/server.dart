import 'dart:io';

import 'package:dart_apirest/api/api_handler.dart';
import 'package:dart_apirest/api/api_helpers.dart';
import 'package:dart_apirest/database/database_service.dart';
import 'package:shelf/shelf.dart';
import 'package:shelf/shelf_io.dart';

Future<void> main() async {
  final env = Platform.environment;

  // Prépare la base avant de construire et démarrer le serveur HTTP.
  // Le compte administrateur n'est lu qu'au premier démarrage (base vide).
  final dbService = DatabaseService(
    path: env['DB_PATH'] ?? 'breloque.db',
    adminIdentifiant: env['ADMIN_LOGIN'],
    adminPassword: env['ADMIN_PASSWORD'],
  );
  try {
    dbService.initialize();
  } on StateError catch (error) {
    stderr.writeln(error.message);
    exit(1);
  }

  final apiHandler = ApiHandler(dbService);
  final handler = const Pipeline()
      .addMiddleware(logRequests())
      .addMiddleware(corsHeaders)
      .addHandler(apiHandler.router);

  // HOST : 127.0.0.1 en local ou derrière un proxy, 0.0.0.0 pour tout exposer.
  final host = env['HOST'] ?? '127.0.0.1';
  final port = int.parse(env['PORT'] ?? '8080');
  final server = await serve(handler, host, port);
  print('API Breloque sur http://$host:${server.port}');

  ProcessSignal.sigint.watch().listen((_) async {
    // Fermer le serveur et la base lors de Ctrl+C.
    print('\nArrêt du serveur...');
    await server.close(force: true);
    dbService.dispose();
    exit(0);
  });
}
