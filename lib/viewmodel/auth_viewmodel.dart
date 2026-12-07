// ignore_for_file: prefer_initializing_formals
import 'dart:collection';

import 'package:flutter/foundation.dart';

import '../core/security.dart';
import '../data/local_store.dart';
import '../model/user_model.dart';

/// Akun, sesi login, dan pengaturan peran anggota kelas.
class AuthViewModel extends ChangeNotifier {
  AuthViewModel({required List<UserModel> users, LocalStore? store})
    : _users = [...users],
      _store = store {
    _rebuild();
  }

  static final _nimValid = RegExp(r'^\d{3,20}$');

  final List<UserModel> _users;
  final LocalStore? _store;
  UserModel? _current;
  List<UserModel> _anggota = const [];
  int _seq = 0;

  UserModel? get currentUser => _current;
  late final List<UserModel> users = UnmodifiableListView(_users);
  List<UserModel> get anggota => _anggota;

  UserModel? cariAnggota(String id) {
    for (final a in _anggota) {
      if (a.id == id) return a;
    }
    return null;
  }

  // ------------------------------------------------------------- Sesi ------

  String? login(String nim, String password) {
    if (nim.trim().isEmpty || password.isEmpty) {
      return 'NIM dan kata sandi wajib diisi.';
    }
    final user = _cariNim(nim.trim());
    final salt = user?.salt;
    if (user == null ||
        salt == null ||
        Security.hash(password, salt) != user.passwordHash) {
      return 'NIM atau kata sandi salah.';
    }
    _current = user;
    notifyListeners();
    return null;
  }

  void logout() {
    if (_current == null) return;
    _current = null;
    notifyListeners();
  }

  // ------------------------------------ Kelola Akun (Khusus Bendahara) -----

  String? tambahAnggota({
    required String nim,
    required String nama,
    required String password,
  }) {
    if (_current?.role != UserRole.admin) {
      return 'Hanya Bendahara yang dapat membuat akun anggota baru.';
    }
    final error = _validasiAnggota(nim, nama);
    if (error != null) return error;
    if (password.length < 6) return 'Kata sandi minimal 6 karakter.';
    if (_cariNim(nim.trim()) != null) return 'NIM sudah terdaftar.';

    final salt = Security.newSalt();
    final hash = Security.hash(password, salt);

    _users.add(
      UserModel(
        id: _id(),
        nim: nim.trim(),
        nama: nama.trim(),
        role: UserRole.anggota,
        passwordHash: hash,
        salt: salt,
      ),
    );
    _commit();
    return null;
  }

  String? ubahAnggota({
    required String id,
    required String nim,
    required String nama,
    String? passwordBaru,
  }) {
    if (_current?.role != UserRole.admin) {
      return 'Hanya Bendahara yang dapat mengubah data anggota.';
    }
    final error = _validasiAnggota(nim, nama);
    if (error != null) return error;

    final i = _users.indexWhere(
      (u) => u.id == id && u.role == UserRole.anggota,
    );
    if (i < 0) return 'Anggota tidak ditemukan.';

    final dipakai = _cariNim(nim.trim());
    if (dipakai != null && dipakai.id != id) return 'NIM sudah terdaftar.';

    String? hash = _users[i].passwordHash;
    String? salt = _users[i].salt;
    if (passwordBaru != null && passwordBaru.isNotEmpty) {
      if (passwordBaru.length < 6) return 'Kata sandi baru minimal 6 karakter.';
      salt = Security.newSalt();
      hash = Security.hash(passwordBaru, salt);
    }

    _users[i] = _users[i].copyWith(
      nim: nim.trim(),
      nama: nama.trim(),
      passwordHash: hash,
      salt: salt,
    );
    if (_current?.id == id) _current = _users[i];
    _commit();
    return null;
  }

  String? hapusAnggota(String id) {
    if (_current?.role != UserRole.admin) {
      return 'Hanya Bendahara yang dapat menghapus anggota.';
    }
    final i = _users.indexWhere(
      (u) => u.id == id && u.role == UserRole.anggota,
    );
    if (i < 0) return 'Anggota tidak ditemukan.';
    _users.removeAt(i);
    _commit();
    return null;
  }

  // ---------------------------------- Kelola Jabatan (Khusus Pengawas) -----

  /// Mengangkat Anggota menjadi Bendahara; Bendahara lama otomatis menjadi Anggota.
  String? jadikanBendahara(String anggotaId) {
    if (_current?.role != UserRole.pengawas) {
      return 'Hanya Pengawas yang dapat menunjuk Bendahara.';
    }
    final idxTarget = _users.indexWhere(
      (u) => u.id == anggotaId && u.role == UserRole.anggota,
    );
    if (idxTarget < 0) return 'Anggota tidak ditemukan.';
    if (!_users[idxTarget].punyaAkun) {
      return 'Akun anggota belum memiliki kata sandi.';
    }

    for (int i = 0; i < _users.length; i++) {
      if (_users[i].role == UserRole.admin) {
        _users[i] = _users[i].copyWith(role: UserRole.anggota);
      }
    }

    _users[idxTarget] = _users[idxTarget].copyWith(role: UserRole.admin);
    _commit();
    return null;
  }

  /// Menurunkan Bendahara yang sedang menjabat menjadi Anggota biasa.
  String? turunkanBendaharaKeAnggota(String adminId) {
    if (_current?.role != UserRole.pengawas) {
      return 'Hanya Pengawas yang dapat menurunkan jabatan Bendahara.';
    }
    final idxAdmin = _users.indexWhere(
      (u) => u.id == adminId && u.role == UserRole.admin,
    );
    if (idxAdmin < 0) return 'Bendahara tidak ditemukan.';

    _users[idxAdmin] = _users[idxAdmin].copyWith(role: UserRole.anggota);
    _commit();
    return null;
  }

  Future<void> simpan() async {
    final store = _store;
    if (store == null) return;
    try {
      await store.writeList(
        LocalStore.kUsers,
        _users.map((u) => u.toJson()).toList(),
      );
    } catch (_) {
      // Gagal menyimpan tidak boleh membuat aplikasi berhenti.
    }
  }

  // ----------------------------------------------------------- Internal ----

  UserModel? _cariNim(String nim) {
    for (final u in _users) {
      if (u.nim == nim) return u;
    }
    return null;
  }

  String _id() => 'U${DateTime.now().microsecondsSinceEpoch}${_seq++}';

  String? _validasiAnggota(String nim, String nama) {
    if (!_nimValid.hasMatch(nim.trim())) {
      return 'NIM harus berupa angka 3–20 digit.';
    }
    if (nama.trim().isEmpty) return 'Nama wajib diisi.';
    return null;
  }

  void _rebuild() {
    _anggota = List.unmodifiable(
      _users.where((u) => u.role == UserRole.anggota),
    );
  }

  void _commit() {
    _rebuild();
    notifyListeners();
    simpan();
  }
}
