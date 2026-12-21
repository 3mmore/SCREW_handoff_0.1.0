import 'dart:io';

import '../lib/screw_server.dart';

Future<void> main() async {
  final host = Platform.environment['SCREW_BIND'] ?? '0.0.0.0';
  final port = int.tryParse(Platform.environment['SCREW_PORT'] ?? '') ??
      int.tryParse(Platform.environment['PORT'] ?? '') ??
      8765;
  final data =
      Platform.environment['SCREW_DATA_FILE'] ?? '.screw_server_data.json';
  final seconds =
      int.tryParse(Platform.environment['SCREW_TURN_SECONDS'] ?? '') ?? 40;
  final origins = (Platform.environment['SCREW_ALLOWED_ORIGINS'] ?? '*')
      .split(',')
      .map((value) => value.trim())
      .where((value) => value.isNotEmpty)
      .toSet();
  if (seconds < 5 || seconds > 180) {
    stderr.writeln('SCREW_TURN_SECONDS must be between 5 and 180');
    exitCode = 64;
    return;
  }
  final server = ScrewServer(
      dataFile: data, turnSeconds: seconds, allowedOrigins: origins);
  await server.start(address: host, port: port);
  stdout.writeln('SCREW backend listening on $host:${server.boundPort}');
  stdout.writeln('Health check: http://127.0.0.1:${server.boundPort}/health');
  ProcessSignal.sigint.watch().listen((_) async {
    await server.close();
    exit(0);
  });
  // Dart's SIGTERM watcher is unsupported on Windows. Windows launcher owns
  // and stops only its recorded process IDs; every accepted command is persisted.
  if (!Platform.isWindows) {
    ProcessSignal.sigterm.watch().listen((_) async {
      await server.close();
      exit(0);
    });
  }
}
