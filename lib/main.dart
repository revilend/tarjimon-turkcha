import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_overlay_window/flutter_overlay_window.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;
import 'package:sqflite/sqflite.dart';
import 'package:flutter_tts/flutter_tts.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const TurkchaLugatApp());
}

// Boshqa ilovalar ustida suzib yuruvchi jonli tarjimon oynasi (Overlay Entry Point)
@pragma("vm:entry-point")
void overlayMain() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(
    const MaterialApp(
      debugShowCheckedModeBanner: false,
      home: SuzuvchiTarjimonOyna(),
    ),
  );
}

class SuzuvchiTarjimonOyna extends StatefulWidget {
  const SuzuvchiTarjimonOyna({super.key});

  @override
  State<SuzuvchiTarjimonOyna> createState() => _SuzuvchiTarjimonOynaState();
}

class _SuzuvchiTarjimonOynaState extends State<SuzuvchiTarjimonOyna> {
  bool _kengaytirilgan = false;
  bool _trToUz = true;
  final TextEditingController _ctrl = TextEditingController();
  String _natija = '';
  bool _yuklanmoqda = false;

  Future<void> _tarjima() async {
    final q = _ctrl.text.trim();
    if (q.isEmpty) return;
    setState(() => _yuklanmoqda = true);

    final sl = _trToUz ? 'tr' : 'uz';
    final tl = _trToUz ? 'uz' : 'tr';
    try {
      final uri = Uri.parse(
        'https://translate.googleapis.com/translate_a/single?client=gtx&sl=$sl&tl=$tl&dt=t&q=${Uri.encodeComponent(q)}',
      );
      final resp = await http.get(uri, headers: {
        'User-Agent': 'Mozilla/5.0 (Linux; Android 14) AppleWebKit/537.36',
      }).timeout(const Duration(seconds: 7));

      if (resp.statusCode == 200) {
        final decoded = jsonDecode(resp.body);
        final buf = StringBuffer();
        if (decoded is List && decoded.isNotEmpty && decoded[0] is List) {
          for (var part in decoded[0]) {
            if (part is List && part.isNotEmpty && part[0] != null) {
              buf.write(part[0].toString());
            }
          }
        }
        setState(() {
          _natija = buf.toString().trim();
          _yuklanmoqda = false;
        });
        return;
      }
    } catch (_) {}
    setState(() {
      _natija = 'Internetni tekshiring';
      _yuklanmoqda = false;
    });
  }

  Future<void> _buferdanTarjima() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    if (data?.text != null && data!.text!.trim().isNotEmpty) {
      _ctrl.text = data.text!.trim();
      await _tarjima();
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_kengaytirilgan) {
      return Material(
        color: Colors.transparent,
        child: Center(
          child: GestureDetector(
            onTap: () async {
              await FlutterOverlayWindow.resizeOverlay(330, 310, true);
              setState(() => _kengaytirilgan = true);
              await _buferdanTarjima();
            },
            child: Container(
              width: 58,
              height: 58,
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF991B1B), Color(0xFF7C3AED)],
                ),
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white, width: 2),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.35),
                    blurRadius: 8,
                  ),
                ],
              ),
              child: const Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.translate, color: Colors.white, size: 22),
                  Text(
                    'TR⇄UZ',
                    style: TextStyle(
                      color: Colors.amberAccent,
                      fontSize: 9,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return Material(
      color: Colors.transparent,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: const Color(0xFF0F172A),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: const Color(0xFF7C3AED), width: 1.5),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.45),
              blurRadius: 14,
            ),
          ],
        ),
        child: Column(
          children: [
            Row(
              children: [
                GestureDetector(
                  onTap: () {
                    setState(() {
                      _trToUz = !_trToUz;
                      if (_natija.isNotEmpty) {
                        final tmp = _ctrl.text;
                        _ctrl.text = _natija;
                        _natija = tmp;
                      }
                    });
                  },
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: const Color(0xFF7C3AED),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      _trToUz ? 'Turkish ⇄ Uzbek' : 'Uzbek ⇄ Turkish',
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ),
                const Spacer(),
                IconButton(
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                  icon: const Icon(Icons.content_paste,
                      color: Colors.amberAccent, size: 18),
                  onPressed: _buferdanTarjima,
                ),
                const SizedBox(width: 8),
                IconButton(
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                  icon: const Icon(Icons.minimize_rounded,
                      color: Colors.white70, size: 20),
                  onPressed: () async {
                    setState(() => _kengaytirilgan = false);
                    await FlutterOverlayWindow.resizeOverlay(64, 64, true);
                  },
                ),
                const SizedBox(width: 8),
                IconButton(
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                  icon: const Icon(Icons.close_rounded,
                      color: Colors.redAccent, size: 20),
                  onPressed: () async {
                    await FlutterOverlayWindow.closeOverlay();
                  },
                ),
              ],
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _ctrl,
              style: const TextStyle(color: Colors.white, fontSize: 14),
              decoration: InputDecoration(
                hintText: 'Soʻz yoki gap yozing...',
                hintStyle: const TextStyle(color: Colors.white38, fontSize: 13),
                filled: true,
                fillColor: const Color(0xFF1E293B),
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
                suffixIcon: IconButton(
                  icon: const Icon(Icons.send_rounded,
                      color: Color(0xFF818CF8), size: 20),
                  onPressed: _tarjima,
                ),
              ),
              onSubmitted: (_) => _tarjima(),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: const Color(0xFF1E293B),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: _yuklanmoqda
                    ? const Center(
                        child: SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                      )
                    : SingleChildScrollView(
                        child: Text(
                          _natija.isEmpty
                              ? 'Matnni nusxalang yoki yozing...'
                              : _natija,
                          style: TextStyle(
                            color: _natija.isEmpty
                                ? Colors.white38
                                : const Color(0xFF4DD0E1),
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class TurkchaLugatApp extends StatefulWidget {
  const TurkchaLugatApp({super.key});

  @override
  State<TurkchaLugatApp> createState() => _TurkchaLugatAppState();
}

class _TurkchaLugatAppState extends State<TurkchaLugatApp> {
  bool _tungiRejim = true;
  double _shriftMasshtabi = 1.0; // 0.9 (Kichik), 1.0 (O'rtacha), 1.2 (Katta)
  double _ovozTezligi = 0.48; // 0.32 (Sekin), 0.48 (O'rtacha), 0.68 (Tez)
  bool _clipboardAvto = true;
  bool _dialogAvtoOvoz = true;

  @override
  void initState() {
    super.initState();
    _sozlamalarniYuklash();
  }

  Future<void> _sozlamalarniYuklash() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _tungiRejim = prefs.getBool('tungi_rejim') ?? true;
      _shriftMasshtabi = prefs.getDouble('shrift_masshtab') ?? 1.0;
      _ovozTezligi = prefs.getDouble('ovoz_tezligi') ?? 0.48;
      _clipboardAvto = prefs.getBool('clipboard_avto') ?? true;
      _dialogAvtoOvoz = prefs.getBool('dialog_avto_ovoz') ?? true;
    });
  }

  Future<void> _sozlamaniSaqlash() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('tungi_rejim', _tungiRejim);
    await prefs.setDouble('shrift_masshtab', _shriftMasshtabi);
    await prefs.setDouble('ovoz_tezligi', _ovozTezligi);
    await prefs.setBool('clipboard_avto', _clipboardAvto);
    await prefs.setBool('dialog_avto_ovoz', _dialogAvtoOvoz);
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Sözlük — Turkcha-Oʻzbekcha Lugʻat & Tarjimon',
      debugShowCheckedModeBanner: false,
      themeMode: _tungiRejim ? ThemeMode.dark : ThemeMode.light,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFFB71C1C),
          primary: const Color(0xFFB71C1C),
          secondary: const Color(0xFF00695C),
          brightness: Brightness.light,
        ),
        useMaterial3: true,
        scaffoldBackgroundColor: const Color(0xFFF3EFE6),
      ),
      darkTheme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFFEF5350),
          primary: const Color(0xFFEF5350),
          secondary: const Color(0xFF4DB6AC),
          brightness: Brightness.dark,
        ),
        useMaterial3: true,
        scaffoldBackgroundColor: const Color(0xFF0F172A),
      ),
      home: AsosiyEkran(
        tungiRejim: _tungiRejim,
        shriftMasshtabi: _shriftMasshtabi,
        ovozTezligi: _ovozTezligi,
        clipboardAvto: _clipboardAvto,
        dialogAvtoOvoz: _dialogAvtoOvoz,
        onRejimAlmashtir: () {
          setState(() => _tungiRejim = !_tungiRejim);
          _sozlamaniSaqlash();
        },
        onShriftOzgardi: (val) {
          setState(() => _shriftMasshtabi = val);
          _sozlamaniSaqlash();
        },
        onTezlikOzgardi: (val) {
          setState(() => _ovozTezligi = val);
          _sozlamaniSaqlash();
        },
        onClipboardOzgardi: (val) {
          setState(() => _clipboardAvto = val);
          _sozlamaniSaqlash();
        },
        onDialogOvozOzgardi: (val) {
          setState(() => _dialogAvtoOvoz = val);
          _sozlamaniSaqlash();
        },
      ),
    );
  }
}

class AsosiyEkran extends StatefulWidget {
  final bool tungiRejim;
  final double shriftMasshtabi;
  final double ovozTezligi;
  final bool clipboardAvto;
  final bool dialogAvtoOvoz;
  final VoidCallback onRejimAlmashtir;
  final ValueChanged<double> onShriftOzgardi;
  final ValueChanged<double> onTezlikOzgardi;
  final ValueChanged<bool> onClipboardOzgardi;
  final ValueChanged<bool> onDialogOvozOzgardi;

  const AsosiyEkran({
    super.key,
    required this.tungiRejim,
    required this.shriftMasshtabi,
    required this.ovozTezligi,
    required this.clipboardAvto,
    required this.dialogAvtoOvoz,
    required this.onRejimAlmashtir,
    required this.onShriftOzgardi,
    required this.onTezlikOzgardi,
    required this.onClipboardOzgardi,
    required this.onDialogOvozOzgardi,
  });

  @override
  State<AsosiyEkran> createState() => _AsosiyEkranState();
}

class _AsosiyEkranState extends State<AsosiyEkran> with WidgetsBindingObserver {
  int _tanlanganTab = 0;
  Database? _db;
  List<Map<String, dynamic>> _filtrlanganSozlar = [];
  List<String> _guruhlar = ['Barchasi', '⭐ Sevimlilar'];
  String _tanlanganGuruh = 'Barchasi';
  int _jamiSozSoni = 0;
  Set<String> _sevimlilar = {};
  Map<String, dynamic>? _kunSozi;
  String? _buferMatni;
  String _oxirgiTekshirilganBufer = '';
  final TextEditingController _qidiruvController = TextEditingController();
  final FlutterTts _flutterTts = FlutterTts();
  bool _yuklanmoqda = true;

