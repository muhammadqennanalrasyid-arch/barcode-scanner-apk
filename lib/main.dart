import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import 'screens/guide_screen.dart';
import 'screens/reject_screen.dart';
import 'screens/results_screen.dart';
import 'screens/scan_screen.dart';
import 'screens/session_screen.dart';
import 'screens/settings_screen.dart';
import 'screens/upload_screen.dart';
import 'store.dart';

// Palet warna meniru aplikasi web (navy / kuning / oranye / teal).
const Color kNavy = Color(0xFF0F2B46);
const Color kNavyDark = Color(0xFF0A1F33);
const Color kYellow = Color(0xFFF5C518);
const Color kOrange = Color(0xFFF07D1A);
const Color kTeal = Color(0xFF0E9594);
const Color kBg = Color(0xFFF2F4F7);
const Color kGreen = Color(0xFF1E9E50);
const Color kRed = Color(0xFFD92D20);

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const ScanFlowApp());
}

class ScanFlowApp extends StatelessWidget {
  const ScanFlowApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => AppState()..loadAll(),
      child: MaterialApp(
        title: 'ADEK HARIANTO - Barcode Scanner',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          useMaterial3: true,
          colorScheme: ColorScheme.fromSeed(
            seedColor: kNavy,
            primary: kNavy,
            secondary: kYellow,
          ),
          scaffoldBackgroundColor: kBg,
          appBarTheme: const AppBarTheme(
            backgroundColor: kNavy,
            foregroundColor: Colors.white,
            centerTitle: false,
          ),
          elevatedButtonTheme: ElevatedButtonThemeData(
            style: ElevatedButton.styleFrom(
              backgroundColor: kYellow,
              foregroundColor: Colors.black,
              textStyle: const TextStyle(fontWeight: FontWeight.bold),
              padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 20),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
          ),
          cardTheme: CardThemeData(
            color: Colors.white,
            elevation: 1,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          ),
        ),
        home: const HomeScreen(),
      ),
    );
  }
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  int _index = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // Aktifkan layar selalu hidup saat aplikasi mulai (bila pengaturan aktif).
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final keepOn = context.read<AppState>().keepScreenOn;
      WakelockPlus.toggle(enable: keepOn);
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    // Lepaskan WakeLock saat aplikasi ditutup.
    WakelockPlus.disable();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Aplikasi di foreground -> layar tetap hidup (bila pengaturan aktif).
    // Aplikasi dijeda / berpindah / ditutup -> lepaskan WakeLock supaya
    // layar bisa mati normal dan baterai tidak terkuras.
    final keepOn = context.read<AppState>().keepScreenOn;
    switch (state) {
      case AppLifecycleState.resumed:
        WakelockPlus.toggle(enable: keepOn);
      case AppLifecycleState.inactive:
      case AppLifecycleState.paused:
      case AppLifecycleState.detached:
      case AppLifecycleState.hidden:
        WakelockPlus.disable();
    }
  }

  @override
  Widget build(BuildContext context) {
    final pages = <Widget>[
      UploadScreen(onStartScan: () => setState(() => _index = 1)),
      const ScanScreen(),
      const ResultsScreen(),
      const RejectMenuScreen(),
      const SessionScreen(),
    ];
    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: kYellow,
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Icon(Icons.qr_code_scanner, color: kNavy, size: 22),
            ),
            const SizedBox(width: 10),
            // Judul dibungkus Flexible + ellipsis supaya tidak keluar layar
            // di HP sempit (perintah 12/15): dua tombol aksi di kanan tetap
            // muat dan tetap mudah diklik.
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'ADEK HARIANTO',
                    overflow: TextOverflow.ellipsis,
                    maxLines: 1,
                    style: TextStyle(fontWeight: FontWeight.w900, fontSize: 17, letterSpacing: 0.5),
                  ),
                  Text(
                    'BARCODE SCANNER',
                    overflow: TextOverflow.ellipsis,
                    maxLines: 1,
                    style: TextStyle(
                      color: kYellow,
                      fontWeight: FontWeight.bold,
                      fontSize: 11,
                      letterSpacing: 2,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.help_outline),
            tooltip: 'Cara Penggunaan',
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const GuideScreen()),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.settings),
            tooltip: 'Pengaturan Suara',
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const SettingsScreen()),
            ),
          ),
        ],
      ),
      body: IndexedStack(index: _index, children: pages),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _index,
        onTap: (i) => setState(() => _index = i),
        type: BottomNavigationBarType.fixed,
        selectedItemColor: kNavy,
        unselectedItemColor: Colors.grey.shade600,
        selectedFontSize: 11,
        unselectedFontSize: 11,
        selectedLabelStyle: const TextStyle(fontWeight: FontWeight.bold),
        items: const [
          BottomNavigationBarItem(icon: Icon(Icons.upload_file), label: 'Upload'),
          BottomNavigationBarItem(icon: Icon(Icons.qr_code_scanner), label: 'Scan'),
          BottomNavigationBarItem(icon: Icon(Icons.list_alt), label: 'Hasil'),
          BottomNavigationBarItem(icon: Icon(Icons.report_problem), label: 'Reject'),
          BottomNavigationBarItem(icon: Icon(Icons.group), label: 'Sesi'),
        ],
      ),
    );
  }
}

/// Kartu ringkasan kecil (label + nilai besar).
class StatCard extends StatelessWidget {
  const StatCard({super.key, required this.label, required this.value, this.color});

  final String label;
  final String value;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
        child: Column(
          children: [
            Text(
              value,
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w900,
                color: color ?? kNavy,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 11, color: Colors.black54),
            ),
          ],
        ),
      ),
    );
  }
}

void showSnack(BuildContext context, String message, {bool error = false}) {
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(message),
      backgroundColor: error ? kRed : kNavy,
      duration: const Duration(seconds: 3),
    ),
  );
}

Future<bool> confirmDialog(
  BuildContext context, {
    required String title,
    required String message,
    String okLabel = 'Ya',
  }) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Batal')),
        ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: Text(okLabel)),
      ],
    ),
  );
  return result == true;
}
