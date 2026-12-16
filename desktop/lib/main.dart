import 'dart:async';
import 'dart:convert';
// ignore: avoid_web_libraries_in_flutter, deprecated_member_use
import 'dart:html' as html;
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

const supabaseUrl = String.fromEnvironment(
  'SUPABASE_URL',
  defaultValue: 'https://vdqdithxujxvzyybjtpn.supabase.co',
);
const supabaseAnonKey = String.fromEnvironment(
  'SUPABASE_ANON_KEY',
  defaultValue:
      'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6InZkcWRpdGh4dWp4dnp5eWJqdHBuIiwicm9sZSI6ImFub24iLCJpYXQiOjE3OTMyMzA2NTIsImV4cCI6MjEwODgwNjY1Mn0.7zE0gLxh0a2DNzdVcRfTj3EZDaqXWZ09kL5gcXTETXY',
);

final ValueNotifier<ThemeMode> adminThemeMode = ValueNotifier(ThemeMode.light);

void main() => runApp(const AdminApp());

class AdminApp extends StatelessWidget {
  const AdminApp({super.key});
  @override
  Widget build(BuildContext context) => ValueListenableBuilder<ThemeMode>(
    valueListenable: adminThemeMode,
    builder: (_, mode, _) => MaterialApp(
      title: 'MAMPIR Admin',
      debugShowCheckedModeBanner: false,
      themeMode: mode,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xffd99b25),
          brightness: Brightness.light,
        ),
        scaffoldBackgroundColor: const Color(0xfffaf8f4),
        useMaterial3: true,
      ),
      darkTheme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xffd99b25),
          brightness: Brightness.dark,
        ),
        scaffoldBackgroundColor: const Color(0xff14171d),
        useMaterial3: true,
      ),
      home: const AdminLoginPage(),
    ),
  );
}

class MandalaBackgroundOrnament extends StatelessWidget {
  const MandalaBackgroundOrnament({super.key, this.isDark = true});
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: CustomPaint(
        painter: _MandalaPainter(isDark: isDark),
        size: Size.infinite,
      ),
    );
  }
}

class _MandalaPainter extends CustomPainter {
  _MandalaPainter({required this.isDark});
  final bool isDark;

  @override
  void paint(Canvas canvas, Size size) {
    final linePaint = Paint()
      ..color = const Color(0xffd99b25).withValues(alpha: isDark ? 0.16 : 0.12)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;

    void drawCornerMandala(Offset center, double maxR) {
      for (int i = 1; i <= 4; i++) {
        canvas.drawCircle(center, maxR * (i / 4.0), linePaint);
      }
      for (int a = 0; a < 12; a++) {
        final rad = a * (3.14159265 / 6);
        final p1 = Offset(
          center.dx + (maxR * 0.25) * _cos(rad),
          center.dy + (maxR * 0.25) * _sin(rad),
        );
        final p2 = Offset(
          center.dx + maxR * _cos(rad),
          center.dy + maxR * _sin(rad),
        );
        canvas.drawLine(p1, p2, linePaint);
      }
    }

    drawCornerMandala(Offset(size.width, 0), 210);
    drawCornerMandala(Offset(0, size.height), 190);

    // 4-point star sparkles
    final starPaint = Paint()
      ..color = const Color(0xffd99b25).withValues(alpha: isDark ? 0.22 : 0.18)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;

    void drawSparkle(Offset c, double r) {
      final path = Path()
        ..moveTo(c.dx, c.dy - r)
        ..quadraticBezierTo(c.dx, c.dy, c.dx + r, c.dy)
        ..quadraticBezierTo(c.dx, c.dy, c.dx, c.dy + r)
        ..quadraticBezierTo(c.dx, c.dy, c.dx - r, c.dy)
        ..quadraticBezierTo(c.dx, c.dy, c.dx, c.dy - r)
        ..close();
      canvas.drawPath(path, starPaint);
    }

    drawSparkle(Offset(size.width * 0.14, size.height * 0.22), 14);
    drawSparkle(Offset(size.width * 0.50, size.height * 0.08), 11);
    drawSparkle(Offset(size.width * 0.84, size.height * 0.78), 14);
  }

  double _cos(double x) {
    // Taylor / Dart math not needed if we import dart:math, or simple approx
    return _mathCos(x);
  }

  double _sin(double x) => _mathSin(x);

  @override
  bool shouldRepaint(covariant _MandalaPainter oldDelegate) =>
      oldDelegate.isDark != isDark;
}

double _mathCos(double x) {
  // simple accurate cosine using Taylor series reduced to [-pi, pi]
  const pi = 3.141592653589793;
  while (x > pi) {
    x -= 2 * pi;
  }
  while (x < -pi) {
    x += 2 * pi;
  }
  final x2 = x * x;
  return 1 - x2 / 2 + x2 * x2 / 24 - x2 * x2 * x2 / 720;
}

double _mathSin(double x) => _mathCos(x - 1.5707963267948966);

class AdminLoginPage extends StatefulWidget {
  const AdminLoginPage({super.key});
  @override
  State<AdminLoginPage> createState() => _AdminLoginPageState();
}

class _AdminLoginPageState extends State<AdminLoginPage> {
  final email = TextEditingController();
  final password = TextEditingController();
  bool loading = false;
  bool obscurePassword = true;
  bool rememberMe = false;
  String? error;

  @override
  void initState() {
    super.initState();
    final savedEmail = html.window.localStorage['mampir_admin_email'];
    if (savedEmail != null && savedEmail.isNotEmpty) {
      email.text = savedEmail;
      rememberMe = true;
    }
  }

