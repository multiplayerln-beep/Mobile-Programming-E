import 'package:flutter/material.dart';

import '../app_scope.dart';
import '../model/user_model.dart';
import 'widgets/dashboard_shell.dart';
import 'widgets/grafik_view.dart';
import 'widgets/lists.dart';
import 'widgets/riwayat_view.dart';
import 'widgets/tunggakan_view.dart';

/// Dashboard Pengawas: memantau seluruh data kas (read-only) dan mengatur
/// jabatan Bendahara kelas.
class PengawasDashboardPage extends StatelessWidget {
  const PengawasDashboardPage({super.key});

  @override
  Widget build(BuildContext context) {
    return const DashboardShell(
      title: 'Pengawas',
      tabs: [
        Tab(text: 'Iuran'),
        Tab(text: 'Riwayat'),
        Tab(text: 'Tunggakan'),
        Tab(text: 'Grafik'),
        Tab(text: 'Pengurus'),
      ],
      views: [
        IuranListView(
          emptyMessage: 'Belum ada iuran.',
          trailingBuilder: rekapTrailing,
        ),
        RiwayatView(),
        TunggakanView(),
        GrafikView(),
        _KelolaBendaharaView(),
      ],
    );
  }
}

class _KelolaBendaharaView extends StatelessWidget {
  const _KelolaBendaharaView();

  Future<void> _konfirmasiUbahPeran({
    required BuildContext context,
    required String judul,
    required String pesan,
    required String labelTombol,
    required String? Function() aksi,
    required String pesanSukses,
  }) async {
    final setuju = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(judul),
        content: Text(pesan),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(labelTombol),
          ),
        ],
      ),
    );

    if (setuju != true || !context.mounted) return;

    final error = aksi();
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(error ?? pesanSukses)));
  }

  @override
  Widget build(BuildContext context) {
    final auth = AppScope.of(context).auth;
    final cs = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;

    return ListenableBuilder(
      listenable: auth,
      builder: (context, _) {
        final bendahara = auth.users
            .where((u) => u.role == UserRole.admin)
            .toList();
        final daftarAnggota = auth.anggota;

        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(
              'Bendahara Aktif',
              style: text.titleMedium?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            if (bendahara.isEmpty)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(
                    'Belum ada Bendahara aktif. Pilih salah satu Anggota di bawah untuk ditunjuk sebagai Bendahara.',
                    style: text.bodyMedium?.copyWith(
                      color: cs.onSurfaceVariant,
                    ),
                  ),
                ),
              )
            else
              for (final b in bendahara)
                Card(
                  child: ListTile(
                    leading: CircleAvatar(
                      backgroundColor: cs.primaryContainer,
                      child: Icon(
                        Icons.admin_panel_settings_outlined,
                        color: cs.onPrimaryContainer,
                      ),
                    ),
                    title: Text(
                      b.nama,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    subtitle: Text('NIM: ${b.nim}'),
                    trailing: OutlinedButton(
                      onPressed: () => _konfirmasiUbahPeran(
                        context: context,
                        judul: 'Turunkan Jabatan Bendahara?',
                        pesan:
                            '${b.nama} akan dijadikan Anggota biasa dan tidak lagi memiliki akses kelola kas.',
                        labelTombol: 'Jadikan Anggota',
                        aksi: () => auth.turunkanBendaharaKeAnggota(b.id),
                        pesanSukses: '${b.nama} kini menjadi Anggota biasa.',
                      ),
                      child: const Text('Jadikan Anggota'),
                    ),
                  ),
                ),
            const SizedBox(height: 24),
            Text(
              'Daftar Anggota Kelas',
              style: text.titleMedium?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 4),
            Text(
              'Menunjuk Anggota baru sebagai Bendahara otomatis menggantikan Bendahara sebelumnya.',
              style: text.bodySmall?.copyWith(color: cs.onSurfaceVariant),
            ),
            const SizedBox(height: 8),
            if (daftarAnggota.isEmpty)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(
                    'Belum ada data anggota kelas.',
                    style: text.bodyMedium?.copyWith(
                      color: cs.onSurfaceVariant,
                    ),
                  ),
                ),
              )
            else
              for (final a in daftarAnggota)
                Card(
                  child: ListTile(
                    leading: const CircleAvatar(
                      child: Icon(Icons.person_outline),
                    ),
                    title: Text(a.nama),
                    subtitle: Text('NIM: ${a.nim}'),
                    trailing: FilledButton.tonal(
                      onPressed: a.punyaAkun
                          ? () => _konfirmasiUbahPeran(
                              context: context,
                              judul: 'Angkat Sebagai Bendahara?',
                              pesan:
                                  '${a.nama} akan diberi akses penuh sebagai Bendahara kelas.',
                              labelTombol: 'Jadikan Bendahara',
                              aksi: () => auth.jadikanBendahara(a.id),
                              pesanSukses:
                                  '${a.nama} resmi diangkat menjadi Bendahara.',
                            )
                          : null,
                      child: const Text('Jadikan Bendahara'),
                    ),
                  ),
                ),
          ],
        );
      },
    );
  }
}
