import 'dart:convert';
import 'dart:io';

import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:logging/logging.dart';
import 'package:path_provider/path_provider.dart';
import 'package:powersync/powersync.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:terrestrial_forest_monitor/config.dart';
import 'package:terrestrial_forest_monitor/services/powersync.dart'
    show SupabaseConnector, uploadBatchLimit;
import 'package:terrestrial_forest_monitor/services/schema.dart' show schema;

/// Runs the real [SupabaseConnector.uploadData] against the production API
/// and checks that many local saves of one record reach the server as a few
/// merged PATCHes carrying the latest state.
///
/// No PowerSync sync stream is opened: the test record is fetched over REST
/// and seeded into a fresh local database, so the device's own app data is
/// not touched. The record's properties, note and local_updated_at are
/// restored over REST in `finally`, whatever the outcome.
///
///   flutter test integration_test/upload_coalescing_test.dart -d <device>
///
/// Credentials: TFM_TEST_EMAIL / TFM_TEST_PASSWORD from `.env`.
const _cluster = '1000000070';
const _plot = '3';
const _marker = '__upload_coalescing_test';
const _saves = 300;
const _noteEvery = 50;

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('300 local saves are uploaded as merged PATCHes', (tester) async {
    await dotenv.load();
    final email = dotenv.env['TFM_TEST_EMAIL'] ?? '';
    final password = dotenv.env['TFM_TEST_PASSWORD'] ?? '';
    expect(email, isNotEmpty, reason: 'TFM_TEST_EMAIL missing in .env');

    final server = AppConfig.servers.firstWhere((s) => s['supabaseUrl'] == 'https://ci.thuenen.de');
    await Supabase.initialize(url: server['supabaseUrl']!, anonKey: server['anonKey']!);
    final client = Supabase.instance.client;
    await client.auth.signInWithPassword(email: email, password: password);

    Future<Map<String, dynamic>> fetchRecord() async {
      final rows = await client.from('records').select().eq('cluster_name', _cluster).eq('plot_name', _plot);
      expect(rows, hasLength(1), reason: 'test record $_cluster/$_plot not visible');
      return Map<String, dynamic>.from(rows.single);
    }

    final original = await fetchRecord();
    final id = original['id'] as String;
    expect(original['completed_at_administration'], isNull,
        reason: 'record is accepted; a properties write would fire the archive trigger');
    final originalProps = Map<String, dynamic>.from(original['properties'] as Map);
    expect(originalProps.containsKey(_marker), isFalse, reason: 'leftover from an earlier run');

    final dir = await getTemporaryDirectory();
    final path = '${dir.path}/upload_coalescing_test.db';
    for (final suffix in ['', '-wal', '-shm']) {
      final f = File('$path$suffix');
      if (f.existsSync()) f.deleteSync();
    }
    final db = PowerSyncDatabase(schema: schema, path: path);
    await db.initialize();

    final logLines = <String>[];
    final logSub = Logger.root.onRecord.listen((r) {
      if (r.loggerName == 'powersync-supabase') logLines.add(r.message);
    });

    try {
      // Seed the server row as synced data (no ps_crud entry). Nested JSON
      // columns are stored as text, as PowerSync does.
      final data = <String, dynamic>{
        for (final e in original.entries)
          if (e.key != 'id') e.key: (e.value is Map || e.value is List) ? jsonEncode(e.value) : e.value,
      };
      await db.execute('INSERT INTO ps_data__records (id, data) VALUES (?, ?)', [id, jsonEncode(data)]);
      final seeded = await db.get('SELECT properties FROM records WHERE id = ?', [id]);
      expect(jsonDecode(seeded['properties'] as String), originalProps);
      expect((await db.get('SELECT count(*) AS n FROM ps_crud'))['n'], 0);

      // What the form does: one UPDATE per save, plus occasional note edits.
      for (var i = 1; i <= _saves; i++) {
        await db.execute('UPDATE records SET properties = ?, local_updated_at = ? WHERE id = ?', [
          jsonEncode({...originalProps, _marker: i}),
          DateTime.now().toUtc().toIso8601String(),
          id,
        ]);
        if (i % _noteEvery == 0) {
          await db.execute('UPDATE records SET note = ? WHERE id = ?', ['coalescing test $i', id]);
        }
      }
      final queued = (await db.get('SELECT count(*) AS n FROM ps_crud'))['n'] as int;
      expect(queued, _saves + _saves ~/ _noteEvery);

      var rounds = 0;
      while ((await db.get('SELECT count(*) AS n FROM ps_crud'))['n'] as int > 0) {
        expect(rounds, lessThan(10), reason: 'queue does not drain');
        await SupabaseConnector().uploadData(db);
        rounds++;
      }
      final merges = logLines.where((l) => l.contains('merged into')).toList();
      // ignore: avoid_print
      print('queued=$queued rounds=$rounds merges=$merges');

      expect(rounds, (queued / uploadBatchLimit).ceil());
      expect(merges, hasLength(rounds));
      expect(merges.every((l) => l.endsWith('merged into 1 requests')), isTrue);
      expect((await db.get('SELECT count(*) AS n FROM upload_failures'))['n'], 0);

      final after = await fetchRecord();
      expect((after['properties'] as Map)[_marker], _saves);
      expect(after['note'], 'coalescing test $_saves');
    } finally {
      await logSub.cancel();
      await client
          .from('records')
          .update({
            'properties': originalProps,
            'note': original['note'],
            'local_updated_at': original['local_updated_at'],
          })
          .eq('id', id);
      final restored = await fetchRecord();
      // ignore: avoid_print
      print('restored: marker=${(restored['properties'] as Map).containsKey(_marker)} '
          'note=${restored['note']}');
      expect(restored['properties'], originalProps);
      expect(restored['note'], original['note']);
      await db.close();
    }
  });
}