  static const MethodChannel _processTextChannel =
      MethodChannel('uz.lugat/process_text');

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _ttsSozlash();
    _sevimlilarniYuklash();
    _bazaniTayyorlash();
    _buferniTekshir();
    _tanlanganMatnniTingla();
  }

  Future<void> _tanlanganMatnniTingla() async {
    _processTextChannel.setMethodCallHandler((call) async {
      if (call.method == 'onTextSelected') {
        final matn = call.arguments?.toString().trim() ?? '';
        if (matn.isNotEmpty && mounted) {
          _tezkorTarjimaDialogOch(matn);
        }
      }
    });

    try {
      final initialText =
          await _processTextChannel.invokeMethod<String>('getInitialSelectedText');
      if (initialText != null && initialText.trim().isNotEmpty && mounted) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          _tezkorTarjimaDialogOch(initialText.trim());
        });
      }
    } catch (_) {}
  }

  Future<void> _tezkorTarjimaDialogOch(String matn) async {
    String natija = 'Tarjima qilinmoqda...';
    bool trToUz = true;

    Future<String> fetchTr(String q, bool toUz) async {
      final sl = toUz ? 'tr' : 'uz';
      final tl = toUz ? 'uz' : 'tr';
      try {
        final uri = Uri.parse(
          'https://translate.googleapis.com/translate_a/single?client=gtx&sl=$sl&tl=$tl&dt=t&q=${Uri.encodeComponent(q)}',
        );
        final resp = await http.get(uri, headers: {
          'User-Agent': 'Mozilla/5.0 (Linux; Android 14) AppleWebKit/537.36',
        }).timeout(const Duration(seconds: 7));
        if (resp.statusCode == 200) {
          final decoded = jsonDecode(resp.body);
          final buf = StringBuffer();
          if (decoded is List && decoded.isNotEmpty && decoded[0] is List) {
            for (var part in decoded[0]) {
              if (part is List && part.isNotEmpty && part[0] != null) {
                buf.write(part[0].toString());
              }
            }
          }
          if (buf.toString().trim().isNotEmpty) {
            return buf.toString().trim();
          }
        }
      } catch (_) {}
      return 'Tarjima topilmadi (internetni tekshiring)';
    }

    if (!mounted) return;
    showDialog(
      context: context,
      builder: (dCtx) => StatefulBuilder(
        builder: (context, setDState) {
          if (natija == 'Tarjima qilinmoqda...') {
            fetchTr(matn, trToUz).then((res) {
              if (context.mounted) {
                setDState(() => natija = res);
              }
            });
          }
          return AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(22),
            ),
            title: Row(
              children: [
                const Icon(Icons.translate, color: Color(0xFF7C3AED)),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text('Tezkor Tarjima',
                      style: TextStyle(fontWeight: FontWeight.bold)),
                ),
                TextButton(
                  onPressed: () {
                    setDState(() {
                      trToUz = !trToUz;
                      natija = 'Tarjima qilinmoqda...';
                    });
                  },
                  child: Text(trToUz ? 'TR → UZ' : 'UZ → TR'),
                ),
              ],
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.grey.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(matn, style: const TextStyle(fontSize: 15)),
                ),
                const SizedBox(height: 12),
                Text(
                  natija,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF10B981),
                  ),
                ),
              ],
            ),
            actions: [
              IconButton(
                icon: const Icon(Icons.volume_up_rounded),
                onPressed: () =>
                    _ovozliOqish(natija, til: trToUz ? 'uz-UZ' : 'tr-TR'),
              ),
              IconButton(
                icon: const Icon(Icons.copy_rounded),
                onPressed: () {
                  Clipboard.setData(ClipboardData(text: natija));
                  Navigator.pop(dCtx);
                },
              ),
              TextButton(
                onPressed: () => Navigator.pop(dCtx),
                child: const Text('Yopish'),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _suzuvchiTarjimonniYoq() async {
    final status = await FlutterOverlayWindow.isPermissionGranted();
    if (!status) {
      final granted = await FlutterOverlayWindow.requestPermission();
      if (granted != true) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                  'Boshqa ilovalar ustida koʻrsatish ruxsatini yoqing!'),
            ),
          );
        }
        return;
      }
    }

    final isActive = await FlutterOverlayWindow.isActive();
    if (isActive) {
      await FlutterOverlayWindow.closeOverlay();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Suzuvchi tarjimon oʻchirildi')),
        );
      }
    } else {
      await FlutterOverlayWindow.showOverlay(
        enableDrag: true,
        overlayTitle: "Sözlük Tarjimon",
        overlayContent: "Boshqa ilovalar ustida tezkor tarjima",
        flag: OverlayFlag.focusPointer,
        visibility: NotificationVisibility.visibilityPublic,
        positionGravity: PositionGravity.auto,
        width: 64,
        height: 64,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
                'Suzuvchi TR⇄UZ tugmasi yoqildi! Endi boshqa ilovalarga oʻtishingiz mumkin.'),
          ),
        );
      }
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _qidiruvController.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _buferniTekshir();
    }
  }

  Future<void> _buferniTekshir() async {
    if (!widget.clipboardAvto) return;
    try {
      final data = await Clipboard.getData(Clipboard.kTextPlain);
      final txt = data?.text?.trim() ?? '';
      if (txt.isNotEmpty &&
          txt != _oxirgiTekshirilganBufer &&
          txt.length <= 400) {
        _oxirgiTekshirilganBufer = txt;
        if (mounted) {
          setState(() {
            _buferMatni = txt;
          });
        }
      }
    } catch (_) {}
  }

  Future<void> _ttsSozlash() async {
    await _flutterTts.setLanguage("tr-TR");
    await _flutterTts.setSpeechRate(widget.ovozTezligi);
  }

  Future<void> _ovozliOqish(String matn, {String til = "tr-TR"}) async {
    await _flutterTts.setSpeechRate(widget.ovozTezligi);
    await _flutterTts.setLanguage(til);
    await _flutterTts.speak(matn);
  }

  Future<void> _sevimlilarniYuklash() async {
    final prefs = await SharedPreferences.getInstance();
    final list = prefs.getStringList('sevimli_sozlar') ?? [];
    setState(() {
      _sevimlilar = list.toSet();
    });
  }

  Future<void> _sevimliAlmashtir(String turkchaSoz) async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      if (_sevimlilar.contains(turkchaSoz)) {
        _sevimlilar.remove(turkchaSoz);
      } else {
        _sevimlilar.add(turkchaSoz);
      }
    });
    await prefs.setStringList('sevimli_sozlar', _sevimlilar.toList());
    if (_tanlanganGuruh == '⭐ Sevimlilar') {
      await _filtrlash();
    }
  }

  String _normallashtir(String s) {
    return s
        .replaceAll('İ', 'i')
        .replaceAll('I', 'ı')
        .toLowerCase()
        .replaceAll('ʻ', "'")
        .replaceAll('’', "'")
        .replaceAll('‘', "'")
        .trim();
  }

  Future<void> _bazaniTayyorlash() async {
    var databasesPath = await getDatabasesPath();
    var path = p.join(databasesPath, "lugat_v7_20k.db");

    var exists = await databaseExists(path);
    if (!exists) {
      try {
        await Directory(p.dirname(path)).create(recursive: true);
      } catch (_) {}

      ByteData data = await rootBundle.load(p.join("assets", "lugat.db"));
      List<int> bytes =
          data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
      await File(path).writeAsBytes(bytes, flush: true);
    }

    _db = await openDatabase(path, readOnly: true);

    final countRes = await _db!.rawQuery('SELECT COUNT(*) as c FROM sozlar');
    final jami = (countRes.first['c'] as int?) ?? 0;

    if (jami > 0) {
      final now = DateTime.now();
      final daySeed = now.year * 1000 + now.month * 32 + now.day;
      final kunOffset = (daySeed % min(jami, 250)).toInt();
      final kunRes = await _db!.query('sozlar', limit: 1, offset: kunOffset);
      if (kunRes.isNotEmpty) {
        _kunSozi = kunRes.first;
      }
    }

    final guruhRes = await _db!.rawQuery(
        'SELECT DISTINCT guruh FROM sozlar WHERE guruh IS NOT NULL ORDER BY guruh');
    final guruhList = <String>['Barchasi', '⭐ Sevimlilar'];
    for (var r in guruhRes) {
      final g = r['guruh']?.toString().trim() ?? '';
      if (g.isNotEmpty && !guruhList.contains(g)) {
        guruhList.add(g);
      }
    }

    setState(() {
      _jamiSozSoni = jami;
      _guruhlar = guruhList;
      _yuklanmoqda = false;
    });
    await _filtrlash();
  }

  Future<void> _filtrlash() async {
    if (_db == null) return;
    final rawQ = _qidiruvController.text.trim();
    final q = _normallashtir(rawQ);

    if (_tanlanganGuruh == '⭐ Sevimlilar') {
      if (_sevimlilar.isEmpty) {
        setState(() {
          _filtrlanganSozlar = [];
        });
        return;
      }
      final placeholders = List.filled(_sevimlilar.length, '?').join(',');
      final args = <Object?>[..._sevimlilar];
      String sql = 'SELECT * FROM sozlar WHERE turkcha IN ($placeholders)';
      if (q.isNotEmpty) {
        sql += ' AND (tr_norm LIKE ? OR uz_norm LIKE ?)';
        args.addAll(['%$q%', '%$q%']);
      }
      sql += ' ORDER BY turkcha ASC LIMIT 120';
      final natija = await _db!.rawQuery(sql, args);
      setState(() {
        _filtrlanganSozlar = natija;
      });
      return;
    }

    String whereClause = '';
    List<Object?> args = [];

    if (_tanlanganGuruh != 'Barchasi') {
      whereClause = 'guruh = ?';
      args.add(_tanlanganGuruh);
    }

    List<Map<String, dynamic>> natija;
    if (q.isEmpty) {
      natija = await _db!.query(
        'sozlar',
        where: whereClause.isEmpty ? null : whereClause,
        whereArgs: args.isEmpty ? null : args,
        limit: 120,
      );
    } else {
      final guruhFilter =
          _tanlanganGuruh != 'Barchasi' ? 'AND guruh = ?' : '';
      final sql = '''
        SELECT *,
          CASE
            WHEN tr_norm = ? OR uz_norm = ? THEN 0
            WHEN tr_norm LIKE ? OR uz_norm LIKE ? THEN 1
            ELSE 2
          END AS tartib
        FROM sozlar
        WHERE (tr_norm LIKE ? OR uz_norm LIKE ?)
        $guruhFilter
        ORDER BY tartib ASC, LENGTH(turkcha) ASC, turkcha ASC
        LIMIT 120
      ''';
      final queryArgs = <Object?>[
        q,
        q,
        '$q%',
        '$q%',
        '%$q%',
        '%$q%',
        if (_tanlanganGuruh != 'Barchasi') _tanlanganGuruh,
      ];
      natija = await _db!.rawQuery(sql, queryArgs);
    }

    setState(() {
      _filtrlanganSozlar = natija;
    });
  }

  Future<List<Map<String, dynamic>>> _oxshashSozlarniTop(
      Map<String, dynamic> joriySoz) async {
    if (_db == null) return [];
    final joriyId = joriySoz['id'];
    final joriyTr = _normallashtir(joriySoz['turkcha']?.toString() ?? '');
    final joriyGuruh = joriySoz['guruh']?.toString() ?? '';
    final boshHarf = joriyTr.length >= 2 ? joriyTr.substring(0, 2) : joriyTr;

    final res = await _db!.rawQuery('''
      SELECT * FROM sozlar
      WHERE id != ? AND (tr_norm LIKE ? OR guruh = ?)
      ORDER BY CASE WHEN tr_norm LIKE ? THEN 0 ELSE 1 END, turkcha ASC
      LIMIT 6
    ''', [joriyId, '$boshHarf%', joriyGuruh, '$boshHarf%']);
    return res;
  }

  List<Map<String, String>> _felniDinamikTusla(String turkchaSoz) {
    final toza = turkchaSoz.split('/').first.trim().toLowerCase();
    if (!toza.endsWith('mak') && !toza.endsWith('mek')) {
      return [];
    }
    final stem = toza.substring(0, toza.length - 3);
    if (stem.isEmpty) return [];

    String lastVowel(String s) {
      const unlilar = 'aeıioöuü';
      for (int i = s.length - 1; i >= 0; i--) {
        if (unlilar.contains(s[i])) return s[i];
      }
      return 'a';
    }

    bool endsWithVowel(String s) =>
        s.isNotEmpty && 'aeıioöuü'.contains(s[s.length - 1]);
    bool endsWithVoiceless(String s) =>
        s.isNotEmpty && 'fstkçşhp'.contains(s[s.length - 1]);

    String fourWay(String v) {
      if ('aı'.contains(v)) return 'ı';
      if ('ei'.contains(v)) return 'i';
      if ('ou'.contains(v)) return 'u';
      return 'ü';
    }

    String twoWay(String v) => 'aıou'.contains(v) ? 'a' : 'e';

    final lv = lastVowel(stem);
    final fw = fourWay(lv);
    final tw = twoWay(lv);

    String softStem = stem;
    if (stem == 'git' || stem == 'et' || stem == 'tat' || stem.endsWith('et')) {
      softStem = '${stem.substring(0, stem.length - 1)}d';
    }

    String presBase;
    if (endsWithVowel(stem)) {
      final sub = stem.substring(0, stem.length - 1);
      final v2 = lastVowel(sub.isEmpty ? stem : sub);
      presBase = '$sub${fourWay(v2)}yor';
    } else {
      presBase = '$softStem${fw}yor';
    }

    final pastCons = endsWithVoiceless(stem) ? 't' : 'd';
    final pastBase = '$stem$pastCons$fw';
    final misBase = '${stem}m${fw}ş';
    final yBuf = endsWithVowel(stem) ? 'y' : '';
    final futStem = yBuf.isEmpty ? softStem : stem;
    final futAcak = tw == 'a' ? 'acak' : 'ecek';
    final futAcag = tw == 'a' ? 'acağ' : 'eceğ';
    final futV = tw == 'a' ? 'ı' : 'i';
    final negPres = '${stem}m${fw}yor';
    final negPast = '${stem}m${tw}d$futV';
    final negFut = '${stem}m${tw}y$futAcak';
    final meli = tw == 'a' ? 'malı' : 'meli';

    String cap(String s) =>
        s.isEmpty ? s : '${s[0].toUpperCase()}${s.substring(1)}';

    return [
      {
        'zamon': 'Hozirgi zamon (Şimdiki zaman)',
        'shakllar': 'Ben ${cap(presBase)}um • Sen ${cap(presBase)}sun • O ${cap(presBase)}\nBiz ${cap(presBase)}uz • Siz ${cap(presBase)}sunuz • Onlar ${cap(presBase)}lar'
      },
      {
        'zamon': 'Aniq oʻtgan zamon (Belirli geçmiş)',
        'shakllar': 'Ben ${cap(pastBase)}m • Sen ${cap(pastBase)}n • O ${cap(pastBase)}\nBiz ${cap(pastBase)}k • Siz ${cap(pastBase)}n${fw}z • Onlar ${cap(pastBase)}l${tw}r'
      },
      {
        'zamon': 'Kelasi zamon (Gelecek zaman)',
        'shakllar': 'Ben ${cap(futStem)}$yBuf$futAcag${futV}m • Sen ${cap(futStem)}$yBuf${futAcak}s${futV}n • O ${cap(futStem)}$yBuf$futAcak\nBiz ${cap(futStem)}$yBuf$futAcag${futV}z • Siz ${cap(futStem)}$yBuf${futAcak}s${futV}n${futV}z • Onlar ${cap(futStem)}$yBuf${futAcak}l${tw}r'
      },
      {
        'zamon': 'Eshitilgan oʻtgan zamon (-miş)',
        'shakllar': 'Ben ${cap(misBase)}${fw}m • Sen ${cap(misBase)}s${fw}n • O ${cap(misBase)} • Onlar ${cap(misBase)}l${tw}r'
      },
      {
        'zamon': 'Boʻlishsiz / Inkor (Olumsuz)',
        'shakllar': 'Hozirgi: ${cap(negPres)} • Oʻtgan: ${cap(negPast)} • Kelasi: ${cap(negFut)}'
      },
      {
        'zamon': 'Zarurat va Buyruq mayli',
        'shakllar': 'Buyruq: ${cap(stem)}! • Zarurat: ${cap(stem)}$meli (kerak) • Istak: ${cap(futStem)}$yBuf${tw == "a" ? "alım" : "elim"}'
      },
    ];
  }

  void _sozlamalarOynasi() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (context, setModalState) {
          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.tune_rounded,
                          color: Color(0xFF7C3AED), size: 24),
                      const SizedBox(width: 8),
                      const Text(
                        'Ilova sozlamalari',
                        style: TextStyle(
                            fontSize: 19, fontWeight: FontWeight.bold),
                      ),
                      const Spacer(),
                      IconButton(
                        onPressed: () => Navigator.pop(ctx),
                        icon: const Icon(Icons.close),
                      ),
                    ],
                  ),
                  const Divider(),
                  const SizedBox(height: 6),
                  const Text('Matn oʻlchami (Text Size):',
                      style: TextStyle(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      _sozlamaChip(
                        label: 'Kichik',
                        tanlangan: widget.shriftMasshtabi == 0.9,
                        onTap: () {
                          widget.onShriftOzgardi(0.9);
                          setModalState(() {});
                        },
                      ),
                      const SizedBox(width: 8),
                      _sozlamaChip(
                        label: 'Oʻrtacha',
                        tanlangan: widget.shriftMasshtabi == 1.0,
                        onTap: () {
                          widget.onShriftOzgardi(1.0);
                          setModalState(() {});
                        },
                      ),
                      const SizedBox(width: 8),
                      _sozlamaChip(
                        label: 'Katta',
                        tanlangan: widget.shriftMasshtabi == 1.2,
                        onTap: () {
                          widget.onShriftOzgardi(1.2);
                          setModalState(() {});
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  const Text('Ovozli oʻqish tezligi (Audio Playback Speed):',
                      style: TextStyle(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      _sozlamaChip(
                        label: 'Sekin (0.7x)',
                        tanlangan: widget.ovozTezligi == 0.32,
                        onTap: () {
                          widget.onTezlikOzgardi(0.32);
                          setModalState(() {});
                        },
                      ),
                      const SizedBox(width: 8),
                      _sozlamaChip(
                        label: 'Normal (1.0x)',
                        tanlangan: widget.ovozTezligi == 0.48,
                        onTap: () {
                          widget.onTezlikOzgardi(0.48);
                          setModalState(() {});
                        },
                      ),
                      const SizedBox(width: 8),
                      _sozlamaChip(
                        label: 'Tez (1.3x)',
                        tanlangan: widget.ovozTezligi == 0.68,
                        onTap: () {
                          widget.onTezlikOzgardi(0.68);
                          setModalState(() {});
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Nusxalangan matnni aniqlash (Clipboard)',
                        style: TextStyle(fontWeight: FontWeight.w600)),
                    subtitle: const Text(
                        'Boshqa ilovadan Copy qilingan matnni darhol taklif qiladi'),
                    value: widget.clipboardAvto,
                    onChanged: (v) {
                      widget.onClipboardOzgardi(v);
                      setModalState(() {});
                    },
                  ),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const CircleAvatar(
                      backgroundColor: Color(0xFF7C3AED),
                      child: Icon(Icons.picture_in_picture_alt_rounded,
                          color: Colors.white),
                    ),
                    title: const Text('Suzuvchi tarjimon (Floating Bubble)',
                        style: TextStyle(fontWeight: FontWeight.bold)),
                    subtitle: const Text(
                        'Boshqa ilovalar ustida TR⇄UZ tugmasini yoqish/oʻchirish'),
                    trailing: FilledButton(
                      onPressed: () {
                        Navigator.pop(ctx);
                        _suzuvchiTarjimonniYoq();
                      },
                      child: const Text('Yoqish'),
                    ),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Dialog rejimida avtomatik talaffuz',
                        style: TextStyle(fontWeight: FontWeight.w600)),
                    subtitle: const Text(
                        'Suhbatda tarjima tayyor boʻlganda ovoz chiqarib oʻqiydi'),
                    value: widget.dialogAvtoOvoz,
                    onChanged: (v) {
                      widget.onDialogOvozOzgardi(v);
                      setModalState(() {});
                    },
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _sozlamaChip({
    required String label,
    required bool tanlangan,
    required VoidCallback onTap,
  }) {
    return Expanded(
      child: ChoiceChip(
        label: Center(child: Text(label)),
        selected: tanlangan,
        onSelected: (_) => onTap(),
        selectedColor: const Color(0xFF7C3AED),
        labelStyle: TextStyle(
          color: tanlangan ? Colors.white : null,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  Widget _ajratilganMatn(String matn, String qidiruv, TextStyle asosiyStyle,
      Color highlightBg, Color highlightText) {
    if (qidiruv.trim().isEmpty) {
      return Text(matn, style: asosiyStyle);
    }
    final normMatn = _normallashtir(matn);
    final normQidiruv = _normallashtir(qidiruv);
    final index = normMatn.indexOf(normQidiruv);

    if (index < 0 || index + normQidiruv.length > matn.length) {
      return Text(matn, style: asosiyStyle);
    }

    return RichText(
      text: TextSpan(
        style: asosiyStyle,
        children: [
          TextSpan(text: matn.substring(0, index)),
          TextSpan(
            text: matn.substring(index, index + normQidiruv.length),
            style: asosiyStyle.copyWith(
              backgroundColor: highlightBg,
              color: highlightText,
              fontWeight: FontWeight.w900,
            ),
          ),
          TextSpan(text: matn.substring(index + normQidiruv.length)),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = widget.tungiRejim;
    final headerGradient = isDark
        ? [const Color(0xFF1E293B), const Color(0xFF0F172A)]
        : [const Color(0xFF991B1B), const Color(0xFFDC2626)];

    return Scaffold(
      body: Column(
        children: [
          // Clipboard Search tezkor banneri (agar nusxalangan matn aniqlansa)
          if (_buferMatni != null && _buferMatni!.isNotEmpty)
            Material(
              color: const Color(0xFF4C1D95),
              child: SafeArea(
                bottom: false,
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                  child: Row(
                    children: [
                      const Icon(Icons.content_paste_go_rounded,
                          color: Colors.amberAccent, size: 20),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Nusxalangan: "${_buferMatni!}"',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              color: Colors.white, fontSize: 13),
                        ),
                      ),
                      TextButton(
                        onPressed: () {
                          setState(() {
                            _tanlanganTab = 1;
                          });
                        },
                        style: TextButton.styleFrom(
                          backgroundColor: Colors.amberAccent,
                          foregroundColor: Colors.black,
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 2),
                        ),
                        child: const Text('Tarjima',
                            style: TextStyle(fontWeight: FontWeight.bold)),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close,
                            color: Colors.white70, size: 18),
                        onPressed: () {
                          setState(() {
                            _buferMatni = null;
                          });
                        },
                      ),
                    ],
                  ),
                ),
              ),
            ),

          if (_tanlanganTab != 1 && _tanlanganTab != 2)
            Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: headerGradient,
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: const BorderRadius.only(
                  bottomLeft: Radius.circular(26),
                  bottomRight: Radius.circular(26),
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.16),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: SafeArea(
                top: _buferMatni == null,
                bottom: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 5),
                            decoration: BoxDecoration(
                              color: Colors.white.withOpacity(0.18),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Row(
                              children: [
                                Icon(Icons.menu_book_rounded,
                                    color: Colors.amberAccent, size: 18),
                                SizedBox(width: 6),
                                Text(
                                  'Sözlük • TR ⇄ UZ',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 15,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const Spacer(),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: Colors.black.withOpacity(0.22),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              '$_jamiSozSoni ta soʻz',
                              style: const TextStyle(
                                color: Colors.amberAccent,
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          const SizedBox(width: 4),
                          IconButton(
                            onPressed: _suzuvchiTarjimonniYoq,
                            icon: const Icon(Icons.picture_in_picture_alt_rounded,
                                color: Colors.amberAccent, size: 20),
                            tooltip: 'Suzuvchi tarjimon (Boshqa ilovalar ustida)',
                          ),
                          IconButton(
                            onPressed: _sozlamalarOynasi,
                            icon: const Icon(Icons.tune_rounded,
                                color: Colors.white, size: 20),
                            tooltip: 'Sozlamalar',
                          ),
                          IconButton(
                            onPressed: widget.onRejimAlmashtir,
                            icon: Icon(
                              isDark
                                  ? Icons.light_mode_rounded
                                  : Icons.dark_mode_rounded,
                              color: Colors.white,
                              size: 20,
                            ),
                            tooltip: isDark ? 'Kunduzgi fon' : 'Tungi fon',
                          ),
                        ],
                      ),
                      if (_tanlanganTab == 0) ...[
                        const SizedBox(height: 12),
                        SizedBox(
                          height: 46,
                          child: TextField(
                            controller: _qidiruvController,
                            onChanged: (_) => _filtrlash(),
                            textInputAction: TextInputAction.search,
                            style: TextStyle(
                              color: isDark
                                  ? Colors.white
                                  : const Color(0xFF1E293B),
                              fontWeight: FontWeight.w600,
                            ),
                            decoration: InputDecoration(
                              hintText: 'Turkcha yoki oʻzbekcha soʻz yozing...',
                              hintStyle: TextStyle(
                                fontSize: 14,
                                color: isDark
                                    ? Colors.grey.shade400
                                    : Colors.grey.shade600,
                              ),
                              prefixIcon: Icon(
                                Icons.search_rounded,
                                color: isDark
                                    ? Colors.amberAccent
                                    : const Color(0xFFB71C1C),
                              ),
                              suffixIcon: _qidiruvController.text.isNotEmpty
                                  ? IconButton(
                                      icon: const Icon(Icons.close_rounded,
                                          size: 20),
                                      onPressed: () {
                                        _qidiruvController.clear();
                                        _filtrlash();
                                      },
                                    )
                                  : null,
                              filled: true,
                              fillColor: isDark
                                  ? const Color(0xFF1E293B)
                                  : const Color(0xFFFFFDF9),
                              contentPadding:
                                  const EdgeInsets.symmetric(vertical: 0),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(16),
                                borderSide: BorderSide.none,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),

          Expanded(
            child: _yuklanmoqda
                ? const Center(child: CircularProgressIndicator())
                : _tanlanganTab == 0
                    ? _lugatBolimi(context)
                    : _tanlanganTab == 1
                        ? OnlaynTarjimonBolimi(
                            db: _db,
                            tungiRejim: isDark,
                            shriftMasshtabi: widget.shriftMasshtabi,
                            boshlangichBufer: _buferMatni,
                            onBuferIshlatildi: () {
                              setState(() => _buferMatni = null);
                            },
                            onRejimAlmashtir: widget.onRejimAlmashtir,
                            onSozlamalarOch: _sozlamalarOynasi,
                            onOvozliOqish: _ovozliOqish,
                          )
                        : _tanlanganTab == 2
                            ? DialogSuhbatBolimi(
                                tungiRejim: isDark,
                                shriftMasshtabi: widget.shriftMasshtabi,
                                avtoOvoz: widget.dialogAvtoOvoz,
                                onSozlamalarOch: _sozlamalarOynasi,
                                onOvozliOqish: _ovozliOqish,
                              )
                            : FlashcardsBolimi(
                                sozlar: _filtrlanganSozlar,
                                guruhlar: _guruhlar,
                                tanlanganGuruh: _tanlanganGuruh,
                                tungiRejim: isDark,
                                onGuruhTanlandi: (yangiGuruh) {
                                  _tanlanganGuruh = yangiGuruh;
                                  _filtrlash();
                                },
                                onOvozliOqish: (matn) => _ovozliOqish(matn),
                              ),
          ),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tanlanganTab,
        onDestinationSelected: (index) {
          setState(() {
            _tanlanganTab = index;
          });
        },
        backgroundColor:
            isDark ? const Color(0xFF1E293B) : const Color(0xFFFFFDF9),
        indicatorColor: isDark
            ? const Color(0xFFEF5350).withOpacity(0.25)
            : const Color(0xFFFFCDD2),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.menu_book_outlined),
            selectedIcon: Icon(Icons.menu_book, color: Color(0xFFB71C1C)),
            label: 'Lugʻat',
          ),
          NavigationDestination(
            icon: Icon(Icons.translate_outlined),
            selectedIcon: Icon(Icons.translate, color: Color(0xFF7C3AED)),
            label: 'Tarjimon',
          ),
          NavigationDestination(
            icon: Icon(Icons.record_voice_over_outlined),
            selectedIcon:
                Icon(Icons.record_voice_over, color: Color(0xFF0284C7)),
            label: 'Dialog',
          ),
          NavigationDestination(
            icon: Icon(Icons.style_outlined),
            selectedIcon: Icon(Icons.style, color: Color(0xFF00695C)),
            label: 'Yodlash',
          ),
        ],
      ),
    );
  }

  Widget _lugatBolimi(BuildContext context) {
    final isDark = widget.tungiRejim;
    final scale = widget.shriftMasshtabi;
    final qidiruvMatni = _qidiruvController.text;
    final normQidiruv = _normallashtir(qidiruvMatni);

    final trColor =
        isDark ? const Color(0xFFFFB74D) : const Color(0xFF991B1B);
    final uzColor =
        isDark ? const Color(0xFF4DD0E1) : const Color(0xFF00695C);
    final cardBg = isDark ? const Color(0xFF1E293B) : const Color(0xFFFFFDF9);

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 4),
          child: SizedBox(
            height: 38,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: _guruhlar.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (context, index) {
                final guruh = _guruhlar[index];
                final tanlangan = guruh == _tanlanganGuruh;
                return ChoiceChip(
                  label: Text(guruh),
                  selected: tanlangan,
                  onSelected: (_) {
                    _tanlanganGuruh = guruh;
                    _filtrlash();
                  },
                  selectedColor: isDark
                      ? const Color(0xFF00897B)
                      : const Color(0xFF00695C),
                  labelStyle: TextStyle(
                    color: tanlangan
                        ? Colors.white
                        : (isDark
                            ? Colors.grey.shade200
                            : const Color(0xFF334155)),
                    fontWeight:
                        tanlangan ? FontWeight.bold : FontWeight.w500,
                  ),
                  backgroundColor: isDark
                      ? const Color(0xFF1E293B)
                      : const Color(0xFFE8E2D5),
                  side: BorderSide.none,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                  ),
                );
              },
            ),
          ),
        ),

        // Sevimlilar ichida «YODLASH (LEARN)» tugmasi (videodagi kabi)
        if (_tanlanganGuruh == '⭐ Sevimlilar' &&
            _filtrlanganSozlar.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 6, 14, 4),
            child: SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: () {
                  setState(() {
                    _tanlanganTab = 3; // Yodlash / Flashcards bo'limiga o'tish
                  });
                },
                icon: const Icon(Icons.school_rounded),
                label: Text(
                    'SAQLANGAN ${_filtrlanganSozlar.length} TA SOʻZNI YODLASH (LEARN)'),
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF00695C),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
              ),
            ),
          ),

        // Kun so'zi banneri
        if (qidiruvMatni.isEmpty &&
            _tanlanganGuruh == 'Barchasi' &&
            _kunSozi != null)
          GestureDetector(
            onTap: () => _sozTafsilotlariSahifasi(context, _kunSozi!),
            child: Container(
              margin: const EdgeInsets.fromLTRB(14, 4, 14, 4),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: isDark
                      ? [const Color(0xFF312E81), const Color(0xFF1E1B4B)]
                      : [const Color(0xFFFEF3C7), const Color(0xFFFDE68A)],
                ),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: const Color(0xFFD97706).withOpacity(0.5),
                ),
              ),
              child: Row(
                children: [
                  const Icon(Icons.auto_awesome,
                      color: Color(0xFFD97706), size: 22),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'KUN SOʻZI • ${_kunSozi!['turkcha']}',
                          style: TextStyle(
                            fontSize: 12 * scale,
                            fontWeight: FontWeight.w800,
                            color: isDark
                                ? Colors.amberAccent
                                : const Color(0xFF92400E),
                          ),
                        ),
                        Text(
                          _kunSozi!['ozbekcha']?.toString() ?? '',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13.5 * scale,
                            fontWeight: FontWeight.w600,
                            color: isDark
                                ? Colors.white
                                : const Color(0xFF1E293B),
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.volume_up_rounded, size: 20),
                    onPressed: () =>
                        _ovozliOqish(_kunSozi!['turkcha']?.toString() ?? ''),
                  ),
                ],
              ),
            ),
          ),

        Expanded(
          child: _filtrlanganSozlar.isEmpty
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        _tanlanganGuruh == '⭐ Sevimlilar'
                            ? Icons.star_border_rounded
                            : Icons.search_off_rounded,
                        size: 48,
                        color: Colors.grey.shade500,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        _tanlanganGuruh == '⭐ Sevimlilar'
                            ? 'Hali sevimli soʻzlar saqlanmagan.\nSoʻz yonidagi yulduzchani bosing!'
                            : 'Bu soʻz topilmadi',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                            color: Colors.grey.shade600, fontSize: 15),
                      ),
                      if (qidiruvMatni.trim().contains(' ')) ...[
                        const SizedBox(height: 12),
                        FilledButton.icon(
                          onPressed: () {
                            setState(() {
                              _tanlanganTab = 1;
                            });
                          },
                          icon: const Icon(Icons.translate),
                          label: const Text(
                              'Butun gapni Tarjimonda tarjima qilish'),
                          style: FilledButton.styleFrom(
                            backgroundColor: const Color(0xFF7C3AED),
                          ),
                        ),
                      ],
                    ],
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.fromLTRB(14, 6, 14, 16),
                  itemCount: _filtrlanganSozlar.length,
                  itemBuilder: (context, index) {
                    final item = _filtrlanganSozlar[index];
                    final tr = item['turkcha']?.toString() ?? '';
                    final uz = item['ozbekcha']?.toString() ?? '';
                    final turkum = item['turkum']?.toString() ?? '';
                    final kopManoli = uz.contains('/');
                    final isFav = _sevimlilar.contains(tr);
                    final toliqMos = normQidiruv.isNotEmpty &&
                        (_normallashtir(tr) == normQidiruv ||
                            _normallashtir(uz) == normQidiruv);

                    final stripeColor = kopManoli
                        ? const Color(0xFFD97706)
                        : (turkum.contains("Fe'l")
                            ? const Color(0xFF7C3AED)
                            : const Color(0xFF00695C));

                    return Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      decoration: BoxDecoration(
                        color: toliqMos
                            ? (isDark
                                ? const Color(0xFF283548)
                                : const Color(0xFFFFF8E7))
                            : cardBg,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: toliqMos
                              ? const Color(0xFFD97706)
                              : (isDark
                                  ? Colors.white.withOpacity(0.08)
                                  : const Color(0xFFE2DBD0)),
                          width: toliqMos ? 1.6 : 1,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color:
                                Colors.black.withOpacity(isDark ? 0.2 : 0.04),
                            blurRadius: 8,
                            offset: const Offset(0, 3),
                          ),
                        ],
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(18),
                        child: IntrinsicHeight(
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Container(width: 5, color: stripeColor),
                              Expanded(
                                child: ListTile(
                                  contentPadding: const EdgeInsets.fromLTRB(
                                      14, 6, 6, 6),
                                  title: Row(
                                    children: [
                                      Expanded(
                                        child: _ajratilganMatn(
                                          tr,
                                          qidiruvMatni,
                                          TextStyle(
                                            fontWeight: FontWeight.w800,
                                            fontSize: 19 * scale,
                                            color: trColor,
                                          ),
                                          const Color(0xFFFDE68A),
                                          const Color(0xFF7C2D12),
                                        ),
                                      ),
                                      if (toliqMos)
                                        Container(
                                          margin:
                                              const EdgeInsets.only(left: 6),
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 8, vertical: 2),
                                          decoration: BoxDecoration(
                                            color: const Color(0xFFD97706),
                                            borderRadius:
                                                BorderRadius.circular(8),
                                          ),
                                          child: const Text(
                                            'Aniq mos',
                                            style: TextStyle(
                                              color: Colors.white,
                                              fontSize: 11,
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                  subtitle: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      const SizedBox(height: 5),
                                      _ajratilganMatn(
                                        uz,
                                        qidiruvMatni,
                                        TextStyle(
                                          fontSize: 15.5 * scale,
                                          fontWeight: FontWeight.w600,
                                          color: uzColor,
                                        ),
                                        const Color(0xFFA7F3D0),
                                        const Color(0xFF064E3B),
                                      ),
                                      const SizedBox(height: 8),
                                      Wrap(
                                        spacing: 6,
                                        runSpacing: 4,
                                        children: [
                                          if (kopManoli)
                                            Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                      horizontal: 8,
                                                      vertical: 3),
                                              decoration: BoxDecoration(
                                                color: isDark
                                                    ? const Color(0xFF78350F)
                                                    : const Color(0xFFFEF3C7),
                                                borderRadius:
                                                    BorderRadius.circular(7),
                                              ),
                                              child: Text(
                                                '${uz.split('/').length} xil maʼno',
                                                style: TextStyle(
                                                  fontSize: 11,
                                                  color: isDark
                                                      ? const Color(0xFFFDE68A)
                                                      : const Color(0xFF92400E),
                                                  fontWeight: FontWeight.w700,
                                                ),
                                              ),
                                            ),
                                          if (item['guruh'] != null)
                                            Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                      horizontal: 8,
                                                      vertical: 3),
                                              decoration: BoxDecoration(
                                                color: isDark
                                                    ? const Color(0xFF7F1D1D)
                                                    : const Color(0xFFFEE2E2),
                                                borderRadius:
                                                    BorderRadius.circular(7),
                                              ),
                                              child: Text(
                                                item['guruh'],
                                                style: TextStyle(
                                                  fontSize: 11,
                                                  color: isDark
                                                      ? const Color(0xFFFECACA)
                                                      : const Color(0xFF991B1B),
                                                  fontWeight: FontWeight.w600,
                                                ),
                                              ),
                                            ),
                                          if (turkum.isNotEmpty)
                                            Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                      horizontal: 8,
                                                      vertical: 3),
                                              decoration: BoxDecoration(
                                                color: isDark
                                                    ? const Color(0xFF1E3A8A)
                                                    : const Color(0xFFDBEAFE),
                                                borderRadius:
                                                    BorderRadius.circular(7),
                                              ),
                                              child: Text(
                                                turkum,
                                                style: TextStyle(
                                                  fontSize: 11,
                                                  color: isDark
                                                      ? const Color(0xFFBFDBFE)
                                                      : const Color(0xFF1E40AF),
                                                  fontWeight: FontWeight.w600,
                                                ),
                                              ),
                                            ),
                                        ],
                                      ),
                                    ],
                                  ),
                                  trailing: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      IconButton(
                                        icon: Icon(
                                          isFav
                                              ? Icons.star_rounded
                                              : Icons.star_outline_rounded,
                                          color: isFav
                                              ? const Color(0xFFF59E0B)
                                              : Colors.grey,
                                        ),
                                        onPressed: () => _sevimliAlmashtir(tr),
                                        tooltip: 'Sevimlilarga saqlash',
                                      ),
                                      IconButton.filledTonal(
                                        icon: Icon(
                                          Icons.volume_up_rounded,
                                          color: isDark
                                              ? const Color(0xFFFFB74D)
                                              : const Color(0xFFB71C1C),
                                        ),
                                        style: IconButton.styleFrom(
                                          backgroundColor: isDark
                                              ? Colors.white.withOpacity(0.1)
                                              : const Color(0xFFFEE2E2),
                                        ),
                                        onPressed: () => _ovozliOqish(tr),
                                      ),
                                    ],
                                  ),
                                  onTap: () =>
                                      _sozTafsilotlariSahifasi(context, item),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Future<void> _sozTafsilotlariSahifasi(
      BuildContext context, Map<String, dynamic> item) async {
    final oxshashSozlar = await _oxshashSozlarniTop(item);
    if (!context.mounted) return;

    final isDark = widget.tungiRejim;
    final scale = widget.shriftMasshtabi;
    final turkcha = item['turkcha']?.toString() ?? '';
    final ozbekcha = item['ozbekcha']?.toString() ?? '';
    final manolarRoyxati = ozbekcha
        .split('/')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();
    final turkum = item['turkum']?.toString() ?? 'Koʻrsatilmagan';
    final zamon = item['zamon']?.toString() ?? '';
    final guruh = item['guruh']?.toString() ?? '';
    final misolTr = item['misol_tr']?.toString() ?? '';
    final misolUz = item['misol_uz']?.toString() ?? '';
    final tuslanishlar = _felniDinamikTusla(turkcha);

    final bgScaffold =
        isDark ? const Color(0xFF0F172A) : const Color(0xFFF3EFE6);
    final cardSurface =
        isDark ? const Color(0xFF1E293B) : const Color(0xFFFFFDF9);
    final trColor =
        isDark ? const Color(0xFFFFB74D) : const Color(0xFF991B1B);
    final uzColor =
        isDark ? const Color(0xFF4DD0E1) : const Color(0xFF00695C);

    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (ctx) => StatefulBuilder(
          builder: (context, setModalState) {
            final isFav = _sevimlilar.contains(turkcha);
            return Scaffold(
              backgroundColor: bgScaffold,
              appBar: AppBar(
                title: const Text(
                  'Soʻz tahlili',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                backgroundColor: isDark
                    ? const Color(0xFF1E293B)
                    : const Color(0xFF991B1B),
                foregroundColor: Colors.white,
                elevation: 0,
                actions: [
                  IconButton(
                    onPressed: () async {
                      await _sevimliAlmashtir(turkcha);
                      setModalState(() {});
                    },
                    icon: Icon(
                      isFav ? Icons.star_rounded : Icons.star_outline_rounded,
                      color: isFav ? Colors.amberAccent : Colors.white,
                    ),
                    tooltip: 'Sevimlilarga saqlash',
                  ),
                ],
              ),
              body: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: cardSurface,
                        borderRadius: BorderRadius.circular(22),
                        border: Border.all(
                          color: isDark
                              ? Colors.white.withOpacity(0.1)
                              : const Color(0xFFE2DBD0),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  turkcha,
                                  style: TextStyle(
                                    fontSize: 30 * scale,
                                    fontWeight: FontWeight.w900,
                                    color: trColor,
                                  ),
                                ),
                              ),
                              IconButton.filled(
                                onPressed: () => _ovozliOqish(turkcha),
                                icon: const Icon(Icons.volume_up_rounded,
                                    size: 26),
                                style: IconButton.styleFrom(
                                  backgroundColor: const Color(0xFFB71C1C),
                                  foregroundColor: Colors.white,
                                  padding: const EdgeInsets.all(12),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Text(
                            manolarRoyxati.length > 1
                                ? 'Barcha maʼnolari (${manolarRoyxati.length} xil):'
                                : 'Oʻzbekcha maʼnosi:',
                            style: TextStyle(
                              fontSize: 13 * scale,
                              color: Colors.grey.shade500,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            ozbekcha,
                            style: TextStyle(
                              fontSize: 20 * scale,
                              fontWeight: FontWeight.bold,
                              color: uzColor,
                            ),
                          ),
                          if (manolarRoyxati.length > 1) ...[
                            const SizedBox(height: 12),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children:
                                  List.generate(manolarRoyxati.length, (i) {
                                return Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 12, vertical: 6),
                                  decoration: BoxDecoration(
                                    color: isDark
                                        ? const Color(0xFF064E3B)
                                        : const Color(0xFFE0F2F1),
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(
                                        color: const Color(0xFF00897B)),
                                  ),
                                  child: Text(
                                    '${i + 1}. ${manolarRoyxati[i]}',
                                    style: TextStyle(
                                      fontSize: 14 * scale,
                                      fontWeight: FontWeight.w700,
                                      color: isDark
                                          ? const Color(0xFFA7F3D0)
                                          : const Color(0xFF004D40),
                                    ),
                                  ),
                                );
                              }),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        color: cardSurface,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: isDark
                              ? Colors.white.withOpacity(0.1)
                              : const Color(0xFFE2DBD0),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(Icons.account_tree_outlined,
                                  color: isDark
                                      ? const Color(0xFF60A5FA)
                                      : const Color(0xFF1D4ED8),
                                  size: 20),
                              const SizedBox(width: 8),
                              const Text(
                                'Grammatik tahlil',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                          const Divider(height: 22),
                          _grammatikaQatori('Soʻz turkumi:', turkum, isDark),
                          if (zamon.isNotEmpty) ...[
                            const SizedBox(height: 10),
                            _grammatikaQatori('Zamon / Shakl:', zamon, isDark),
                          ],
                          if (guruh.isNotEmpty) ...[
                            const SizedBox(height: 10),
                            _grammatikaQatori('Mavzu guruhi:', guruh, isDark),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    if (misolTr.isNotEmpty)
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(18),
                        decoration: BoxDecoration(
                          color: cardSurface,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: isDark
                                ? Colors.white.withOpacity(0.1)
                                : const Color(0xFFE2DBD0),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                const Row(
                                  children: [
                                    Icon(Icons.format_quote_rounded,
                                        color: Color(0xFFD97706), size: 22),
                                    SizedBox(width: 6),
                                    Text(
                                      'Gap tarkibida qoʻllanilishi',
                                      style: TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ],
                                ),
                                IconButton.filledTonal(
                                  onPressed: () => _ovozliOqish(misolTr),
                                  icon: const Icon(Icons.volume_up_rounded,
                                      size: 20, color: Color(0xFFB71C1C)),
                                  tooltip: 'Gapni tinglash',
                                ),
                              ],
                            ),
                            const Divider(height: 20),
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: isDark
                                    ? const Color(0xFF0F172A)
                                    : const Color(0xFFF8F5EE),
                                borderRadius: BorderRadius.circular(14),
                                border: const Border(
                                  left: BorderSide(
                                      color: Color(0xFFD97706), width: 4),
                                ),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    misolTr,
                                    style: TextStyle(
                                      fontSize: 17 * scale,
                                      fontWeight: FontWeight.w700,
                                      color: trColor,
                                    ),
                                  ),
                                  if (misolUz.isNotEmpty) ...[
                                    const SizedBox(height: 6),
                                    Text(
                                      misolUz,
                                      style: TextStyle(
                                        fontSize: 15 * scale,
                                        color: uzColor,
                                        fontStyle: FontStyle.italic,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    if (tuslanishlar.isNotEmpty) ...[
                      const SizedBox(height: 14),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(18),
                        decoration: BoxDecoration(
                          color: cardSurface,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: isDark
                                ? Colors.white.withOpacity(0.1)
                                : const Color(0xFFE2DBD0),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Row(
                              children: [
                                Icon(Icons.table_chart_outlined,
                                    color: Color(0xFF7C3AED), size: 20),
                                SizedBox(width: 8),
                                Text(
                                  'Feʼlning zamonlarda tuslanishi',
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            ),
                            const Divider(height: 20),
                            ...tuslanishlar.map((t) => Padding(
                                  padding: const EdgeInsets.only(bottom: 12),
                                  child: Container(
                                    width: double.infinity,
                                    padding: const EdgeInsets.all(12),
                                    decoration: BoxDecoration(
                                      color: isDark
                                          ? const Color(0xFF0F172A)
                                          : const Color(0xFFF5F3FF),
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          t['zamon'] ?? '',
                                          style: TextStyle(
                                            fontWeight: FontWeight.bold,
                                            fontSize: 13,
                                            color: isDark
                                                ? const Color(0xFFC4B5FD)
                                                : const Color(0xFF5B21B6),
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          t['shakllar'] ?? '',
                                          style: const TextStyle(
                                            fontSize: 14,
                                            height: 1.45,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                )),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 22),
                    if (oxshashSozlar.isNotEmpty) ...[
                      const Row(
                        children: [
                          Icon(Icons.auto_awesome,
                              color: Color(0xFFD97706), size: 20),
                          SizedBox(width: 8),
                          Text(
                            'Shunga oʻxshash soʻzlar',
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      ...oxshashSozlar.map((oxshash) {
                        return Card(
                          elevation: 0,
                          color: cardSurface,
                          margin: const EdgeInsets.only(bottom: 8),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                            side: BorderSide(
                              color: isDark
                                  ? Colors.white.withOpacity(0.1)
                                  : const Color(0xFFE2DBD0),
                            ),
                          ),
                          child: ListTile(
                            title: Text(
                              oxshash['turkcha'] ?? '',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 16,
                                color: trColor,
                              ),
                            ),
                            subtitle: Text(
                              '${oxshash['ozbekcha'] ?? ''}  •  ${oxshash['turkum'] ?? ''}',
                              style: TextStyle(fontSize: 14, color: uzColor),
                            ),
                            trailing: const Icon(
                                Icons.arrow_forward_ios_rounded,
                                size: 16,
                                color: Colors.grey),
                            onTap: () {
                              Navigator.of(ctx).pop();
                              _sozTafsilotlariSahifasi(context, oxshash);
                            },
                          ),
                        );
                      }),
                    ],
                    const SizedBox(height: 20),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _grammatikaQatori(String sarlavha, String qiymat, bool isDark) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 120,
          child: Text(
            sarlavha,
            style: TextStyle(
              color: Colors.grey.shade500,
              fontSize: 14,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
        Expanded(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: isDark
                  ? const Color(0xFF0F172A)
                  : const Color(0xFFEFECE4),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              qiymat,
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 14,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

// ============================================================================
// ONLAYN VA OFLAYN TARJIMON (Mikrofon + Rasm OCR + Clipboard Avto)
// ============================================================================
class OnlaynTarjimonBolimi extends StatefulWidget {
  final Database? db;
  final bool tungiRejim;
  final double shriftMasshtabi;
  final String? boshlangichBufer;
  final VoidCallback onBuferIshlatildi;
  final VoidCallback onRejimAlmashtir;
  final VoidCallback onSozlamalarOch;
  final Future<void> Function(String matn, {String til}) onOvozliOqish;

  const OnlaynTarjimonBolimi({
    super.key,
    required this.db,
    required this.tungiRejim,
    required this.shriftMasshtabi,
    required this.boshlangichBufer,
    required this.onBuferIshlatildi,
    required this.onRejimAlmashtir,
    required this.onSozlamalarOch,
    required this.onOvozliOqish,
  });

  @override
  State<OnlaynTarjimonBolimi> createState() => _OnlaynTarjimonBolimiState();
}

class _OnlaynTarjimonBolimiState extends State<OnlaynTarjimonBolimi> {
  final TextEditingController _matnController = TextEditingController();
  final stt.SpeechToText _speech = stt.SpeechToText();
  final ImagePicker _picker = ImagePicker();

  bool _turkchadanOzbekchaga = true;
  String _tarjimaNatija = '';
  bool _tarjimaQilinmoqda = false;
  bool _onlaynManbadan = true;
  bool _ovozYozilmoqda = false;
  bool _rasmOqilmoqda = false;
  final List<Map<String, String>> _tarix = [];

  @override
  void initState() {
    super.initState();
    if (widget.boshlangichBufer != null &&
        widget.boshlangichBufer!.trim().isNotEmpty) {
      _matnController.text = widget.boshlangichBufer!.trim();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        widget.onBuferIshlatildi();
        _tarjimaQilish();
      });
    }
  }

  @override
  void dispose() {
    _speech.stop();
    _matnController.dispose();
    super.dispose();
  }

  Future<void> _ovozliYozishniBoshlash() async {
    if (_ovozYozilmoqda) {
      await _speech.stop();
      setState(() => _ovozYozilmoqda = false);
      if (_matnController.text.trim().isNotEmpty) {
        await _tarjimaQilish();
      }
      return;
    }

    bool mavjud = await _speech.initialize(
      onStatus: (status) {
        if (status == 'done' || status == 'notListening') {
          if (mounted) {
            setState(() => _ovozYozilmoqda = false);
            if (_matnController.text.trim().isNotEmpty) {
              _tarjimaQilish();
            }
          }
        }
      },
      onError: (_) {
        if (mounted) setState(() => _ovozYozilmoqda = false);
      },
    );

    if (!mavjud) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text('Mikrofon ruxsati berilmadi yoki mavjud emas')),
        );
      }
      return;
    }

    setState(() => _ovozYozilmoqda = true);
    final localeId = _turkchadanOzbekchaga ? 'tr_TR' : 'uz_UZ';
    await _speech.listen(
      localeId: localeId,
      listenMode: stt.ListenMode.dictation,
      onResult: (result) {
        setState(() {
          _matnController.text = result.recognizedWords;
        });
      },
    );
  }

  Future<void> _rasmdanMatnOqish(ImageSource manba) async {
    try {
      final XFile? rasm =
          await _picker.pickImage(source: manba, imageQuality: 85);
      if (rasm == null) return;

      setState(() => _rasmOqilmoqda = true);

      final inputImage = InputImage.fromFilePath(rasm.path);
      final textRecognizer =
          TextRecognizer(script: TextRecognitionScript.latin);
      final RecognizedText recognizedText =
          await textRecognizer.processImage(inputImage);
      await textRecognizer.close();

      final aniqlanganMatn = recognizedText.text.trim();
      setState(() => _rasmOqilmoqda = false);

      if (aniqlanganMatn.isEmpty) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
                content: Text('Rasmda matn topilmadi, aniqroq rasm tanlang')),
          );
        }
        return;
      }

      setState(() => _matnController.text = aniqlanganMatn);
      await _tarjimaQilish();
    } catch (e) {
      setState(() => _rasmOqilmoqda = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Rasmni oʻqishda xatolik: $e')),
        );
      }
    }
  }

  void _rasmManbaTanlashOynasi() {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Rasmdan matn oʻqish (OCR)',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 10),
              ListTile(
                leading: const CircleAvatar(
                  backgroundColor: Color(0xFF7C3AED),
                  child: Icon(Icons.camera_alt_rounded, color: Colors.white),
                ),
                title: const Text('Kamera orqali rasmga olish'),
                subtitle: const Text('Kitob, menyu yoki yozuvni rasmga oling'),
                onTap: () {
                  Navigator.pop(ctx);
                  _rasmdanMatnOqish(ImageSource.camera);
                },
              ),
              ListTile(
                leading: const CircleAvatar(
                  backgroundColor: Color(0xFF00695C),
                  child: Icon(Icons.photo_library_rounded, color: Colors.white),
                ),
                title: const Text('Galereyadan rasm tanlash'),
                subtitle: const Text('Skrinshot yoki saqlangan rasmni yuklang'),
                onTap: () {
                  Navigator.pop(ctx);
                  _rasmdanMatnOqish(ImageSource.gallery);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _tarjimaQilish() async {
    final kirishMatni = _matnController.text.trim();
    if (kirishMatni.isEmpty) return;

    setState(() => _tarjimaQilinmoqda = true);

    final sl = _turkchadanOzbekchaga ? 'tr' : 'uz';
    final tl = _turkchadanOzbekchaga ? 'uz' : 'tr';
    const headers = {
      'User-Agent':
          'Mozilla/5.0 (Linux; Android 14; Mobile) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0.0.0 Mobile Safari/537.36',
      'Accept': 'application/json, text/plain, */*',
    };

    final googleUrls = [
      'https://translate.googleapis.com/translate_a/single?client=gtx&sl=$sl&tl=$tl&dt=t&q=${Uri.encodeComponent(kirishMatni)}',
      'https://clients5.google.com/translate_a/t?client=dict-chrome-ex&sl=$sl&tl=$tl&q=${Uri.encodeComponent(kirishMatni)}',
    ];

    for (final urlStr in googleUrls) {
      try {
        final response = await http
            .get(Uri.parse(urlStr), headers: headers)
            .timeout(const Duration(seconds: 8));

        if (response.statusCode == 200) {
          final decoded = jsonDecode(response.body);
          final buffer = StringBuffer();
          if (decoded is List && decoded.isNotEmpty) {
            if (decoded[0] is List) {
              for (var part in decoded[0]) {
                if (part is List && part.isNotEmpty && part[0] != null) {
                  buffer.write(part[0].toString());
                }
              }
            } else if (decoded[0] is String) {
              buffer.write(decoded[0].toString());
            }
          }
          final natija = buffer.toString().trim();
          if (natija.isNotEmpty) {
            setState(() {
              _tarjimaNatija = natija;
              _onlaynManbadan = true;
              _tarjimaQilinmoqda = false;
              _tarix.insert(0, {
                'manba': kirishMatni,
                'natija': natija,
                'yonalish': _turkchadanOzbekchaga ? 'TR → UZ' : 'UZ → TR',
              });
              if (_tarix.length > 15) _tarix.removeLast();
            });
            return;
          }
        }
      } catch (_) {}
    }

    try {
      final mmUri = Uri.parse(
        'https://api.mymemory.translated.net/get?q=${Uri.encodeComponent(kirishMatni)}&langpair=$sl|$tl',
      );
      final mmResp = await http
          .get(mmUri, headers: headers)
          .timeout(const Duration(seconds: 8));
      if (mmResp.statusCode == 200) {
        final mmData = jsonDecode(mmResp.body);
        final natija =
            mmData['responseData']?['translatedText']?.toString().trim() ?? '';
        if (natija.isNotEmpty && !natija.toUpperCase().contains('INVALID')) {
          setState(() {
            _tarjimaNatija = natija;
            _onlaynManbadan = true;
            _tarjimaQilinmoqda = false;
            _tarix.insert(0, {
              'manba': kirishMatni,
              'natija': natija,
              'yonalish': _turkchadanOzbekchaga ? 'TR → UZ' : 'UZ → TR',
            });
            if (_tarix.length > 15) _tarix.removeLast();
          });
          return;
        }
      }
    } catch (_) {}

    final oflaynNatija = await _oflaynSozmaSozTarjima(kirishMatni);
    setState(() {
      _tarjimaNatija = oflaynNatija;
      _onlaynManbadan = false;
      _tarjimaQilinmoqda = false;
    });
  }

  Future<String> _oflaynSozmaSozTarjima(String gap) async {
    if (widget.db == null) {
      return 'Internet aloqasi yoʻq. Onlayn tarjima uchun internetni yoqing.';
    }
    final sozlar = gap.split(RegExp(r'\s+'));
    final tarjimalar = <String>[];

    for (var s in sozlar) {
      final toza = s
          .replaceAll('İ', 'i')
          .replaceAll('I', 'ı')
          .toLowerCase()
          .replaceAll(RegExp(r'[.,!?;:"()\[\]]'), '')
          .trim();
      if (toza.isEmpty) continue;

      final col = _turkchadanOzbekchaga ? 'tr_norm' : 'uz_norm';
      final targetCol = _turkchadanOzbekchaga ? 'ozbekcha' : 'turkcha';

      final res = await widget.db!.rawQuery(
        'SELECT $targetCol FROM sozlar WHERE $col = ? OR $col LIKE ? OR $col LIKE ? ORDER BY CASE WHEN $col = ? THEN 0 WHEN $col LIKE ? THEN 1 ELSE 2 END LIMIT 1',
        [toza, '$toza%', '%$toza%', toza, '$toza%'],
      );
      if (res.isNotEmpty) {
        final val = res.first[targetCol]?.toString() ?? s;
        tarjimalar.add(val.split('/').first.trim());
      } else {
        tarjimalar.add(s);
      }
    }
    return tarjimalar.join(' ');
  }

  Future<void> _buferdanQoyish() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    if (data?.text != null && data!.text!.trim().isNotEmpty) {
      setState(() => _matnController.text = data.text!.trim());
      await _tarjimaQilish();
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = widget.tungiRejim;
    final scale = widget.shriftMasshtabi;
    final bgCardTop =
        isDark ? const Color(0xFF161E31) : const Color(0xFFFFFDF9);
    final bgCardBottom =
        isDark ? const Color(0xFF1E293B) : const Color(0xFFEBE5D8);
    final pillBg =
        isDark ? const Color(0xFF263248) : const Color(0xFFE6DFD3);
    final accentPurple =
        isDark ? const Color(0xFF818CF8) : const Color(0xFF6D28D9);

    final manbaTil = _turkchadanOzbekchaga ? 'Turkish' : 'Uzbek';
    final nishonTil = _turkchadanOzbekchaga ? 'Uzbek' : 'Turkish';

    return SafeArea(
      bottom: false,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 8),
            child: Container(
              height: 54,
              padding: const EdgeInsets.symmetric(horizontal: 6),
              decoration: BoxDecoration(
                color: pillBg,
                borderRadius: BorderRadius.circular(28),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.1),
                    blurRadius: 8,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: Row(
                children: [
                  IconButton(
                    onPressed: () {
                      if (_tarix.isEmpty) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                              content: Text('Hozircha tarjima tarixi boʻsh')),
                        );
                        return;
                      }
                      showModalBottomSheet(
                        context: context,
                        backgroundColor: bgCardBottom,
                        shape: const RoundedRectangleBorder(
                          borderRadius:
                              BorderRadius.vertical(top: Radius.circular(24)),
                        ),
                        builder: (ctx) => ListView.separated(
                          padding: const EdgeInsets.all(16),
                          itemCount: _tarix.length,
                          separatorBuilder: (_, __) => const Divider(),
                          itemBuilder: (_, i) {
                            final h = _tarix[i];
                            return ListTile(
                              title: Text(h['manba'] ?? '',
                                  style: const TextStyle(
                                      fontWeight: FontWeight.bold)),
                              subtitle: Text(h['natija'] ?? ''),
                              trailing: Text(h['yonalish'] ?? '',
                                  style: TextStyle(
                                      color: accentPurple,
                                      fontWeight: FontWeight.bold)),
                              onTap: () {
                                Navigator.pop(ctx);
                                setState(() {
                                  _matnController.text = h['manba'] ?? '';
                                  _tarjimaNatija = h['natija'] ?? '';
                                });
                              },
                            );
                          },
                        ),
                      );
                    },
                    icon: const Icon(Icons.history_rounded),
                    tooltip: 'Tarjima tarixi',
                  ),
                  Expanded(
                    child: Center(
                      child: Text(
                        manbaTil,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: isDark
                              ? Colors.white
                              : const Color(0xFF1E293B),
                        ),
                      ),
                    ),
                  ),
                  GestureDetector(
                    onTap: () {
                      setState(() {
                        _turkchadanOzbekchaga = !_turkchadanOzbekchaga;
                        if (_tarjimaNatija.isNotEmpty) {
                          final eski = _matnController.text;
                          _matnController.text = _tarjimaNatija;
                          _tarjimaNatija = eski;
                        }
                      });
                    },
                    child: Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: accentPurple,
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: accentPurple.withOpacity(0.4),
                            blurRadius: 8,
                            offset: const Offset(0, 3),
                          ),
                        ],
                      ),
                      child: const Icon(
                        Icons.swap_horiz_rounded,
                        color: Colors.white,
                        size: 26,
                      ),
                    ),
                  ),
                  Expanded(
                    child: Center(
                      child: Text(
                        nishonTil,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: isDark
                              ? Colors.white
                              : const Color(0xFF1E293B),
                        ),
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: widget.onSozlamalarOch,
                    icon: const Icon(Icons.tune_rounded, size: 20),
                    tooltip: 'Sozlamalar (Shrift va Ovoz tezligi)',
                  ),
                ],
              ),
            ),
          ),

          Expanded(
            flex: 5,
            child: Container(
              width: double.infinity,
              margin: const EdgeInsets.symmetric(horizontal: 14),
              padding: const EdgeInsets.fromLTRB(18, 14, 18, 10),
              decoration: BoxDecoration(
                color: bgCardTop,
                borderRadius: BorderRadius.circular(24),
                border: Border.all(
                  color: _ovozYozilmoqda
                      ? const Color(0xFFEF4444)
                      : (isDark
                          ? Colors.white.withOpacity(0.08)
                          : const Color(0xFFE2DBD0)),
                  width: _ovozYozilmoqda ? 2 : 1,
                ),
              ),
              child: Column(
                children: [
                  if (_ovozYozilmoqda)
                    Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 4),
                      decoration: BoxDecoration(
                        color: const Color(0xFFEF4444).withOpacity(0.18),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.mic,
                              color: Color(0xFFEF4444), size: 16),
                          const SizedBox(width: 6),
                          Text(
                            _turkchadanOzbekchaga
                                ? 'Turkcha gapiring... (Tinglanmoqda)'
                                : 'Oʻzbekcha gapiring... (Tinglanmoqda)',
                            style: const TextStyle(
                              color: Color(0xFFEF4444),
                              fontWeight: FontWeight.bold,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                  if (_rasmOqilmoqda)
                    const Padding(
                      padding: EdgeInsets.only(bottom: 8),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2)),
                          SizedBox(width: 8),
                          Text('Rasmdagi matn aniqlanmoqda...'),
                        ],
                      ),
                    ),
                  Expanded(
                    child: TextField(
                      controller: _matnController,
                      maxLines: null,
                      expands: true,
                      textAlignVertical: TextAlignVertical.top,
                      style: TextStyle(
                        fontSize: 19 * scale,
                        height: 1.4,
                        fontWeight: FontWeight.w500,
                        color:
                            isDark ? Colors.white : const Color(0xFF1E293B),
                      ),
                      decoration: InputDecoration(
                        hintText: _turkchadanOzbekchaga
                            ? 'Matn yozing, gapiring yoki rasm yuklang...'
                            : 'Oʻzbekcha yozing, gapiring yoki rasm yuklang...',
                        hintStyle: TextStyle(
                          fontSize: 18 * scale,
                          color: Colors.grey.shade500,
                        ),
                        border: InputBorder.none,
                      ),
                    ),
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      _dumaloqTugma(
                        icon: Icons.image_search_rounded,
                        tooltip: 'Rasmdan matn oʻqish (Kamera / Galereya)',
                        isDark: isDark,
                        onTap: _rasmManbaTanlashOynasi,
                      ),
                      const SizedBox(width: 12),
                      _dumaloqTugma(
                        icon: _ovozYozilmoqda
                            ? Icons.stop_rounded
                            : Icons.mic_rounded,
                        tooltip: _ovozYozilmoqda
                            ? 'Ovoz yozishni toʻxtatish'
                            : 'Mikrofon orqali gapirish',
                        isDark: isDark,
                        activeColor:
                            _ovozYozilmoqda ? const Color(0xFFEF4444) : null,
                        onTap: _ovozliYozishniBoshlash,
                      ),
                      const SizedBox(width: 12),
                      _dumaloqTugma(
                        icon: Icons.content_paste_rounded,
                        tooltip: 'Nusxalangan matnni qoʻyish (Paste)',
                        isDark: isDark,
                        onTap: _buferdanQoyish,
                      ),
                      const SizedBox(width: 12),
                      _dumaloqTugma(
                        icon: Icons.volume_up_rounded,
                        tooltip: 'Matnni tinglash',
                        isDark: isDark,
                        onTap: () {
                          if (_matnController.text.trim().isNotEmpty) {
                            widget.onOvozliOqish(
                              _matnController.text.trim(),
                              til: _turkchadanOzbekchaga ? 'tr-TR' : 'uz-UZ',
                            );
                          }
                        },
                      ),
                      const SizedBox(width: 12),
                      _dumaloqTugma(
                        icon: Icons.close_rounded,
                        tooltip: 'Tozalash',
                        isDark: isDark,
                        onTap: () {
                          setState(() {
                            _matnController.clear();
                            _tarjimaNatija = '';
                          });
                        },
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),

          Expanded(
            flex: 5,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Container(
                  width: double.infinity,
                  margin: const EdgeInsets.fromLTRB(14, 14, 14, 12),
                  padding: const EdgeInsets.fromLTRB(18, 22, 18, 14),
                  decoration: BoxDecoration(
                    color: bgCardBottom,
                    borderRadius: BorderRadius.circular(26),
                    border: Border.all(
                      color: isDark
                          ? Colors.white.withOpacity(0.08)
                          : const Color(0xFFD8D0C1),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 3),
                            decoration: BoxDecoration(
                              color: (_onlaynManbadan
                                      ? const Color(0xFF00897B)
                                      : const Color(0xFFD97706))
                                  .withOpacity(0.18),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              _onlaynManbadan
                                  ? '$nishonTil • Google Tarjimon'
                                  : '$nishonTil • Oflayn bazadan',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                                color: _onlaynManbadan
                                    ? (isDark
                                        ? const Color(0xFF4DD0E1)
                                        : const Color(0xFF00695C))
                                    : const Color(0xFFD97706),
                              ),
                            ),
                          ),
                          const Spacer(),
                          if (_tarjimaNatija.isNotEmpty) ...[
                            IconButton(
                              onPressed: () {
                                widget.onOvozliOqish(
                                  _tarjimaNatija,
                                  til:
                                      _turkchadanOzbekchaga ? 'uz-UZ' : 'tr-TR',
                                );
                              },
                              icon: const Icon(Icons.volume_up_rounded,
                                  size: 22),
                              tooltip: 'Tarjimani tinglash',
                            ),
                            IconButton(
                              onPressed: () {
                                Clipboard.setData(
                                    ClipboardData(text: _tarjimaNatija));
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text('Tarjima nusxalandi!'),
                                    duration: Duration(seconds: 1),
                                  ),
                                );
                              },
                              icon: const Icon(Icons.copy_rounded, size: 20),
                              tooltip: 'Nusxa olish',
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 8),
                      Expanded(
                        child: _tarjimaQilinmoqda
                            ? const Center(child: CircularProgressIndicator())
                            : SingleChildScrollView(
                                child: SelectableText(
                                  _tarjimaNatija.isEmpty
                                      ? 'Tarjima natijasi shu yerda koʻrinadi...'
                                      : _tarjimaNatija,
                                  style: TextStyle(
                                    fontSize: 19 * scale,
                                    height: 1.45,
                                    fontWeight: _tarjimaNatija.isEmpty
                                        ? FontWeight.normal
                                        : FontWeight.w600,
                                    color: _tarjimaNatija.isEmpty
                                        ? Colors.grey.shade500
                                        : (isDark
                                            ? const Color(0xFF4DD0E1)
                                            : const Color(0xFF004D40)),
                                  ),
                                ),
                              ),
                      ),
                    ],
                  ),
                ),
                Positioned(
                  right: 26,
                  top: -14,
                  child: GestureDetector(
                    onTap: _tarjimaQilinmoqda ? null : _tarjimaQilish,
                    child: Container(
                      width: 58,
                      height: 58,
                      decoration: BoxDecoration(
                        color: accentPurple,
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: accentPurple.withOpacity(0.45),
                            blurRadius: 12,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: const Icon(
                        Icons.send_rounded,
                        color: Colors.white,
                        size: 26,
                      ),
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

  Widget _dumaloqTugma({
    required IconData icon,
    required String tooltip,
    required bool isDark,
    Color? activeColor,
    required VoidCallback onTap,
  }) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(24),
        child: Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            color: activeColor ??
                (isDark
                    ? const Color(0xFF263248)
                    : const Color(0xFFE8E2D5)),
            shape: BoxShape.circle,
          ),
          child: Icon(
            icon,
            size: 20,
            color: activeColor != null
                ? Colors.white
                : (isDark ? Colors.grey.shade200 : const Color(0xFF334155)),
          ),
        ),
      ),
    );
  }
}

// ============================================================================
// DIALOG — 2 KISHILIK JONLI SUHBAT REJIMI (Videodagi 0:02 funksiyasi)
// ============================================================================
class DialogSuhbatBolimi extends StatefulWidget {
  final bool tungiRejim;
  final double shriftMasshtabi;
  final bool avtoOvoz;
  final VoidCallback onSozlamalarOch;
  final Future<void> Function(String matn, {String til}) onOvozliOqish;

  const DialogSuhbatBolimi({
    super.key,
    required this.tungiRejim,
    required this.shriftMasshtabi,
    required this.avtoOvoz,
    required this.onSozlamalarOch,
    required this.onOvozliOqish,
  });

  @override
  State<DialogSuhbatBolimi> createState() => _DialogSuhbatBolimiState();
}

class _DialogSuhbatBolimiState extends State<DialogSuhbatBolimi> {
  final stt.SpeechToText _speech = stt.SpeechToText();
  final List<Map<String, dynamic>> _xabarlar = [];
  String? _faolTil; // 'tr' yoki 'uz'
  String _joriyNutq = '';
  bool _tarjimaQilinmoqda = false;

  @override
  void dispose() {
    _speech.stop();
    super.dispose();
  }

  Future<String> _googleTarjima(String matn, String sl, String tl) async {
    const headers = {
      'User-Agent':
          'Mozilla/5.0 (Linux; Android 14; Mobile) AppleWebKit/537.36 Chrome/124.0.0.0 Mobile Safari/537.36',
    };
    try {
      final uri = Uri.parse(
        'https://translate.googleapis.com/translate_a/single?client=gtx&sl=$sl&tl=$tl&dt=t&q=${Uri.encodeComponent(matn)}',
      );
      final resp = await http.get(uri, headers: headers).timeout(const Duration(seconds: 8));
      if (resp.statusCode == 200) {
        final decoded = jsonDecode(resp.body);
        final buf = StringBuffer();
        if (decoded is List && decoded.isNotEmpty && decoded[0] is List) {
          for (var part in decoded[0]) {
            if (part is List && part.isNotEmpty && part[0] != null) {
              buf.write(part[0].toString());
            }
          }
        }
        if (buf.toString().trim().isNotEmpty) {
          return buf.toString().trim();
        }
      }
    } catch (_) {}
    return matn;
  }

  Future<void> _suhbatTinglash(String tilKodi) async {
    if (_faolTil != null) {
      final tanlangan = _faolTil!;
      await _speech.stop();
      setState(() => _faolTil = null);
      if (_joriyNutq.trim().isNotEmpty) {
        await _xabarniYuborish(_joriyNutq.trim(), tanlangan);
      }
      return;
    }

    bool ok = await _speech.initialize(
      onStatus: (status) async {
        if ((status == 'done' || status == 'notListening') &&
            _faolTil != null) {
          final tanlangan = _faolTil!;
          if (mounted) setState(() => _faolTil = null);
          if (_joriyNutq.trim().isNotEmpty) {
            await _xabarniYuborish(_joriyNutq.trim(), tanlangan);
          }
        }
      },
      onError: (_) {
        if (mounted) setState(() => _faolTil = null);
      },
    );

    if (!ok) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Mikrofon ruxsati berilmadi')),
        );
      }
      return;
    }

    setState(() {
      _faolTil = tilKodi;
      _joriyNutq = '';
    });

    await _speech.listen(
      localeId: tilKodi == 'tr' ? 'tr_TR' : 'uz_UZ',
      onResult: (res) {
        setState(() {
          _joriyNutq = res.recognizedWords;
        });
      },
    );
  }

  Future<void> _xabarniYuborish(String matn, String manbaTil) async {
    setState(() {
      _tarjimaQilinmoqda = true;
      _joriyNutq = '';
    });

    final sl = manbaTil;
    final tl = manbaTil == 'tr' ? 'uz' : 'tr';
    final tarjima = await _googleTarjima(matn, sl, tl);

    if (!mounted) return;
    setState(() {
      _tarjimaQilinmoqda = false;
      _xabarlar.add({
        'manbaTil': manbaTil,
        'aslMatn': matn,
        'tarjima': tarjima,
      });
    });

    if (widget.avtoOvoz && tarjima.isNotEmpty) {
      await widget.onOvozliOqish(
        tarjima,
        til: tl == 'tr' ? 'tr-TR' : 'uz-UZ',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = widget.tungiRejim;
    final scale = widget.shriftMasshtabi;

    return SafeArea(
      bottom: false,
      child: Column(
        children: [
          // Sarlavha
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 12, 6),
            child: Row(
              children: [
                const Icon(Icons.record_voice_over_rounded,
                    color: Color(0xFF0284C7), size: 22),
                const SizedBox(width: 8),
                const Text(
                  'Jonli Suhbat (Dialog)',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
                const Spacer(),
                if (_xabarlar.isNotEmpty)
                  IconButton(
                    onPressed: () => setState(() => _xabarlar.clear()),
                    icon: const Icon(Icons.delete_sweep_rounded),
                    tooltip: 'Suhbatni tozalash',
                  ),
                IconButton(
                  onPressed: widget.onSozlamalarOch,
                  icon: const Icon(Icons.tune_rounded),
                  tooltip: 'Sozlamalar',
                ),
              ],
            ),
          ),

          // Suhbat xabarlari ro'yxati
          Expanded(
            child: _xabarlar.isEmpty && _faolTil == null
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(28),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.forum_outlined,
                              size: 56, color: Colors.grey.shade500),
                          const SizedBox(height: 12),
                          const Text(
                            'Ikki kishilik jonli suhbat',
                            style: TextStyle(
                                fontSize: 18, fontWeight: FontWeight.bold),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Pastdagi Turkish yoki Uzbek mikrofonini bosib gapiring — ilova darhol tarjima qilib ovoz chiqarib oʻqiydi.',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: Colors.grey.shade500),
                          ),
                        ],
                      ),
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.all(14),
                    itemCount: _xabarlar.length +
                        (_faolTil != null || _tarjimaQilinmoqda ? 1 : 0),
                    itemBuilder: (context, index) {
                      if (index == _xabarlar.length) {
                        return Container(
                          padding: const EdgeInsets.all(14),
                          margin: const EdgeInsets.only(bottom: 10),
                          decoration: BoxDecoration(
                            color: const Color(0xFF0284C7).withOpacity(0.15),
                            borderRadius: BorderRadius.circular(18),
                          ),
                          child: Row(
                            children: [
                              const SizedBox(
                                width: 18,
                                height: 18,
                                child:
                                    CircularProgressIndicator(strokeWidth: 2),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  _tarjimaQilinmoqda
                                      ? 'Tarjima qilinmoqda...'
                                      : (_joriyNutq.isEmpty
                                          ? 'Tinglanmoqda...'
                                          : _joriyNutq),
                                  style: const TextStyle(
                                      fontStyle: FontStyle.italic),
                                ),
                              ),
                            ],
                          ),
                        );
                      }

                      final msg = _xabarlar[index];
                      final isTurkish = msg['manbaTil'] == 'tr';

                      return Align(
                        alignment: isTurkish
                            ? Alignment.centerLeft
                            : Alignment.centerRight,
                        child: Container(
                          constraints: BoxConstraints(
                            maxWidth: MediaQuery.of(context).size.width * 0.82,
                          ),
                          margin: const EdgeInsets.only(bottom: 12),
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: isTurkish
                                ? (isDark
                                    ? const Color(0xFF7F1D1D)
                                    : const Color(0xFFFEE2E2))
                                : (isDark
                                    ? const Color(0xFF064E3B)
                                    : const Color(0xFFD1FAE5)),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    isTurkish ? '🇹🇷 Turkish' : '🇺🇿 Uzbek',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.bold,
                                      color: isTurkish
                                          ? const Color(0xFFFCA5A5)
                                          : const Color(0xFF6EE7B7),
                                    ),
                                  ),
                                  const Spacer(),
                                  InkWell(
                                    onTap: () => widget.onOvozliOqish(
                                      msg['tarjima'],
                                      til: isTurkish ? 'uz-UZ' : 'tr-TR',
                                    ),
                                    child: const Icon(Icons.volume_up_rounded,
                                        size: 18),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text(
                                msg['aslMatn'],
                                style: TextStyle(
                                  fontSize: 14 * scale,
                                  color: isDark
                                      ? Colors.white70
                                      : Colors.black54,
                                ),
                              ),
                              const Divider(height: 12),
                              Text(
                                msg['tarjima'],
                                style: TextStyle(
                                  fontSize: 17 * scale,
                                  fontWeight: FontWeight.bold,
                                  color: isDark ? Colors.white : Colors.black87,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),

          // Pastki ikkita mikrofon paneli (Turkish & Uzbek — videodagi 0:02 ko'rinishida)
          Container(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
            decoration: BoxDecoration(
              color:
                  isDark ? const Color(0xFF1E293B) : const Color(0xFFE6DFD3),
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(26)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: _dialogMikrofonTugma(
                    sarlavha: 'Turkish',
                    faol: _faolTil == 'tr',
                    rang: const Color(0xFFDC2626),
                    onTap: () => _suhbatTinglash('tr'),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: _dialogMikrofonTugma(
                    sarlavha: 'Uzbek',
                    faol: _faolTil == 'uz',
                    rang: const Color(0xFF00897B),
                    onTap: () => _suhbatTinglash('uz'),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _dialogMikrofonTugma({
    required String sarlavha,
    required bool faol,
    required Color rang,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          color: faol ? const Color(0xFFEF4444) : rang,
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: rang.withOpacity(0.35),
              blurRadius: 8,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              faol ? Icons.stop_rounded : Icons.mic_rounded,
              color: Colors.white,
              size: 28,
            ),
            const SizedBox(height: 4),
            Text(
              faol ? 'Toʻxtatish' : sarlavha,
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
                fontSize: 15,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ============================================================================
// FLASHCARDS & 4-VARIANTLI MINI QUIZ BO'LIMI
// ============================================================================
class FlashcardsBolimi extends StatefulWidget {
  final List<Map<String, dynamic>> sozlar;
  final List<String> guruhlar;
  final String tanlanganGuruh;
  final bool tungiRejim;
  final ValueChanged<String> onGuruhTanlandi;
  final Function(String) onOvozliOqish;

  const FlashcardsBolimi({
    super.key,
    required this.sozlar,
    required this.guruhlar,
    required this.tanlanganGuruh,
    required this.tungiRejim,
    required this.onGuruhTanlandi,
    required this.onOvozliOqish,
  });

  @override
  State<FlashcardsBolimi> createState() => _FlashcardsBolimiState();
}

class _FlashcardsBolimiState extends State<FlashcardsBolimi> {
  int _hozirgiIndex = 0;
  bool _orqaTomon = false;
  bool _testRejimi = false;

  int _savolRaqami = 0;
  int _togriJavoblar = 0;
  int? _tanlanganVariant;
  List<Map<String, dynamic>> _variantlar = [];
  Map<String, dynamic>? _togriSoz;

  @override
  void didUpdateWidget(covariant FlashcardsBolimi oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.tanlanganGuruh != widget.tanlanganGuruh) {
      setState(() {
        _hozirgiIndex = 0;
        _orqaTomon = false;
        if (_testRejimi) _yangiSavolTayyorla();
      });
    }
  }

  void _testniBoshlash() {
    if (widget.sozlar.length < 4) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('Test uchun kamida 4 ta soʻzli guruhni tanlang')),
      );
      return;
    }
    setState(() {
      _testRejimi = true;
      _savolRaqami = 1;
      _togriJavoblar = 0;
    });
    _yangiSavolTayyorla();
  }

  void _yangiSavolTayyorla() {
    if (widget.sozlar.length < 4) return;
    final rnd = Random();
    final indices = <int>{};
    while (indices.length < 4) {
      indices.add(rnd.nextInt(widget.sozlar.length));
    }
    final list = indices.map((i) => widget.sozlar[i]).toList();
    setState(() {
      _variantlar = list;
      _togriSoz = list[rnd.nextInt(4)];
      _tanlanganVariant = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final isDark = widget.tungiRejim;
    final xavfsizIndex = widget.sozlar.isEmpty
        ? 0
        : _hozirgiIndex.clamp(0, widget.sozlar.length - 1);

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 6),
          child: SizedBox(
            height: 38,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: widget.guruhlar.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (context, index) {
                final guruh = widget.guruhlar[index];
                final tanlangan = guruh == widget.tanlanganGuruh;
                return ChoiceChip(
                  label: Text(guruh),
                  selected: tanlangan,
                  onSelected: (_) => widget.onGuruhTanlandi(guruh),
                  selectedColor: const Color(0xFF00695C),
                  labelStyle: TextStyle(
                    color: tanlangan
                        ? Colors.white
                        : (isDark
                            ? Colors.grey.shade200
                            : const Color(0xFF334155)),
                    fontWeight:
                        tanlangan ? FontWeight.bold : FontWeight.w500,
                  ),
                  backgroundColor: isDark
                      ? const Color(0xFF1E293B)
                      : const Color(0xFFE8E2D5),
                  side: BorderSide.none,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                  ),
                );
              },
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
          child: Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: () {
                    setState(() {
                      _testRejimi = false;
                    });
                  },
                  icon: const Icon(Icons.style_rounded, size: 18),
                  label: const Text('Kartochkalar'),
                  style: FilledButton.styleFrom(
                    backgroundColor: !_testRejimi
                        ? const Color(0xFFB71C1C)
                        : (isDark
                            ? const Color(0xFF1E293B)
                            : const Color(0xFFE2DBD0)),
                    foregroundColor: !_testRejimi
                        ? Colors.white
                        : (isDark ? Colors.white70 : Colors.black87),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton.icon(
                  onPressed: _testniBoshlash,
                  icon: const Icon(Icons.quiz_rounded, size: 18),
                  label: const Text('Mini Test (Quiz)'),
                  style: FilledButton.styleFrom(
                    backgroundColor: _testRejimi
                        ? const Color(0xFF7C3AED)
                        : (isDark
                            ? const Color(0xFF1E293B)
                            : const Color(0xFFE2DBD0)),
                    foregroundColor: _testRejimi
                        ? Colors.white
                        : (isDark ? Colors.white70 : Colors.black87),
                  ),
                ),
              ),
            ],
          ),
        ),
        if (widget.sozlar.isEmpty)
          const Expanded(
            child: Center(child: Text('Kartochkalar uchun soʻzlar yoʻq')),
          )
        else if (_testRejimi && _togriSoz != null)
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Savol: $_savolRaqami / 10',
                        style: const TextStyle(
                            fontWeight: FontWeight.bold, fontSize: 15),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 4),
                        decoration: BoxDecoration(
                          color: const Color(0xFF00695C).withOpacity(0.2),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          'Toʻgʻri: $_togriJavoblar',
                          style: const TextStyle(
                            color: Color(0xFF10B981),
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFF4C1D95), Color(0xFF7C3AED)],
                      ),
                      borderRadius: BorderRadius.circular(22),
                    ),
                    child: Column(
                      children: [
                        const Text(
                          'Ushbu turkcha soʻzning maʼnosini toping:',
                          style: TextStyle(color: Colors.white70, fontSize: 13),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          _togriSoz!['turkcha'] ?? '',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 30,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  ...List.generate(_variantlar.length, (idx) {
                    final v = _variantlar[idx];
                    final isCorrect = v['id'] == _togriSoz!['id'];
                    final isSelected = _tanlanganVariant == idx;

                    Color btnBg = isDark
                        ? const Color(0xFF1E293B)
                        : const Color(0xFFFFFDF9);
                    if (_tanlanganVariant != null) {
                      if (isCorrect) {
                        btnBg = const Color(0xFF065F46);
                      } else if (isSelected) {
                        btnBg = const Color(0xFF991B1B);
                      }
                    }

                    return Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: SizedBox(
                        width: double.infinity,
                        child: OutlinedButton(
                          onPressed: _tanlanganVariant != null
                              ? null
                              : () {
                                  setState(() {
                                    _tanlanganVariant = idx;
                                    if (isCorrect) _togriJavoblar++;
                                  });
                                  Future.delayed(
                                      const Duration(milliseconds: 950), () {
                                    if (!mounted) return;
                                    if (_savolRaqami >= 10) {
                                      showDialog(
                                        context: context,
                                        builder: (dCtx) => AlertDialog(
                                          title: const Text('Test yakunlandi!'),
                                          content: Text(
                                            '10 ta savoldan $_togriJavoblar tasiga toʻgʻri javob berdingiz!',
                                            style:
                                                const TextStyle(fontSize: 16),
                                          ),
                                          actions: [
                                            TextButton(
                                              onPressed: () {
                                                Navigator.pop(dCtx);
                                                _testniBoshlash();
                                              },
                                              child: const Text('Qayta ishlash'),
                                            ),
                                          ],
                                        ),
                                      );
                                    } else {
                                      setState(() {
                                        _savolRaqami++;
                                      });
                                      _yangiSavolTayyorla();
                                    }
                                  });
                                },
                          style: OutlinedButton.styleFrom(
                            backgroundColor: btnBg,
                            padding: const EdgeInsets.symmetric(
                                vertical: 14, horizontal: 16),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          child: Text(
                            v['ozbekcha']?.toString() ?? '',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                              color: _tanlanganVariant != null &&
                                      (isCorrect || isSelected)
                                  ? Colors.white
                                  : (isDark ? Colors.white : Colors.black87),
                            ),
                          ),
                        ),
                      ),
                    );
                  }),
                ],
              ),
            ),
          )
        else
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(20.0),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    '${xavfsizIndex + 1} / ${widget.sozlar.length}',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color:
                          isDark ? Colors.amberAccent : const Color(0xFF475569),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Expanded(
                    child: GestureDetector(
                      onTap: () {
                        setState(() {
                          _orqaTomon = !_orqaTomon;
                        });
                      },
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 300),
                        width: double.infinity,
                        padding: const EdgeInsets.all(28),
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: _orqaTomon
                                ? [
                                    const Color(0xFF004D40),
                                    const Color(0xFF00796B)
                                  ]
                                : [
                                    const Color(0xFF991B1B),
                                    const Color(0xFFDC2626)
                                  ],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                          borderRadius: BorderRadius.circular(28),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withOpacity(0.18),
                              blurRadius: 20,
                              offset: const Offset(0, 10),
                            ),
                          ],
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 14, vertical: 5),
                              decoration: BoxDecoration(
                                color: Colors.white.withOpacity(0.2),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Text(
                                _orqaTomon
                                    ? 'Oʻzbekcha maʼnolari'
                                    : (widget.sozlar[xavfsizIndex]['turkum'] ??
                                        'Turkcha'),
                                style: const TextStyle(
                                    color: Colors.amberAccent,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 13),
                              ),
                            ),
                            const Spacer(),
                            Text(
                              _orqaTomon
                                  ? (widget.sozlar[xavfsizIndex]['ozbekcha'] ??
                                      '')
                                  : (widget.sozlar[xavfsizIndex]['turkcha'] ??
                                      ''),
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: _orqaTomon ? 24 : 34,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                            if (_orqaTomon &&
                                widget.sozlar[xavfsizIndex]['misol_tr'] !=
                                    null &&
                                widget.sozlar[xavfsizIndex]['misol_tr']
                                    .toString()
                                    .isNotEmpty) ...[
                              const SizedBox(height: 16),
                              Text(
                                widget.sozlar[xavfsizIndex]['misol_tr'],
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: Colors.white.withOpacity(0.92),
                                  fontSize: 15,
                                  fontStyle: FontStyle.italic,
                                ),
                              ),
                            ],
                            const Spacer(),
                            IconButton.filled(
                              onPressed: () => widget.onOvozliOqish(
                                  widget.sozlar[xavfsizIndex]['turkcha'] ?? ''),
                              icon: const Icon(Icons.volume_up_rounded),
                              style: IconButton.styleFrom(
                                backgroundColor: Colors.white,
                                foregroundColor: _orqaTomon
                                    ? const Color(0xFF00695C)
                                    : const Color(0xFFB71C1C),
                              ),
                            ),
                            const SizedBox(height: 12),
                            Text(
                              'Agʻdarish uchun kartochkani bosing',
                              style: TextStyle(
                                color: Colors.white.withOpacity(0.75),
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      FilledButton.tonalIcon(
                        onPressed: xavfsizIndex > 0
                            ? () {
                                setState(() {
                                  _hozirgiIndex = xavfsizIndex - 1;
                                  _orqaTomon = false;
                                });
                              }
                            : null,
                        icon: const Icon(Icons.arrow_back),
                        label: const Text('Oldingi'),
                      ),
                      IconButton.outlined(
                        onPressed: () {
                          setState(() {
                            _hozirgiIndex =
                                Random().nextInt(widget.sozlar.length);
                            _orqaTomon = false;
                          });
                        },
                        icon: const Icon(Icons.shuffle),
                        tooltip: 'Tasodifiy soʻz',
                      ),
                      FilledButton.icon(
                        onPressed: xavfsizIndex < widget.sozlar.length - 1
                            ? () {
                                setState(() {
                                  _hozirgiIndex = xavfsizIndex + 1;
                                  _orqaTomon = false;
                                });
                              }
                            : null,
                        icon: const Icon(Icons.arrow_forward),
                        label: const Text('Keyingi'),
                        style: FilledButton.styleFrom(
                          backgroundColor: const Color(0xFF00695C),
                          foregroundColor: Colors.white,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
