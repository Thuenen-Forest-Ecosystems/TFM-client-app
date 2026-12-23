import 'package:flutter_test/flutter_test.dart';
import 'package:powersync/powersync.dart' show CrudEntry, UpdateType;
import 'package:terrestrial_forest_monitor/services/crud_coalescing.dart';
import 'package:terrestrial_forest_monitor/services/powersync.dart' show isNoOpPatchPayload;

var _nextId = 1;

CrudEntry patch(String id, Map<String, dynamic>? data, {String table = 'records'}) =>
    CrudEntry(_nextId++, UpdateType.patch, table, id, _nextId, data);

CrudEntry put(String id, Map<String, dynamic> data, {String table = 'records'}) =>
    CrudEntry(_nextId++, UpdateType.put, table, id, _nextId, data);

CrudEntry delete(String id, {String table = 'records'}) =>
    CrudEntry(_nextId++, UpdateType.delete, table, id, _nextId, null);

String describe(CrudEntry e) => '${e.op.name} ${e.table}/${e.id}';

void main() {
  test('many saves of one record become one PATCH with the latest values', () {
    final entries = [
      for (var i = 1; i <= 1000; i++)
        patch('A', {'properties': '{"tree":$i}', 'local_updated_at': 't$i'}),
    ];
    final out = coalesceCrudEntries(entries);
    expect(out, hasLength(1));
    expect(out.single.op, UpdateType.patch);
    expect(out.single.opData, {'properties': '{"tree":1000}', 'local_updated_at': 't1000'});
  });

  test('columns from different saves are united, later values win', () {
    final out = coalesceCrudEntries([
      patch('A', {'properties': 'p1', 'validation_errors': 'v1'}),
      patch('A', {'completed_at_troop': 'c'}),
      patch('A', {'properties': 'p2'}),
    ]);
    expect(out.single.opData, {'properties': 'p2', 'validation_errors': 'v1', 'completed_at_troop': 'c'});
  });

  test('a later null clears the column', () {
    final out = coalesceCrudEntries([
      patch('A', {'plausibility_errors': 'x'}),
      patch('A', {'plausibility_errors': null}),
    ]);
    expect(out.single.opData!.containsKey('plausibility_errors'), isTrue);
    expect(out.single.opData!['plausibility_errors'], isNull);
  });

  test('interleaved records: one PATCH each, order of first occurrence kept', () {
    final out = coalesceCrudEntries([
      patch('A', {'properties': 'a1'}),
      patch('B', {'properties': 'b1'}),
      patch('A', {'properties': 'a2'}),
      patch('B', {'properties': 'b2'}),
    ]);
    expect(out.map(describe), ['patch records/A', 'patch records/B']);
    expect(out[0].opData!['properties'], 'a2');
    expect(out[1].opData!['properties'], 'b2');
  });

  test('same id in different tables is not merged', () {
    final out = coalesceCrudEntries([
      patch('X', {'a': 1}),
      patch('X', {'a': 2}, table: 'other'),
    ]);
    expect(out, hasLength(2));
  });

  test('a PUT is a barrier for other rows', () {
    final out = coalesceCrudEntries([
      patch('A', {'properties': 'a1'}),
      put('M', {'records_id': 'A', 'note': 'n'}, table: 'records_messages'),
      patch('A', {'properties': 'a2'}),
    ]);
    expect(out.map(describe), [
      'patch records/A',
      'put records_messages/M',
      'patch records/A',
    ]);
    expect(out[0].opData!['properties'], 'a1');
    expect(out[2].opData!['properties'], 'a2');
  });

  test('a PATCH following a PUT of the same row is folded into the PUT', () {
    final out = coalesceCrudEntries([
      put('A', {'properties': 'p1', 'note': 'n'}),
      patch('A', {'properties': 'p2'}),
    ]);
    expect(out.single.op, UpdateType.put);
    expect(out.single.opData, {'properties': 'p2', 'note': 'n'});
  });

  test('a DELETE is never overtaken', () {
    final out = coalesceCrudEntries([
      patch('A', {'properties': 'a1'}),
      delete('B'),
      patch('A', {'properties': 'a2'}),
      delete('A'),
      patch('A', {'properties': 'a3'}),
    ]);
    expect(out.map(describe), [
      'patch records/A',
      'delete records/B',
      'patch records/A',
      'delete records/A',
      'patch records/A',
    ]);
  });

  test('empty PATCHes stay no-ops, data from other saves is kept', () {
    final onlyEmpty = coalesceCrudEntries([patch('A', {}), patch('A', null)]);
    expect(isNoOpPatchPayload(onlyEmpty.single.op, onlyEmpty.single.opData), isTrue);

    final mixed = coalesceCrudEntries([patch('A', {}), patch('A', {'properties': 'p'}), patch('A', {})]);
    expect(mixed.single.opData, {'properties': 'p'});
  });

  test('input entries are not modified', () {
    final first = patch('A', {'properties': 'p1'});
    final second = patch('A', {'properties': 'p2'});
    coalesceCrudEntries([first, second]);
    expect(first.opData, {'properties': 'p1'});
    expect(second.opData, {'properties': 'p2'});
  });

  test('empty input', () {
    expect(coalesceCrudEntries([]), isEmpty);
  });
}
