import 'dart:io';

import 'package:sqlite3/sqlite3.dart';

/// Stores favorite MeshCore public keys on this installation.
class NodeFavorites {
  NodeFavorites({this.file});

  factory NodeFavorites.production(Directory appData) =>
      NodeFavorites(file: File('${appData.path}/node-favorites.sqlite3'));

  final File? file;
  final _memory = <String>{};

  Set<String> read() {
    final target = file;
    if (target == null) return Set.of(_memory);
    if (!target.existsSync()) return {};
    return _withDatabase(_readKeys);
  }

  Set<String> setFavorite(String key, bool favorite) {
    if (file == null) {
      if (favorite) {
        _memory.add(key);
      } else {
        _memory.remove(key);
      }
      return Set.of(_memory);
    }
    return _withDatabase((database) {
      if (favorite) {
        database.execute(
          'INSERT OR IGNORE INTO favorites(public_key) VALUES (?)',
          [key],
        );
      } else {
        database.execute('DELETE FROM favorites WHERE public_key = ?', [key]);
      }
      return _readKeys(database);
    });
  }

  Set<String> _readKeys(Database database) => {
    for (final row in database.select('SELECT public_key FROM favorites'))
      row['public_key'] as String,
  };

  T _withDatabase<T>(T Function(Database) operation) {
    final target = file!;
    target.parent.createSync(recursive: true);
    final database = sqlite3.open(target.path);
    try {
      database.execute(
        'CREATE TABLE IF NOT EXISTS favorites (public_key TEXT PRIMARY KEY NOT NULL)',
      );
      return operation(database);
    } finally {
      database.dispose();
    }
  }
}
