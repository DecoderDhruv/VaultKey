// Named public constructor parameters intentionally differ from private fields.
// ignore_for_file: prefer_initializing_formals

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite_sqlcipher/sqflite.dart';
import 'package:vaultkey_auth/core/crypto/crypto_service.dart';
import 'package:vaultkey_auth/core/models.dart';

/// SQLite-backed encrypted vault repository.
///
/// The database itself is opened with SQLCipher. Every entry payload is also
/// encrypted independently with AES-256-GCM and authenticated using its ID.
class VaultRepository {
  VaultRepository({
    required CryptoService cryptoService,
    required String profileId,
  }) : _cryptoService = cryptoService,
       _profileId = profileId;

  final CryptoService _cryptoService;
  final String _profileId;

  Database? _database;
  Uint8List? _entryKey;
  String? _databasePath;

  bool get isOpen => _database != null;

  Future<void> open(Uint8List vaultKey) async {
    if (_database != null) {
      return;
    }
    final profileDirectoryName = (await _cryptoService.sha256Hex(
      utf8.encode(_profileId),
    )).substring(0, 24);
    final supportDirectory = await getApplicationSupportDirectory();
    final profileDirectory = Directory(
      path.join(supportDirectory.path, 'vaultkey', profileDirectoryName),
    );
    await profileDirectory.create(recursive: true);
    final databasePath = path.join(profileDirectory.path, 'vault.db');
    _databasePath = databasePath;

    final entryKey = await _cryptoService.deriveEntryKey(vaultKey);
    _entryKey = Uint8List.fromList(await entryKey.extractBytes());

    _database = await openDatabase(
      databasePath,
      password: base64UrlEncode(vaultKey).replaceAll('=', ''),
      version: 1,
      onConfigure: (database) async {
        await database.execute('PRAGMA cipher_memory_security = ON;');
      },
      onCreate: (database, version) async {
        await database.execute('''
          CREATE TABLE vault_entries (
            id TEXT PRIMARY KEY NOT NULL,
            payload TEXT NOT NULL,
            created_at INTEGER NOT NULL,
            updated_at INTEGER NOT NULL
          )
        ''');
      },
    );
  }

  Future<List<VaultEntry>> listEntries() async {
    final database = _requireDatabase();
    final rows = await database.query(
      'vault_entries',
      orderBy: 'updated_at DESC',
    );
    final entries = <VaultEntry>[];
    for (final row in rows) {
      entries.add(
        await _decryptPayload(row['id']! as String, row['payload']! as String),
      );
    }
    return entries;
  }

  Future<void> saveEntry(VaultEntry entry) async {
    final database = _requireDatabase();
    final payload = await _encryptPayload(entry);
    await database.insert('vault_entries', <String, Object>{
      'id': entry.id,
      'payload': payload,
      'created_at': entry.createdAt.millisecondsSinceEpoch,
      'updated_at': entry.updatedAt.millisecondsSinceEpoch,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> deleteEntry(String entryId) async {
    final database = _requireDatabase();
    await database.delete(
      'vault_entries',
      where: 'id = ?',
      whereArgs: <Object>[entryId],
    );
  }

  Future<void> close() async {
    final database = _database;
    _database = null;
    // Wipe entry key bytes before nulling
    if (_entryKey != null) {
      _entryKey!.fillRange(0, _entryKey!.length, 0);
    }
    _entryKey = null;
    if (database != null) {
      await database.close();
    }
  }

  Future<void> deleteVaultFiles() async {
    await close();
    final databasePath = _databasePath;
    _databasePath = null;
    if (databasePath == null) {
      return;
    }
    await deleteDatabase(databasePath);
    final directory = Directory(path.dirname(databasePath));
    if (await directory.exists()) {
      await directory.delete(recursive: true);
    }
  }

  Future<String> _encryptPayload(VaultEntry entry) async {
    final key = _requireEntryKey();
    final box = await _cryptoService.encryptBytes(
      utf8.encode(entry.encode()),
      key,
      aad: utf8.encode(entry.id),
    );
    return base64Encode(box.concatenation());
  }

  Future<VaultEntry> _decryptPayload(String entryId, String payload) async {
    final key = _requireEntryKey();
    final box = SecretBox.fromConcatenation(
      base64Decode(payload),
      nonceLength: AesGcm.with256bits().nonceLength,
      macLength: AesGcm.with256bits().macAlgorithm.macLength,
    );
    final clearText = await _cryptoService.decryptBytes(
      box,
      key,
      aad: utf8.encode(entryId),
    );
    return VaultEntry.decode(utf8.decode(clearText));
  }

  Database _requireDatabase() {
    final database = _database;
    if (database == null) {
      throw StateError('The vault database is not open.');
    }
    return database;
  }

  Uint8List _requireEntryKey() {
    final key = _entryKey;
    if (key == null) {
      throw StateError('The vault encryption key is unavailable.');
    }
    return key;
  }
}