  Future<void> login() async {
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final response = await http.post(
        Uri.parse('$supabaseUrl/auth/v1/token?grant_type=password'),
        headers: {
          'apikey': supabaseAnonKey,
          'Content-Type': 'application/json',
        },
        body: jsonEncode({
          'email': email.text.trim(),
          'password': password.text,
        }),
      );
      if (response.statusCode != 200) {
        throw Exception('Email atau kata sandi admin tidak valid.');
      }
      final token =
          (jsonDecode(response.body) as Map<String, dynamic>)['access_token']
              as String?;
      if (token == null || token.isEmpty) {
        throw Exception('Token login tidak tersedia.');
      }
      if (rememberMe) {
        html.window.localStorage['mampir_admin_email'] = email.text.trim();
      } else {
        html.window.localStorage.remove('mampir_admin_email');
      }
      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => AdminDashboard(
            token: token,
            adminEmail: email.text.trim(),
          ),
        ),
      );
    } catch (e) {
      if (mounted) {
        setState(() => error = e.toString().replaceFirst('Exception: ', ''));
      }
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    const bgNavy = Color(0xff0d1526);
    const cardNavy = Color(0xff152036);
    const inputBg = Color(0xff121c30);
    const borderNavy = Color(0xff25334d);
    const gold = Color(0xffe0a82e);

    return Scaffold(
      backgroundColor: bgNavy,
      body: Stack(
        children: [
          const MandalaBackgroundOrnament(isDark: true),
          Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Container(
                width: 660,
                padding: const EdgeInsets.fromLTRB(36, 36, 36, 22),
                decoration: BoxDecoration(
                  color: cardNavy,
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: borderNavy),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x66000000),
                      blurRadius: 32,
                      offset: Offset(0, 14),
                    ),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        // Left Branding Column
                        Expanded(
                          flex: 5,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(
                                    color: gold.withValues(alpha: 0.55),
                                    width: 1.5,
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color: gold.withValues(alpha: 0.25),
                                      blurRadius: 24,
                                      spreadRadius: 1,
                                    ),
                                  ],
                                ),
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(18),
                                  child: Image.asset(
                                    'assets/logo.jpg',
                                    width: 88,
                                    height: 88,
                                    fit: BoxFit.cover,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 16),
                              const Text(
                                'MAMPIR',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 22,
                                  fontWeight: FontWeight.w900,
                                  letterSpacing: 1.4,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(0xff2b2720),
                                  borderRadius: BorderRadius.circular(99),
                                  border: Border.all(
                                    color: gold.withValues(alpha: 0.45),
                                  ),
                                ),
                                child: const Text(
                                  'PORTAL ADMINISTRATOR',
                                  style: TextStyle(
                                    color: gold,
                                    fontSize: 10,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 0.8,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 12),
                              const Text(
                                'Masuk untuk mengelola data\ndan sistem MAMPIR',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: Color(0xff94a3b8),
                                  fontSize: 12,
                                  height: 1.45,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Container(
                          width: 1,
                          height: 200,
                          margin: const EdgeInsets.symmetric(horizontal: 28),
                          color: borderNavy,
                        ),
                        // Right Login Form Column
                        Expanded(
                          flex: 6,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              TextField(
                                controller: email,
                                style: const TextStyle(color: Colors.white, fontSize: 14),
                                decoration: InputDecoration(
                                  filled: true,
                                  fillColor: inputBg,
                                  hintText: 'Email Administrator',
                                  hintStyle: const TextStyle(color: Color(0xff64748b), fontSize: 13.5),
                                  prefixIcon: const Icon(Icons.mail_outline_rounded, color: gold, size: 19),
                                  enabledBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(12),
                                    borderSide: const BorderSide(color: borderNavy),
                                  ),
                                  focusedBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(12),
                                    borderSide: const BorderSide(color: gold, width: 1.4),
                                  ),
                                  contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                                ),
                              ),
                              const SizedBox(height: 12),
                              TextField(
                                controller: password,
                                obscureText: obscurePassword,
                                style: const TextStyle(color: Colors.white, fontSize: 14),
                                onSubmitted: (_) => login(),
                                decoration: InputDecoration(
                                  filled: true,
                                  fillColor: inputBg,
                                  hintText: 'Kata Sandi',
                                  hintStyle: const TextStyle(color: Color(0xff64748b), fontSize: 13.5),
                                  prefixIcon: const Icon(Icons.lock_outline_rounded, color: gold, size: 19),
                                  suffixIcon: IconButton(
                                    onPressed: () => setState(() => obscurePassword = !obscurePassword),
                                    icon: Icon(
                                      obscurePassword
                                          ? Icons.visibility_off_outlined
                                          : Icons.visibility_outlined,
                                      color: const Color(0xff94a3b8),
                                      size: 19,
                                    ),
                                  ),
                                  enabledBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(12),
                                    borderSide: const BorderSide(color: borderNavy),
                                  ),
                                  focusedBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(12),
                                    borderSide: const BorderSide(color: gold, width: 1.4),
                                  ),
                                  contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                                ),
                              ),
                              const SizedBox(height: 10),
                              Row(
                                children: [
                                  SizedBox(
                                    width: 20,
                                    height: 20,
                                    child: Checkbox(
                                      value: rememberMe,
                                      activeColor: gold,
                                      side: const BorderSide(color: Color(0xff475569)),
                                      onChanged: (v) => setState(() => rememberMe = v ?? false),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  const Text(
                                    'Ingat saya di perangkat ini',
                                    style: TextStyle(color: Color(0xff94a3b8), fontSize: 12),
                                  ),
                                ],
                              ),
                              if (error != null) ...[
                                const SizedBox(height: 10),
                                Text(
                                  error!,
                                  style: const TextStyle(color: Colors.redAccent, fontSize: 12),
                                ),
                              ],
                              const SizedBox(height: 16),
                              SizedBox(
                                height: 46,
                                child: FilledButton(
                                  onPressed: loading ? null : login,
                                  style: FilledButton.styleFrom(
                                    backgroundColor: gold,
                                    foregroundColor: bgNavy,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                  ),
                                  child: loading
                                      ? const SizedBox(
                                          width: 20,
                                          height: 20,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                            color: bgNavy,
                                          ),
                                        )
                                      : const Row(
                                          mainAxisAlignment: MainAxisAlignment.center,
                                          children: [
                                            Text(
                                              'Masuk ke Dashboard',
                                              style: TextStyle(
                                                fontWeight: FontWeight.w800,
                                                fontSize: 14,
                                              ),
                                            ),
                                            SizedBox(width: 8),
                                            Icon(Icons.arrow_forward_rounded, size: 18),
                                          ],
                                        ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 22),
                    const Text(
                      '© 2026 Tim Proyek PML MAMPIR',
                      style: TextStyle(color: Color(0xff64748b), fontSize: 11),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class AdminDashboard extends StatefulWidget {
  const AdminDashboard({
    super.key,
    required this.token,
    this.adminEmail = 'admin@mampir.id',
  });
  final String token;
  final String adminEmail;
  @override
  State<AdminDashboard> createState() => _AdminDashboardState();
}

class _AdminDashboardState extends State<AdminDashboard> {
  List<Map<String, dynamic>> places = [];
  List<Map<String, dynamic>> categories = [];
  List<Map<String, dynamic>> preferences = [];
  bool loading = true;
  String? error;

  final TextEditingController searchController = TextEditingController();
  String selectedZone = 'Semua Wilayah';

  static const List<String> zones = [
    'Semua Wilayah',
    'Purwokerto Kota',
    'Baturraden',
    'Purwokerto Utara (Unsoed)',
    'Sokaraja',
    'Purwokerto Timur & Sumbang',
    'Purwokerto Barat & Selatan',
  ];

  Map<String, String> get headers => {
    'apikey': supabaseAnonKey,
    'Authorization': 'Bearer ${widget.token}',
    'Content-Type': 'application/json',
    'Prefer': 'return=representation',
  };

  static String _getZoneKeyword(String zone) {
    final l = zone.toLowerCase();
    if (l.contains('baturraden')) return 'baturraden';
    if (l.contains('sokaraja')) return 'sokaraja';
    if (l.contains('utara') || l.contains('unsoed')) return 'utara';
    if (l.contains('timur') || l.contains('sumbang')) return 'timur';
    if (l.contains('barat')) return 'barat';
    if (l.contains('selatan')) return 'selatan';
    return 'purwokerto';
  }

  List<Map<String, dynamic>> get filteredPlaces {
    return places.where((place) {
      if (selectedZone != 'Semua Wilayah') {
        final city = (place['city'] as String? ?? '').toLowerCase();
        final addr = (place['address'] as String? ?? '').toLowerCase();
        final kw = _getZoneKeyword(selectedZone);
        if (!city.contains(kw) && !addr.contains(kw)) {
          return false;
        }
      }
      final query = searchController.text.trim().toLowerCase();
      if (query.isNotEmpty) {
        final name = (place['name'] as String? ?? '').toLowerCase();
        final cat = (place['category'] as String? ?? '').toLowerCase();
        final addr = (place['address'] as String? ?? '').toLowerCase();
        if (!name.contains(query) && !cat.contains(query) && !addr.contains(query)) {
          return false;
        }
      }
      return true;
    }).toList();
  }

  double get _averageRating {
    if (places.isEmpty) return 0;
    return places.fold<double>(
          0,
          (sum, place) => sum + ((place['rating'] as num?)?.toDouble() ?? 0),
        ) /
        places.length;
  }

  double get _averageBudget {
    if (places.isEmpty) return 0;
    return places.fold<double>(
          0,
          (sum, place) =>
              sum +
              ((place['avg_price'] as num?)?.toDouble() ??
                  ((place['min_price'] as num?)?.toDouble() ?? 0)),
        ) /
        places.length;
  }

  Future<void> loadPlaces() async {
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final response = await http.get(
        Uri.parse('$supabaseUrl/rest/v1/places?select=*&order=name.asc'),
        headers: headers,
      );
      if (response.statusCode != 200) {
        throw Exception('Gagal mengambil katalog tempat.');
      }
      setState(
        () => places = (jsonDecode(response.body) as List<dynamic>)
            .cast<Map<String, dynamic>>(),
      );
      final results = await Future.wait([
        http.get(
          Uri.parse(
            '$supabaseUrl/rest/v1/categories?select=*&is_active=eq.true&order=sort_order,name',
          ),
          headers: headers,
        ),
        http.get(
          Uri.parse(
            '$supabaseUrl/rest/v1/preferences?select=*&is_active=eq.true&order=sort_order,name',
          ),
          headers: headers,
        ),
      ]);
      if (results[0].statusCode == 200) {
        categories = (jsonDecode(results[0].body) as List<dynamic>)
            .cast<Map<String, dynamic>>();
      }
      if (results[1].statusCode == 200) {
        preferences = (jsonDecode(results[1].body) as List<dynamic>)
            .cast<Map<String, dynamic>>();
      }
    } catch (e) {
      setState(() => error = e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> savePlace(Map<String, dynamic> place) async {
    final editableFields = <String, dynamic>{
      'name': place['name'],
      'address': place['address'],
      'description': place['description'],
      'image_url': place['image_url'],
      'open_hours': place['open_hours'],
      'owner_phone': place['owner_phone'],
      'min_price': place['min_price'],
      'max_price': place['max_price'],
      'avg_price': place['avg_price'],
      'category': place['category'],
      'facilities': place['facilities'],
      'latitude': place['latitude'],
      'longitude': place['longitude'],
      'menu_highlights': place['menu_highlights'],
    };
    var payload = <String, dynamic>{...place, 'override_fields': editableFields};
    var response = await http.patch(
      Uri.parse('$supabaseUrl/rest/v1/places?id=eq.${place['id']}'),
      headers: headers,
      body: jsonEncode(payload),
    );
    if ((response.statusCode < 200 || response.statusCode >= 300) &&
        response.body.contains('owner_phone')) {
      payload = Map<String, dynamic>.from(payload)..remove('owner_phone');
      response = await http.patch(
        Uri.parse('$supabaseUrl/rest/v1/places?id=eq.${place['id']}'),
        headers: headers,
        body: jsonEncode(payload),
      );
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception('Gagal menyimpan perubahan.');
    }
    final category = categories.where(
      (item) => item['name'] == place['category'],
    );
    if (category.isNotEmpty) {
      final categoryResponse = await http.post(
        Uri.parse('$supabaseUrl/rest/v1/place_categories?on_conflict=place_id'),
        headers: {...headers, 'Prefer': 'resolution=merge-duplicates'},
        body: jsonEncode({
          'place_id': place['id'],
          'category_id': category.first['id'],
        }),
      );
      if (categoryResponse.statusCode < 200 ||
          categoryResponse.statusCode >= 300) {
        throw Exception('Gagal menyimpan kategori tempat.');
      }
    }
    final deletePreferences = await http.delete(
      Uri.parse(
        '$supabaseUrl/rest/v1/place_preferences?place_id=eq.${place['id']}',
      ),
      headers: headers,
    );
    if (deletePreferences.statusCode < 200 ||
        deletePreferences.statusCode >= 300) {
      throw Exception('Gagal memperbarui preferensi tempat.');
    }
    final selectedPreferences = preferences
        .where(
          (item) => (place['facilities'] as List<dynamic>? ?? const [])
              .contains(item['name']),
        )
        .map((item) => {'place_id': place['id'], 'preference_id': item['id']})
        .toList();
    if (selectedPreferences.isNotEmpty) {
      final preferenceResponse = await http.post(
        Uri.parse('$supabaseUrl/rest/v1/place_preferences'),
        headers: headers,
        body: jsonEncode(selectedPreferences),
      );
      if (preferenceResponse.statusCode < 200 ||
          preferenceResponse.statusCode >= 300) {
        throw Exception('Gagal menyimpan preferensi tempat.');
      }
    }
    await loadPlaces();
  }

  Future<void> syncGoogle() async {
    final response = await http.post(
      Uri.parse('$supabaseUrl/functions/v1/sync-places'),
      headers: headers,
    );
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception(
        'Sinkronisasi gagal (${response.statusCode}). Pastikan Edge Function sync-places sudah aktif.',
      );
    }

    await loadPlaces();
  }

  Future<void> manageLookupValues({
    required String table,
    required String title,
    required List<Map<String, dynamic>> values,
  }) async {
    final controller = TextEditingController();
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('Kelola $title'),
        content: SizedBox(
          width: 520,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: values
                    .map(
                      (value) => InputChip(
                        label: Text('${value['name']}'),
                        onDeleted: () async {
                          await http.patch(
                            Uri.parse(
                              '$supabaseUrl/rest/v1/$table?id=eq.${value['id']}',
                            ),
                            headers: headers,
                            body: jsonEncode({'is_active': false}),
                          );
                          if (dialogContext.mounted) {
                            Navigator.pop(dialogContext);
                          }
                          await loadPlaces();
                        },
                      ),
                    )
                    .toList(),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: controller,
                decoration: InputDecoration(
                  labelText: 'Tambah $title',
                  suffixIcon: IconButton(
                    icon: const Icon(Icons.add),
                    onPressed: () async {
                      final name = controller.text.trim();
                      if (name.isEmpty) return;
                      await http.post(
                        Uri.parse('$supabaseUrl/rest/v1/$table'),
                        headers: headers,
                        body: jsonEncode({'name': name}),
                      );
                      controller.clear();
                      if (dialogContext.mounted) {
                        Navigator.pop(dialogContext);
                      }
                      await loadPlaces();
                    },
                  ),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Tutup'),
          ),
        ],
      ),
    );
  }

  Future<void> addPlace(Map<String, dynamic> place) async {
    var payload = Map<String, dynamic>.from(place);
    var response = await http.post(
      Uri.parse('$supabaseUrl/rest/v1/places'),
      headers: headers,
      body: jsonEncode(payload),
    );
    if ((response.statusCode < 200 || response.statusCode >= 300) &&
        response.body.contains('owner_phone')) {
      payload.remove('owner_phone');
      response = await http.post(
        Uri.parse('$supabaseUrl/rest/v1/places'),
        headers: headers,
        body: jsonEncode(payload),
      );
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception('Gagal menambahkan tempat (${response.statusCode}): ${response.body}');
    }
    await loadPlaces();
  }

  Future<void> deletePlace(Map<String, dynamic> place) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Konfirmasi Hapus Tempat'),
        content: Text(
          'Apakah Anda yakin ingin menghapus "${place['name']}" dari katalog? '
          'Tindakan ini akan menghapus data dari sistem database Supabase.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.redAccent),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    try {
      final response = await http.delete(
        Uri.parse('$supabaseUrl/rest/v1/places?id=eq.${place['id']}'),
        headers: headers,
      );
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw Exception('Gagal menghapus tempat (${response.statusCode}).');
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Tempat "${place['name']}" berhasil dihapus.')),
        );
      }
      await loadPlaces();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('$e'), backgroundColor: Colors.redAccent),
        );
      }
    }
  }

  Future<void> showStats() async {
    final response = await http.get(
      Uri.parse(
        '$supabaseUrl/rest/v1/analytics_events?select=event_name,created_at&limit=1000',
      ),
      headers: headers,
    );
    if (!mounted) return;
    final eventCount = response.statusCode == 200
        ? (jsonDecode(response.body) as List<dynamic>).length
        : 0;

    final avgRating = _averageRating;
    final avgBudget = _averageBudget;

    // Hitung sebaran tempat per 7 zona wilayah Purwokerto
    final zoneCounts = <String, int>{};
    for (final z in zones.where((z) => z != 'Semua Wilayah')) {
      final kw = _getZoneKeyword(z);
      final count = places.where((p) {
        final c = (p['city'] as String? ?? '').toLowerCase();
        final a = (p['address'] as String? ?? '').toLowerCase();
        return c.contains(kw) || a.contains(kw);
      }).length;
      zoneCounts[z] = count;
    }

    showDialog<void>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.analytics_rounded, color: Color(0xffd99b25)),
            SizedBox(width: 10),
            Text('Statistik Kuliner Purwokerto (WADM-1)'),
          ],
        ),
        content: SizedBox(
          width: 520,
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        Column(
                          children: [
                            const Text('Total Tempat', style: TextStyle(fontSize: 12, color: Colors.grey)),
                            const SizedBox(height: 4),
                            Text('${places.length}', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                          ],
                        ),
                        Column(
                          children: [
                            const Text('Rating Rata-rata', style: TextStyle(fontSize: 12, color: Colors.grey)),
                            const SizedBox(height: 4),
                            Text('${avgRating.toStringAsFixed(1)} ★', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.amber)),
                          ],
                        ),
                        Column(
                          children: [
                            const Text('Rata-rata Budget', style: TextStyle(fontSize: 12, color: Colors.grey)),
                            const SizedBox(height: 4),
                            Text('Rp ${avgBudget.toStringAsFixed(0)}', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Color(0xffd99b25))),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                const Text(
                  'Distribusi Sebaran Tempat per 7 Zona Wilayah:',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                ),
                const SizedBox(height: 8),
                ...zoneCounts.entries.map((e) {
                  final pct = places.isNotEmpty ? (e.value / places.length * 100).toStringAsFixed(1) : '0';
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(
                      children: [
                        Expanded(child: Text(e.key, style: const TextStyle(fontSize: 13))),
                        Text('${e.value} tempat ($pct%)', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
                      ],
                    ),
                  );
                }),
                const Divider(height: 24),
                Text(
                  'Event analitik tercatat: $eventCount interaksi',
                  style: const TextStyle(fontSize: 12, color: Colors.grey),
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Tutup'),
          ),
        ],
      ),
    );
  }

  @override
  void initState() {
    super.initState();
    loadPlaces();
  }

  Widget _buildSidebar(BuildContext context, bool isDark) {
    final bg = isDark ? const Color(0xff1b1f27) : Colors.white;
    final border = isDark ? const Color(0xff2c3340) : const Color(0xffe5e7eb);
    final titleColor = isDark ? Colors.white : const Color(0xff1f2937);
    final mutedColor = isDark ? const Color(0xff9ca3af) : const Color(0xff6b7280);
    final emailDisplay = widget.adminEmail.isNotEmpty
        ? widget.adminEmail
        : 'admin@mampir.id';

    return Container(
      width: 264,
      decoration: BoxDecoration(
        color: bg,
        border: Border(right: BorderSide(color: border)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 14),
            child: Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: Image.asset(
                    'assets/logo.jpg',
                    width: 40,
                    height: 40,
                    fit: BoxFit.cover,
                  ),
                ),
                const SizedBox(width: 12),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'MAMPIR',
                      style: TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 17,
                        letterSpacing: 0.4,
                        color: titleColor,
                      ),
                    ),
                    Container(
                      margin: const EdgeInsets.only(top: 2),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xfffef3c7),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: const Text(
                        'ADMIN DASHBOARD',
                        style: TextStyle(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w800,
                          color: Color(0xffb45309),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xff14261f) : const Color(0xffecfdf5),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: isDark ? const Color(0xff1f4738) : const Color(0xffa7f3d0),
                ),
              ),
              child: Row(
                children: [
                  const Icon(Icons.circle, size: 8, color: Color(0xff10b981)),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'Supabase Online',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: isDark ? const Color(0xff6ee7b7) : const Color(0xff065f46),
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: isDark ? Colors.black26 : Colors.white,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      '${places.length} Cafe',
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        color: mutedColor,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 18),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                    child: Text(
                      'AKSI & SINKRONISASI',
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.8,
                        color: mutedColor,
                      ),
                    ),
                  ),
                  ListTile(
                    dense: true,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    leading: Icon(Icons.sync, size: 19, color: titleColor),
                    title: Text('Sinkron Google API', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: titleColor)),
                    onTap: () async {
                      try {
                        await syncGoogle();
                      } catch (e) {
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
                        }
                      }
                    },
                  ),
                  ListTile(
                    dense: true,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    leading: Icon(Icons.refresh, size: 19, color: titleColor),
                    title: Text('Muat Ulang Data', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: titleColor)),
                    onTap: loadPlaces,
                  ),
                  const SizedBox(height: 18),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                    child: Text(
                      'TEMA TAMPILAN',
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.8,
                        color: mutedColor,
                      ),
                    ),
                  ),
                  const SizedBox(height: 4),
                  ValueListenableBuilder<ThemeMode>(
                    valueListenable: adminThemeMode,
                    builder: (_, mode, _) => Container(
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        color: isDark ? const Color(0xff14171d) : const Color(0xfff3f4f6),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: border),
                      ),
                      child: Row(
                        children: [
                          _themeChoiceChip(
                            icon: Icons.dark_mode_outlined,
                            label: 'Gelap',
                            selected: mode == ThemeMode.dark,
                            isDark: isDark,
                            onTap: () => adminThemeMode.value = ThemeMode.dark,
                          ),
                          _themeChoiceChip(
                            icon: Icons.light_mode_outlined,
                            label: 'Terang',
                            selected: mode == ThemeMode.light,
                            isDark: isDark,
                            onTap: () => adminThemeMode.value = ThemeMode.light,
                          ),
                          _themeChoiceChip(
                            icon: Icons.laptop_mac_rounded,
                            label: 'Sistem',
                            selected: mode == ThemeMode.system,
                            isDark: isDark,
                            onTap: () => adminThemeMode.value = ThemeMode.system,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
            child: Column(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: isDark ? const Color(0xff14171d) : const Color(0xfff9fafb),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: border),
                  ),
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 18,
                        backgroundColor: const Color(0xfffef3c7),
                        child: const Text(
                          'AD',
                          style: TextStyle(
                            color: Color(0xffb45309),
                            fontWeight: FontWeight.w800,
                            fontSize: 12,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Administrator',
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 13,
                                color: titleColor,
                              ),
                            ),
                            Text(
                              emailDisplay,
                              style: TextStyle(fontSize: 11, color: mutedColor),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: TextButton.icon(
                    onPressed: () => Navigator.of(context).pushReplacement(
                      MaterialPageRoute(builder: (_) => const AdminLoginPage()),
                    ),
                    style: TextButton.styleFrom(
                      foregroundColor: Colors.redAccent,
                      alignment: Alignment.centerLeft,
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                    icon: const Icon(Icons.logout_rounded, size: 18),
                    label: const Text(
                      'Keluar Sesi',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _themeChoiceChip({
    required IconData icon,
    required String label,
    required bool selected,
    required bool isDark,
    required VoidCallback onTap,
  }) {
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 7),
          decoration: BoxDecoration(
            color: selected
                ? (isDark ? const Color(0xff2c3340) : Colors.white)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(8),
            border: selected
                ? Border.all(color: const Color(0xffe09f1f), width: 1.2)
                : null,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 13,
                color: selected
                    ? const Color(0xffd99b25)
                    : (isDark ? const Color(0xff9ca3af) : const Color(0xff6b7280)),
              ),
              const SizedBox(width: 4),
              Text(
                label,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  color: selected
                      ? (isDark ? Colors.white : const Color(0xff1f2937))
                      : (isDark ? const Color(0xff9ca3af) : const Color(0xff6b7280)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final scaffoldBg = isDark ? const Color(0xff14171d) : const Color(0xfffaf8f4);
    final cardBg = isDark ? const Color(0xff1b1f27) : Colors.white;
    final borderColor = isDark ? const Color(0xff2c3340) : const Color(0xffe5e7eb);
    final textPrimary = isDark ? Colors.white : const Color(0xff1f2937);
    final textMuted = isDark ? const Color(0xff9ca3af) : const Color(0xff6b7280);

    return Scaffold(
      backgroundColor: scaffoldBg,
      body: Row(
        children: [
          _buildSidebar(context, isDark),
          Expanded(
            child: Stack(
              children: [
                MandalaBackgroundOrnament(isDark: isDark),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
                  child: loading
                  ? const Center(child: CircularProgressIndicator())
                  : error != null
                  ? Center(child: Text(error!))
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Katalog Tempat Cafe',
                                  style: TextStyle(
                                    fontSize: 24,
                                    fontWeight: FontWeight.w800,
                                    color: textPrimary,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'Menampilkan ${filteredPlaces.length} dari ${places.length} data cafe & coffee shop di Purwokerto',
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: textMuted,
                                  ),
                                ),
                              ],
                            ),
                            FilledButton.icon(
                              onPressed: () async {
                                final newPlace = await showAddPlaceDialog(
                                  context,
                                  token: widget.token,
                                  categories: categories,
                                  preferences: preferences,
                                );
                                if (newPlace != null) {
                                  try {
                                    await addPlace(newPlace);
                                    if (context.mounted) {
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        const SnackBar(
                                          content: Text('Cafe baru berhasil ditambahkan ke Supabase!'),
                                        ),
                                      );
                                    }
                                  } catch (e) {
                                    if (context.mounted) {
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        SnackBar(
                                          content: Text('$e'),
                                          backgroundColor: Colors.redAccent,
                                        ),
                                      );
                                    }
                                  }
                                }
                              },
                              style: FilledButton.styleFrom(
                                backgroundColor: const Color(0xffd99b25),
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                              icon: const Icon(Icons.add),
                              label: const Text(
                                'Tambah Tempat Baru (WADM-3)',
                                style: TextStyle(fontWeight: FontWeight.w700),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 18),
                        Row(
                          children: [
                            Expanded(
                              flex: 3,
                              child: TextField(
                                controller: searchController,
                                decoration: InputDecoration(
                                  filled: true,
                                  fillColor: cardBg,
                                  hintText: 'Cari tempat berdasarkan nama, kategori, atau alamat (WADM-2)...',
                                  prefixIcon: const Icon(Icons.search, color: Color(0xffd99b25)),
                                  suffixIcon: searchController.text.isNotEmpty
                                      ? IconButton(
                                          icon: const Icon(Icons.clear),
                                          onPressed: () => setState(() => searchController.clear()),
                                        )
                                      : null,
                                  enabledBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(12),
                                    borderSide: BorderSide(color: borderColor),
                                  ),
                                  focusedBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(12),
                                    borderSide: const BorderSide(color: Color(0xffd99b25), width: 1.5),
                                  ),
                                  contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                                ),
                                onChanged: (_) => setState(() {}),
                              ),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              flex: 2,
                              child: DropdownButtonFormField<String>(
                                initialValue: selectedZone,
                                decoration: InputDecoration(
                                  filled: true,
                                  fillColor: cardBg,
                                  labelText: 'Filter 7 Zona Wilayah (WADM-2)',
                                  enabledBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(12),
                                    borderSide: BorderSide(color: borderColor),
                                  ),
                                  focusedBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(12),
                                    borderSide: const BorderSide(color: Color(0xffd99b25), width: 1.5),
                                  ),
                                  contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                                ),
                                items: zones
                                    .map((z) => DropdownMenuItem(value: z, child: Text(z, overflow: TextOverflow.ellipsis)))
                                    .toList(),
                                onChanged: (val) => setState(() => selectedZone = val ?? 'Semua Wilayah'),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 18),
                        Expanded(
                          child: filteredPlaces.isEmpty
                              ? const Center(
                                  child: Padding(
                                    padding: EdgeInsets.all(32),
                                    child: Text(
                                      'Tidak ada cafe yang sesuai dengan pencarian atau filter zona.',
                                      style: TextStyle(color: Colors.grey),
                                    ),
                                  ),
                                )
                              : ListView.separated(
                                  itemCount: filteredPlaces.length,
                                  separatorBuilder: (_, _) => const SizedBox(height: 12),
                                  itemBuilder: (_, index) {
                                    final place = filteredPlaces[index];
                                    final imgUrl = '${place['image_url'] ?? ''}'.trim();
                                    final menuCount = ((place['menu_highlights'] as List<dynamic>?) ?? const []).length;
                                    return Container(
                                      padding: const EdgeInsets.all(14),
                                      decoration: BoxDecoration(
                                        color: cardBg,
                                        borderRadius: BorderRadius.circular(16),
                                        border: Border.all(color: borderColor),
                                        boxShadow: const [
                                          BoxShadow(
                                            color: Color(0x0a000000),
                                            blurRadius: 8,
                                            offset: Offset(0, 2),
                                          ),
                                        ],
                                      ),
                                      child: Row(
                                        children: [
                                          ClipRRect(
                                            borderRadius: BorderRadius.circular(12),
                                            child: imgUrl.isNotEmpty
                                                ? Image.network(
                                                    imgUrl,
                                                    width: 84,
                                                    height: 68,
                                                    fit: BoxFit.cover,
                                                    errorBuilder: (_, _, _) => Container(
                                                      width: 84,
                                                      height: 68,
                                                      color: isDark ? const Color(0xff2c3340) : const Color(0xfff3f4f6),
                                                      child: const Icon(Icons.local_cafe_rounded, color: Color(0xffd99b25)),
                                                    ),
                                                  )
                                                : Container(
                                                    width: 84,
                                                    height: 68,
                                                    color: isDark ? const Color(0xff2c3340) : const Color(0xfff3f4f6),
                                                    child: const Icon(Icons.local_cafe_rounded, color: Color(0xffd99b25)),
                                                  ),
                                          ),
                                          const SizedBox(width: 16),
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment: CrossAxisAlignment.start,
                                              children: [
                                                Row(
                                                  children: [
                                                    Flexible(
                                                      child: Text(
                                                        '${place['name'] ?? '-'}',
                                                        style: TextStyle(
                                                          fontWeight: FontWeight.w800,
                                                          fontSize: 15,
                                                          color: textPrimary,
                                                        ),
                                                        overflow: TextOverflow.ellipsis,
                                                      ),
                                                    ),
                                                    const SizedBox(width: 8),
                                                    Container(
                                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                                      decoration: BoxDecoration(
                                                        color: const Color(0xfffef3c7),
                                                        borderRadius: BorderRadius.circular(6),
                                                      ),
                                                      child: Text(
                                                        '${place['category'] ?? 'Cafe'}',
                                                        style: const TextStyle(
                                                          fontSize: 11,
                                                          fontWeight: FontWeight.w700,
                                                          color: Color(0xffb45309),
                                                        ),
                                                      ),
                                                    ),
                                                    const SizedBox(width: 6),
                                                    Container(
                                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                                      decoration: BoxDecoration(
                                                        color: const Color(0xffe0f2fe),
                                                        borderRadius: BorderRadius.circular(6),
                                                      ),
                                                      child: Text(
                                                        '${place['city'] ?? 'Purwokerto'}',
                                                        style: const TextStyle(
                                                          fontSize: 11,
                                                          fontWeight: FontWeight.w600,
                                                          color: Color(0xff0369a1),
                                                        ),
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                                const SizedBox(height: 4),
                                                Row(
                                                  children: [
                                                    Icon(Icons.location_on_outlined, size: 14, color: textMuted),
                                                    const SizedBox(width: 4),
                                                    Expanded(
                                                      child: Text(
                                                        '${place['address'] ?? '-'}',
                                                        style: TextStyle(fontSize: 12, color: textMuted),
                                                        overflow: TextOverflow.ellipsis,
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                                const SizedBox(height: 6),
                                                Wrap(
                                                  spacing: 14,
                                                  runSpacing: 4,
                                                  children: [
                                                    Text(
                                                      'Rp ${place['min_price'] ?? 0} - Rp ${place['max_price'] ?? 0}',
                                                      style: const TextStyle(
                                                        fontSize: 12,
                                                        fontWeight: FontWeight.w700,
                                                        color: Color(0xff059669),
                                                      ),
                                                    ),
                                                    Text(
                                                      '★ ${place['rating'] ?? '-'}',
                                                      style: const TextStyle(
                                                        fontSize: 12,
                                                        fontWeight: FontWeight.w700,
                                                        color: Color(0xffd97706),
                                                      ),
                                                    ),
                                                    Text(
                                                      '🕒 ${place['open_hours'] ?? '-'}',
                                                      style: TextStyle(fontSize: 12, color: textMuted),
                                                    ),
                                                    Text(
                                                      '🍴 $menuCount Menu',
                                                      style: const TextStyle(
                                                        fontSize: 12,
                                                        fontWeight: FontWeight.w700,
                                                        color: Color(0xffb45309),
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ],
                                            ),
                                          ),
                                          const SizedBox(width: 12),
                                          Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              OutlinedButton.icon(
                                                onPressed: () async {
                                                  final updatedMenu = await showMenuEditor(context, place);
                                                  if (updatedMenu == null) return;
                                                  try {
                                                    await savePlace({
                                                      ...place,
                                                      'menu_highlights': updatedMenu,
                                                    });
                                                    if (context.mounted) {
                                                      ScaffoldMessenger.of(context).showSnackBar(
                                                        const SnackBar(
                                                          content: Text('Menu berhasil diperbarui & disinkronkan!'),
                                                        ),
                                                      );
                                                    }
                                                  } catch (e) {
                                                    if (context.mounted) {
                                                      ScaffoldMessenger.of(context).showSnackBar(
                                                        SnackBar(content: Text('$e')),
                                                      );
                                                    }
                                                  }
                                                },
                                                style: OutlinedButton.styleFrom(
                                                  foregroundColor: const Color(0xffb45309),
                                                  side: const BorderSide(color: Color(0xfffde68a)),
                                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                                ),
                                                icon: const Icon(Icons.restaurant_menu_rounded, size: 16),
                                                label: const Text('Menu'),
                                              ),
                                              const SizedBox(width: 8),
                                              OutlinedButton.icon(
                                                onPressed: () async {
                                                  final edited = await showPlaceEditor(
                                                    context,
                                                    place,
                                                    token: widget.token,
                                                    categories: categories,
                                                    preferences: preferences,
                                                  );
                                                  if (edited == null) return;
                                                  try {
                                                    await savePlace(edited);
                                                  } catch (e) {
                                                    if (context.mounted) {
                                                      ScaffoldMessenger.of(context).showSnackBar(
                                                        SnackBar(content: Text('$e')),
                                                      );
                                                    }
                                                  }
                                                },
                                                style: OutlinedButton.styleFrom(
                                                  foregroundColor: textPrimary,
                                                  backgroundColor: isDark ? const Color(0xff232833) : const Color(0xfffffbf0),
                                                  side: const BorderSide(color: Color(0xfffcd34d)),
                                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                                ),
                                                icon: const Icon(Icons.edit_outlined, size: 16),
                                                label: const Text('Edit'),
                                              ),
                                              const SizedBox(width: 4),
                                              IconButton(
                                                icon: const Icon(Icons.delete_outline, color: Colors.redAccent),
                                                tooltip: 'Hapus Tempat (WADM-5)',
                                                onPressed: () => deletePlace(place),
                                              ),
                                            ],
                                          ),
                                        ],
                                      ),
                                    );
                                  },
                                ),
                        ),
                      ],
                    ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

Future<String?> pickAndUploadPlaceImage(String token) async {
  final input = html.FileUploadInputElement()..accept = 'image/*';
  input.click();

  await input.onChange.first;
  if (input.files == null || input.files!.isEmpty) return null;

  final file = input.files!.first;
  final reader = html.FileReader();
  final completer = Completer<Uint8List?>();
  reader.onLoadEnd.listen((_) {
    if (reader.result is ByteBuffer) {
      completer.complete((reader.result as ByteBuffer).asUint8List());
    } else if (reader.result is Uint8List) {
      completer.complete(reader.result as Uint8List);
    } else {
      completer.complete(null);
    }
  });
  reader.onError.listen((_) => completer.complete(null));
  reader.readAsArrayBuffer(file);

  final bytes = await completer.future;
  if (bytes == null) throw Exception('Gagal membaca file gambar.');

  final ext = file.name.contains('.')
      ? file.name.split('.').last.toLowerCase()
      : 'jpg';
  final fileName = 'cafe_${DateTime.now().millisecondsSinceEpoch}.$ext';
  final contentType = file.type.isNotEmpty ? file.type : 'image/jpeg';

  final uploadUrl = Uri.parse(
    '$supabaseUrl/storage/v1/object/place-images/$fileName',
  );
  final response = await http.post(
    uploadUrl,
    headers: {
      'apikey': supabaseAnonKey,
      'Authorization': 'Bearer $token',
      'Content-Type': contentType,
      'x-upsert': 'true',
    },
    body: bytes,
  );

  if (response.statusCode < 200 || response.statusCode >= 300) {
    throw Exception('Upload gagal (${response.statusCode}): ${response.body}');
  }

  return '$supabaseUrl/storage/v1/object/public/place-images/$fileName';
}

Widget buildPhotoUploadField({
  required BuildContext context,
  required TextEditingController imageController,
  required String token,
}) {
  bool uploading = false;
  return StatefulBuilder(
    builder: (ctx, setPhotoState) {
      final url = imageController.text.trim();
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 8),
          Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: url.isNotEmpty
                    ? Image.network(
                        url,
                        width: 72,
                        height: 54,
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) => Container(
                          width: 72,
                          height: 54,
                          color: Colors.black26,
                          child: const Icon(Icons.broken_image_outlined),
                        ),
                      )
                    : Container(
                        width: 72,
                        height: 54,
                        color: Colors.black26,
                        child: const Icon(Icons.image_outlined),
                      ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    FilledButton.tonalIcon(
                      onPressed: uploading
                          ? null
                          : () async {
                              setPhotoState(() => uploading = true);
                              try {
                                final uploadedUrl =
                                    await pickAndUploadPlaceImage(token);
                                if (uploadedUrl != null) {
                                  setPhotoState(() {
                                    imageController.text = uploadedUrl;
                                  });
                                }
                              } catch (e) {
                                if (ctx.mounted) {
                                  ScaffoldMessenger.of(ctx).showSnackBar(
                                    SnackBar(
                                      content: Text('$e'),
                                      backgroundColor: Colors.redAccent,
                                    ),
                                  );
                                }
                              } finally {
                                if (ctx.mounted) {
                                  setPhotoState(() => uploading = false);
                                }
                              }
                            },
                      icon: uploading
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.upload_file_rounded),
                      label: Text(
                        uploading ? 'Mengupload...' : 'Upload Foto dari PC',
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      url.isNotEmpty ? 'Foto terpasang' : 'Belum ada foto',
                      style: Theme.of(ctx).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            ],
          ),
          TextField(
            controller: imageController,
            decoration: const InputDecoration(
              labelText: 'URL Foto (otomatis terisi saat upload)',
            ),
            onChanged: (_) => setPhotoState(() {}),
          ),
          const SizedBox(height: 6),
        ],
      );
    },
  );
}

Future<List<Map<String, dynamic>>?> showMenuEditor(
  BuildContext context,
  Map<String, dynamic> place,
) {
  final rawList = (place['menu_highlights'] as List<dynamic>?) ?? const [];
  final items = rawList.map((e) {
    final m = e is Map<String, dynamic>
        ? e
        : <String, dynamic>{'name': '$e', 'price': 0};
    return {
      'name': TextEditingController(text: '${m['name'] ?? ''}'),
      'price': TextEditingController(text: '${m['price'] ?? 0}'),
    };
  }).toList();

  return showDialog<List<Map<String, dynamic>>>(
    context: context,
    builder: (dialogCtx) => StatefulBuilder(
      builder: (ctx, setModalState) => AlertDialog(
        title: Row(
          children: [
            const Icon(Icons.restaurant_menu_rounded, color: Color(0xffd99b25)),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'Edit Menu — ${place['name'] ?? ''}',
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        content: SizedBox(
          width: 560,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (items.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 16),
                    child: Text(
                      'Belum ada menu andalan. Klik "+ Tambah Menu" di bawah.',
                    ),
                  ),
                ...List.generate(items.length, (i) {
                  final row = items[i];
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Row(
                      children: [
                        Expanded(
                          flex: 3,
                          child: TextField(
                            controller: row['name'],
                            decoration: InputDecoration(
                              labelText: 'Nama Menu ${i + 1}',
                              isDense: true,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          flex: 2,
                          child: TextField(
                            controller: row['price'],
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(
                              labelText: 'Harga (Rp)',
                              isDense: true,
                            ),
                          ),
                        ),
                        IconButton(
                          icon: const Icon(
                            Icons.delete_outline,
                            color: Colors.redAccent,
                          ),
                          tooltip: 'Hapus Menu',
                          onPressed: () =>
                              setModalState(() => items.removeAt(i)),
                        ),
                      ],
                    ),
                  );
                }),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: () {
                    setModalState(() {
                      items.add({
                        'name': TextEditingController(),
                        'price': TextEditingController(text: '20000'),
                      });
                    });
                  },
                  icon: const Icon(Icons.add),
                  label: const Text('Tambah Menu'),
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () {
              final result = items
                  .map(
                    (row) => <String, dynamic>{
                      'name': row['name']!.text.trim(),
                      'price': int.tryParse(row['price']!.text.trim()) ?? 0,
                    },
                  )
                  .where((m) => (m['name'] as String).isNotEmpty)
                  .toList();
              Navigator.pop(dialogCtx, result);
            },
            child: const Text('Simpan Menu'),
          ),
        ],
      ),
    ),
  );
}

Widget buildFacilitiesSelector({
  required TextEditingController facilitiesController,
  required List<Map<String, dynamic>> preferences,
}) {
  const defaultOptions = [
    'WiFi',
    'Colokan',
    'AC',
    'Indoor',
    'Outdoor',
    'Parkir',
    'Mushola',
    'Musik',
    'Romantis',
    'Lesehan',
    'Ramah Hewan',
  ];
  final allOptions = <String>{
    ...defaultOptions,
    ...preferences.map((e) => '${e['name'] ?? ''}'.trim()).where((s) => s.isNotEmpty),
  }.toList();

  return StatefulBuilder(
    builder: (ctx, setFacState) {
      final selectedSet = facilitiesController.text
          .split(',')
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty)
          .toSet();

      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 10),
          const Text(
            'Fasilitas Tersedia (klik untuk pilih/hapus):',
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: allOptions.map((opt) {
              final isSelected = selectedSet.any(
                (s) => s.toLowerCase() == opt.toLowerCase(),
              );
              return FilterChip(
                label: Text(opt, style: const TextStyle(fontSize: 12)),
                selected: isSelected,
                selectedColor: const Color(0xfffef3c7),
                checkmarkColor: const Color(0xffb45309),
                onSelected: (checked) {
                  final next = facilitiesController.text
                      .split(',')
                      .map((e) => e.trim())
                      .where((e) => e.isNotEmpty)
                      .toList();
                  if (checked) {
                    if (!next.any((e) => e.toLowerCase() == opt.toLowerCase())) {
                      next.add(opt);
                    }
                  } else {
                    next.removeWhere((e) => e.toLowerCase() == opt.toLowerCase());
                  }
                  setFacState(() {
                    facilitiesController.text = next.join(', ');
                  });
                },
              );
            }).toList(),
          ),
          const SizedBox(height: 6),
          TextField(
            controller: facilitiesController,
            decoration: const InputDecoration(
              labelText: 'Fasilitas (atau ketik manual, pisahkan koma)',
              hintText: 'WiFi, Colokan, AC, Parkir',
            ),
            onChanged: (_) => setFacState(() {}),
          ),
        ],
      );
    },
  );
}

Future<Map<String, dynamic>?> showPlaceEditor(
  BuildContext context,
  Map<String, dynamic> source, {
  required String token,
  required List<Map<String, dynamic>> categories,
  required List<Map<String, dynamic>> preferences,
}) {
  final name = TextEditingController(text: '${source['name'] ?? ''}');
  final description = TextEditingController(
    text: '${source['description'] ?? ''}',
  );
  final address = TextEditingController(text: '${source['address'] ?? ''}');
  final image = TextEditingController(text: '${source['image_url'] ?? ''}');
  final openHours = TextEditingController(
    text: '${source['open_hours'] ?? ''}',
  );
  final ownerPhone = TextEditingController(
    text: '${source['owner_phone'] ?? ''}',
  );
  final minPrice = TextEditingController(text: '${source['min_price'] ?? 0}');
  final maxPrice = TextEditingController(text: '${source['max_price'] ?? 0}');
  final latitude = TextEditingController(text: '${source['latitude'] ?? ''}');
  final longitude = TextEditingController(text: '${source['longitude'] ?? ''}');
  final facilities = TextEditingController(
    text: ((source['facilities'] as List<dynamic>?) ?? const []).join(', '),
  );
  var selectedCategory =
      '${source['category'] ?? categories.firstOrNull?['name'] ?? ''}';
  return showDialog<Map<String, dynamic>>(
    context: context,
    builder: (_) => AlertDialog(
      title: const Text('Edit tempat'),
      content: SizedBox(
        width: 620,
        child: SingleChildScrollView(
          child: Column(
            children: [
              TextField(
                controller: name,
                decoration: const InputDecoration(labelText: 'Nama'),
              ),
              TextField(
                controller: address,
                decoration: const InputDecoration(labelText: 'Alamat'),
              ),
              TextField(
                controller: description,
                decoration: const InputDecoration(labelText: 'Deskripsi'),
              ),
              buildPhotoUploadField(
                context: context,
                imageController: image,
                token: token,
              ),
              TextField(
                controller: openHours,
                decoration: const InputDecoration(labelText: 'Jam buka'),
              ),
              TextField(
                controller: ownerPhone,
                decoration: const InputDecoration(
                  labelText: 'No. WhatsApp Pemilik',
                  hintText: 'Contoh: 081234567890',
                ),
                keyboardType: TextInputType.phone,
              ),
              DropdownButtonFormField<String>(
                initialValue:
                    categories.any((item) => item['name'] == selectedCategory)
                    ? selectedCategory
                    : null,
                decoration: const InputDecoration(labelText: 'Kategori'),
                items: categories
                    .map(
                      (item) => DropdownMenuItem<String>(
                        value: '${item['name']}',
                        child: Text('${item['name']}'),
                      ),
                    )
                    .toList(),
                onChanged: (value) =>
                    selectedCategory = value ?? selectedCategory,
              ),
              buildFacilitiesSelector(
                facilitiesController: facilities,
                preferences: preferences,
              ),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: latitude,
                      decoration: const InputDecoration(labelText: 'Latitude'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextField(
                      controller: longitude,
                      decoration: const InputDecoration(labelText: 'Longitude'),
                    ),
                  ),
                ],
              ),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: minPrice,
                      decoration: const InputDecoration(
                        labelText: 'Budget minimum',
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextField(
                      controller: maxPrice,
                      decoration: const InputDecoration(
                        labelText: 'Budget maksimum',
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Batal'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, {
            ...source,
            'name': name.text.trim(),
            'address': address.text.trim(),
            'description': description.text.trim(),
            'image_url': image.text.trim(),
            'open_hours': openHours.text.trim(),
            'owner_phone': ownerPhone.text.trim(),
            'category': selectedCategory,
            'facilities': facilities.text
                .split(',')
                .map((item) => item.trim())
                .where((item) => item.isNotEmpty)
                .toList(),
            'latitude': double.tryParse(latitude.text) ?? source['latitude'],
            'longitude': double.tryParse(longitude.text) ?? source['longitude'],
            'min_price': int.tryParse(minPrice.text) ?? source['min_price'],
            'max_price': int.tryParse(maxPrice.text) ?? source['max_price'],
            'avg_price': ((int.tryParse(minPrice.text) ?? (source['min_price'] ?? 0)) +
                    (int.tryParse(maxPrice.text) ?? (source['max_price'] ?? 0))) ~/ 2,
          }),
          child: const Text('Simpan'),
        ),
      ],
    ),
  );
}

Future<Map<String, dynamic>?> showAddPlaceDialog(
  BuildContext context, {
  required String token,
  required List<Map<String, dynamic>> categories,
  required List<Map<String, dynamic>> preferences,
}) {
  final name = TextEditingController();
  final address = TextEditingController();
  final description = TextEditingController();
  final image = TextEditingController(text: 'https://images.unsplash.com/photo-1554118811-1e0d58224f24?auto=format&fit=crop&w=800&q=80');
  final openHours = TextEditingController(text: '09.00 - 22.00 WIB');
  final ownerPhone = TextEditingController();
  final minPrice = TextEditingController(text: '15000');
  final maxPrice = TextEditingController(text: '40000');
  final latitude = TextEditingController(text: '-7.4244');
  final longitude = TextEditingController(text: '109.2302');
  final facilities = TextEditingController(text: 'WiFi, Colokan, Parkir');

  var selectedCategory = categories.firstOrNull?['name']?.toString() ?? 'Cafe';
  var selectedCity = 'Purwokerto Kota';

  final availableZones = [
    'Purwokerto Kota',
    'Baturraden',
    'Purwokerto Utara (Unsoed)',
    'Sokaraja',
    'Purwokerto Timur & Sumbang',
    'Purwokerto Barat & Selatan',
  ];

  return showDialog<Map<String, dynamic>>(
    context: context,
    builder: (dialogCtx) => StatefulBuilder(
      builder: (ctx, setModalState) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.add_location_alt_rounded, color: Color(0xffd99b25)),
            SizedBox(width: 10),
            Text('Tambah Tempat Baru (WADM-3)'),
          ],
        ),
        content: SizedBox(
          width: 620,
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  controller: name,
                  decoration: const InputDecoration(
                    labelText: 'Nama Tempat *',
                    hintText: 'Contoh: Kopi Roemah Baturraden',
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        initialValue: selectedCategory,
                        decoration: const InputDecoration(labelText: 'Kategori *'),
                        items: (categories.isNotEmpty ? categories : [{'name': 'Cafe'}, {'name': 'Warkop'}, {'name': 'Restoran'}])
                            .map((item) => DropdownMenuItem<String>(
                                  value: '${item['name']}',
                                  child: Text('${item['name']}'),
                                ))
                            .toList(),
                        onChanged: (val) => setModalState(() => selectedCategory = val ?? selectedCategory),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        initialValue: selectedCity,
                        decoration: const InputDecoration(labelText: 'Zona Wilayah *'),
                        items: availableZones
                            .map((z) => DropdownMenuItem(value: z, child: Text(z, overflow: TextOverflow.ellipsis)))
                            .toList(),
                        onChanged: (val) => setModalState(() => selectedCity = val ?? selectedCity),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: address,
                  decoration: const InputDecoration(
                    labelText: 'Alamat Lengkap *',
                    hintText: 'Jl. Raya Purwokerto No. 12',
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: latitude,
                        decoration: const InputDecoration(
                          labelText: 'Latitude (-7.6 s/d -7.2) *',
                          hintText: '-7.4244',
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextField(
                        controller: longitude,
                        decoration: const InputDecoration(
                          labelText: 'Longitude (109.0 s/d 109.5) *',
                          hintText: '109.2302',
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: minPrice,
                        decoration: const InputDecoration(labelText: 'Harga Min (Rp)'),
                        keyboardType: TextInputType.number,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextField(
                        controller: maxPrice,
                        decoration: const InputDecoration(labelText: 'Harga Max (Rp)'),
                        keyboardType: TextInputType.number,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: openHours,
                  decoration: const InputDecoration(labelText: 'Jam Operasional'),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: ownerPhone,
                  decoration: const InputDecoration(
                    labelText: 'No. WhatsApp Pemilik',
                    hintText: 'Contoh: 081234567890',
                  ),
                  keyboardType: TextInputType.phone,
                ),
                const SizedBox(height: 12),
                buildPhotoUploadField(
                  context: ctx,
                  imageController: image,
                  token: token,
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: description,
                  maxLines: 2,
                  decoration: const InputDecoration(labelText: 'Deskripsi Singkat'),
                ),
                const SizedBox(height: 12),
                buildFacilitiesSelector(
                  facilitiesController: facilities,
                  preferences: preferences,
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () {
              final n = name.text.trim();
              final addr = address.text.trim();
              final lat = double.tryParse(latitude.text.trim());
              final lng = double.tryParse(longitude.text.trim());
              final min = int.tryParse(minPrice.text.trim()) ?? 0;
              final max = int.tryParse(maxPrice.text.trim()) ?? 0;

              if (n.isEmpty) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Nama tempat wajib diisi.'), backgroundColor: Colors.redAccent),
                );
                return;
              }
              if (addr.isEmpty) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Alamat tempat wajib diisi.'), backgroundColor: Colors.redAccent),
                );
                return;
              }
              if (lat == null || lat < -7.6 || lat > -7.2) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Latitude tidak valid untuk wilayah Purwokerto/Banyumas (-7.6 s/d -7.2).'),
                    backgroundColor: Colors.redAccent,
                  ),
                );
                return;
              }
              if (lng == null || lng < 109.0 || lng > 109.5) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Longitude tidak valid untuk wilayah Purwokerto/Banyumas (109.0 s/d 109.5).'),
                    backgroundColor: Colors.redAccent,
                  ),
                );
                return;
              }

              final facList = facilities.text
                  .split(',')
                  .map((e) => e.trim())
                  .where((e) => e.isNotEmpty)
                  .toList();

              final newId = 'pwt-${DateTime.now().millisecondsSinceEpoch}';
              final newPlace = {
                'id': newId,
                'name': n,
                'city': selectedCity,
                'category': selectedCategory,
                'address': addr,
                'description': description.text.trim(),
                'open_hours': openHours.text.trim(),
            'owner_phone': ownerPhone.text.trim(),
                'image_url': image.text.trim(),
                'latitude': lat,
                'longitude': lng,
                'min_price': min,
                'max_price': max,
                'avg_price': (min + max) ~/ 2,
                'rating': 4.5,
                'review_count': 10,
                'facilities': facList,
                'menu_highlights': <Map<String, dynamic>>[],
                'data_source': 'admin',
              };

              Navigator.pop(dialogCtx, newPlace);
            },
            child: const Text('Simpan Tempat'),
          ),
        ],
      ),
    ),
  );
}
