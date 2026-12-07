import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

typedef JsonMap = Map<String, dynamic>;

/// Penyimpanan lokal persisten berbasis SQLite (offline-first).
/// Mempertahankan kontrak API yang sama (open, kosong, read, writeList)
/// agar seluruh ViewModel dan View berjalan tanpa perubahan.
class LocalStore {
  LocalStore._(this._db, this._cache);

  static const kUsers = 'users';
  static const kIuran = 'iuran';
  static const kTransaksi = 'transaksi';

  static const _dbName = 'classpay.db';
  static const _dbVersion = 1;

  final Database _db;
  final Map<String, List<JsonMap>> _cache;

  /// Membuka database SQLite classpay.db dan memuat seluruh isi tabel ke cache.
  static Future<LocalStore> open() async {
    final dbFolder = await getDatabasesPath();
    final dbPath = p.join(dbFolder, _dbName);

    final db = await openDatabase(
      dbPath,
      version: _dbVersion,
      onCreate: _onCreate,
    );

    final cache = <String, List<JsonMap>>{};

    final usersRows = await db.query(kUsers);
    if (usersRows.isNotEmpty) {
      cache[kUsers] = usersRows
          .map((row) => Map<String, dynamic>.from(row))
          .toList();

      final iuranRows = await db.query(kIuran);
      cache[kIuran] = iuranRows
          .map((row) => Map<String, dynamic>.from(row))
          .toList();

      final transaksiRows = await db.query(kTransaksi);
      cache[kTransaksi] = transaksiRows
          .map((row) => Map<String, dynamic>.from(row))
          .toList();
    }

    return LocalStore._(db, cache);
  }

  /// Membuat skema 3 tabel relasional saat aplikasi pertama kali dijalankan.
  static Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE $kUsers (
        id TEXT PRIMARY KEY,
        nim TEXT NOT NULL,
        nama TEXT NOT NULL,
        role TEXT NOT NULL,
        password_hash TEXT,
        salt TEXT
      )
    ''');

    await db.execute('''
      CREATE TABLE $kIuran (
        id TEXT PRIMARY KEY,
        nama_tagihan TEXT NOT NULL,
        nominal INTEGER NOT NULL,
        tgl_tenggat TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE $kTransaksi (
        id TEXT PRIMARY KEY,
        tipe TEXT NOT NULL,
        kategori TEXT NOT NULL,
        nominal INTEGER NOT NULL,
        keterangan TEXT NOT NULL,
        tgl_transaksi TEXT NOT NULL,
        iuran_id TEXT,
        anggota_id TEXT
      )
    ''');

    await db.execute(
      'CREATE INDEX idx_transaksi_iuran ON $kTransaksi (iuran_id)',
    );
    await db.execute(
      'CREATE INDEX idx_transaksi_anggota ON $kTransaksi (anggota_id)',
    );
  }

  /// True saat aplikasi pertama kali dijalankan (tabel users masih kosong).
  bool get kosong => !_cache.containsKey(kUsers) || _cache[kUsers]!.isEmpty;

  /// Membaca seluruh baris dari tabel yang sesuai secara sinkron dari cache.
  List<T>? read<T>(String key, T Function(JsonMap) fromJson) {
    final list = _cache[key];
    if (list == null) return null;
    try {
      return list.map((e) => fromJson(Map<String, dynamic>.from(e))).toList();
    } catch (_) {
      return null;
    }
  }

  /// Menyimpan daftar data ke cache sekaligus menyinkronkannya ke tabel SQLite.
  Future<void> writeList(String key, List<JsonMap> value) async {
    _cache[key] = value.map((e) => Map<String, dynamic>.from(e)).toList();

    await _db.transaction((txn) async {
      await txn.delete(key);
      for (final row in value) {
        await txn.insert(
          key,
          row,
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
    });
  }

  /// Menutup koneksi database SQLite bila diperlukan.
  Future<void> close() => _db.close();
}
