import 'package:powersync/powersync.dart' show CrudEntry, UpdateType;

/// Merges queued PATCHes on the same row into one, so only the latest state
/// of a row is uploaded instead of every intermediate save.
///
/// PowerSync queues one `ps_crud` entry per local write and never merges
/// them. The properties form saves a record after almost every field, and
/// each entry carries the full `properties` JSON: one offline day produced
/// more than 1,000 PATCHes, each a separate HTTP request whose server-side
/// change PowerSync then streamed back. Local data is not affected by this
/// function — the entries stay in `ps_crud` until the server has confirmed
/// the whole batch.
///
/// Rules:
/// - A PATCH is folded into the earlier open entry of the same
///   `(table, id)`; columns are united, later values win (including null).
/// - A PATCH may also be folded into a preceding PUT of the same row: a PUT
///   is an upsert of the full row, so the result is the same.
/// - PUT and DELETE are barriers: after one, no later PATCH is moved in
///   front of it. A later write could depend on a row a PUT inserted, and a
///   DELETE must not be overtaken.
/// - The order of the first occurrences is preserved.
///
/// The input list and its entries are not modified.
List<CrudEntry> coalesceCrudEntries(List<CrudEntry> entries) {
  final out = <CrudEntry>[];
  // (table, id) -> index in [out] of the entry later PATCHes may be folded into.
  final open = <String, int>{};

  for (final entry in entries) {
    final key = '${entry.table}\u0000${entry.id}';
    switch (entry.op) {
      case UpdateType.patch:
        final index = open[key];
        if (index != null) {
          final previous = out[index];
          out[index] = CrudEntry(
            entry.clientId,
            previous.op,
            previous.table,
            previous.id,
            entry.transactionId,
            <String, dynamic>{...?previous.opData, ...?entry.opData},
            metadata: entry.metadata ?? previous.metadata,
          );
        } else {
          out.add(entry);
          open[key] = out.length - 1;
        }
      case UpdateType.put:
        open.clear();
        out.add(entry);
        open[key] = out.length - 1;
      case UpdateType.delete:
        open.clear();
        out.add(entry);
    }
  }
  return out;
}
