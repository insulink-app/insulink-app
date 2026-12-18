import 'package:insulink/src/google_health/google_health_importer.dart';

/// Stands in for the Health Connect reader: hands out [reply], or throws when
/// [failure] is set, and counts how often it was asked.
class ScriptedImporter implements GoogleHealthImporter {
  ScriptedImporter({this.reply, this.failure, this.historyMissing = false});

  final GoogleHealthImport? reply;
  final Object? failure;
  final bool historyMissing;
  int reads = 0;

  @override
  Future<GoogleHealthImport> import() async {
    reads++;
    if (failure != null) {
      throw failure!;
    }
    return reply!;
  }

  @override
  Future<GoogleHealthImport> importRecent() => import();

  @override
  Future<GoogleHealthImport> importBetween(DateTime start, DateTime end) =>
      import();

  @override
  Future<bool> backgroundReadsMissing() async => false;

  @override
  Future<bool> historyReadsMissing() async => historyMissing;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
