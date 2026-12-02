import 'dart:io';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';
import 'package:flutter_tts/flutter_tts.dart';

void main() {
  runApp(const TurkchaLugatApp());
}

class TurkchaLugatApp extends StatelessWidget {
  const TurkchaLugatApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Turkcha Lugʻat & Flashcards',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFFE53935),
          brightness: Brightness.light,
        ),
        useMaterial3: true,
        scaffoldBackgroundColor: const Color(0xFFF6F7FB),
      ),
      home: const AsosiyEkran(),
    );
  }
}

class AsosiyEkran extends StatefulWidget {
  const AsosiyEkran({super.key});

  @override
  State<AsosiyEkran> createState() => _AsosiyEkranState();
}

class _AsosiyEkranState extends State<AsosiyEkran> {
  int _tanlanganTab = 0;
  Database? _db;
  List<Map<String, dynamic>> _filtrlanganSozlar = [];
  List<String> _guruhlar = ['Barchasi'];
  String _tanlanganGuruh = 'Barchasi';
  int _jamiSozSoni = 0;
  final TextEditingController _qidiruvController = TextEditingController();
  final FlutterTts _flutterTts = FlutterTts();
  bool _yuklanmoqda = true;

  @override
  void initState() {
    super.initState();
    _ttsSozlash();
    _bazaniTayyorlash();
  }

  Future<void> _ttsSozlash() async {
    await _flutterTts.setLanguage("tr-TR");
    await _flutterTts.setSpeechRate(0.48);
  }

  Future<void> _ovozliOqish(String matn) async {
    await _flutterTts.speak(matn);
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
    var path = join(databasesPath, "lugat_v6.db");

    var exists = await databaseExists(path);
    if (!exists) {
      try {
        await Directory(dirname(path)).create(recursive: true);
      } catch (_) {}

      ByteData data = await rootBundle.load(join("assets", "lugat.db"));
      List<int> bytes =
          data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
      await File(path).writeAsBytes(bytes, flush: true);
    }

    _db = await openDatabase(path, readOnly: true);

    final countRes = await _db!.rawQuery('SELECT COUNT(*) as c FROM sozlar');
    final jami = (countRes.first['c'] as int?) ?? 0;

    final guruhRes = await _db!.rawQuery(
        'SELECT DISTINCT guruh FROM sozlar WHERE guruh IS NOT NULL ORDER BY guruh');
    final guruhList = <String>['Barchasi'];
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

  // 20,000+ so'zda ham qotmasdan ishlovchi tezkor SQL qidiruv (exact match -> prefix -> contains)
  Future<void> _filtrlash() async {
    if (_db == null) return;
    final rawQ = _qidiruvController.text.trim();
    final q = _normallashtir(rawQ);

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
            WHEN LOWER(turkcha) = ? OR LOWER(ozbekcha) = ? THEN 0
            WHEN LOWER(turkcha) LIKE ? OR LOWER(ozbekcha) LIKE ? THEN 1
            ELSE 2
          END AS tartib
        FROM sozlar
        WHERE (LOWER(turkcha) LIKE ? OR LOWER(ozbekcha) LIKE ?)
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
      WHERE id != ? AND (LOWER(turkcha) LIKE ? OR guruh = ?)
      ORDER BY CASE WHEN LOWER(turkcha) LIKE ? THEN 0 ELSE 1 END, turkcha ASC
      LIMIT 6
    ''', [joriyId, '$boshHarf%', joriyGuruh, '$boshHarf%']);
    return res;
  }

  // Turk tili fonetik qoidalari asosida istalgan fe'lni (-mak/-mek) dinamik tuslab beruvchi funksiya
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
        'shakllar':
            'Ben ${cap(presBase)}um • Sen ${cap(presBase)}sun • O ${cap(presBase)}
Biz ${cap(presBase)}uz • Siz ${cap(presBase)}sunuz • Onlar ${cap(presBase)}lar'
      },
      {
        'zamon': 'Aniq oʻtgan zamon (Belirli geçmiş)',
        'shakllar':
            'Ben ${cap(pastBase)}m • Sen ${cap(pastBase)}n • O ${cap(pastBase)}
Biz ${cap(pastBase)}k • Siz ${cap(pastBase)}n${fw}z • Onlar ${cap(pastBase)}l${tw}r'
      },
      {
        'zamon': 'Kelasi zamon (Gelecek zaman)',
        'shakllar':
            'Ben ${cap(futStem)}$yBuf$futAcag${futV}m • Sen ${cap(futStem)}$yBuf${futAcak}s${futV}n • O ${cap(futStem)}$yBuf$futAcak
Biz ${cap(futStem)}$yBuf$futAcag${futV}z • Siz ${cap(futStem)}$yBuf${futAcak}s${futV}n${futV}z • Onlar ${cap(futStem)}$yBuf${futAcak}l${tw}r'
      },
      {
        'zamon': 'Eshitilgan oʻtgan zamon (-miş)',
        'shakllar':
            'Ben ${cap(misBase)}${fw}m • Sen ${cap(misBase)}s${fw}n • O ${cap(misBase)} • Onlar ${cap(misBase)}l${tw}r'
      },
      {
        'zamon': 'Boʻlishsiz / Inkor (Olumsuz)',
        'shakllar':
            'Hozirgi: ${cap(negPres)} • Oʻtgan: ${cap(negPast)} • Kelasi: ${cap(negFut)}'
      },
      {
        'zamon': 'Zarurat va Buyruq mayli',
        'shakllar':
            'Buyruq: ${cap(stem)}! • Zarurat: ${cap(stem)}$meli (kerak) • Istak: ${cap(futStem)}$yBuf${tw == "a" ? "alım" : "elim"}'
      },
    ];
  }

  Widget _ajratilganMatn(String matn, String qidiruv, TextStyle asosiyStyle,
      Color highlightColor) {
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
              backgroundColor: highlightColor,
              color: const Color(0xFFB71C1C),
              fontWeight: FontWeight.w800,
            ),
          ),
          TextSpan(text: matn.substring(index + normQidiruv.length)),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: _tanlanganTab == 0
          ? AppBar(
              backgroundColor: Colors.white,
              surfaceTintColor: Colors.white,
              elevation: 0,
              titleSpacing: 16,
              title: SizedBox(
                height: 44,
                child: TextField(
                  controller: _qidiruvController,
                  onChanged: (_) => _filtrlash(),
                  textInputAction: TextInputAction.search,
                  decoration: InputDecoration(
                    hintText:
                        'Soʻz yozing ($_jamiSozSoni ta soʻz ichidan)...',
                    hintStyle:
                        const TextStyle(fontSize: 14, color: Colors.grey),
                    prefixIcon:
                        const Icon(Icons.search, color: Color(0xFFE53935)),
                    suffixIcon: _qidiruvController.text.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.close, size: 20),
                            onPressed: () {
                              _qidiruvController.clear();
                              _filtrlash();
                            },
                          )
                        : null,
                    filled: true,
                    fillColor: const Color(0xFFF2F3F7),
                    contentPadding: const EdgeInsets.symmetric(vertical: 0),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
              ),
            )
          : AppBar(
              title: const Text(
                'Flashcards Yodlash',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              centerTitle: true,
              backgroundColor: Colors.white,
              surfaceTintColor: Colors.white,
              elevation: 0,
            ),
      body: _yuklanmoqda
          ? const Center(child: CircularProgressIndicator())
          : _tanlanganTab == 0
              ? _lugatBolimi(context)
              : FlashcardsBolimi(
                  sozlar: _filtrlanganSozlar,
                  guruhlar: _guruhlar,
                  tanlanganGuruh: _tanlanganGuruh,
                  onGuruhTanlandi: (yangiGuruh) {
                    _tanlanganGuruh = yangiGuruh;
                    _filtrlash();
                  },
                  onOvozliOqish: _ovozliOqish,
                ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tanlanganTab,
        onDestinationSelected: (index) {
          setState(() {
            _tanlanganTab = index;
          });
        },
        backgroundColor: Colors.white,
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.menu_book_outlined),
            selectedIcon: Icon(Icons.menu_book),
            label: 'Lugʻat',
          ),
          NavigationDestination(
            icon: Icon(Icons.style_outlined),
            selectedIcon: Icon(Icons.style),
            label: 'Flashcards',
          ),
        ],
      ),
    );
  }

  Widget _lugatBolimi(BuildContext context) {
    final qidiruvMatni = _qidiruvController.text;
    final normQidiruv = _normallashtir(qidiruvMatni);

    return Column(
      children: [
        Container(
          color: Colors.white,
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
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
                  selectedColor: const Color(0xFFE53935),
                  labelStyle: TextStyle(
                    color: tanlangan ? Colors.white : Colors.black87,
                    fontWeight:
                        tanlangan ? FontWeight.bold : FontWeight.normal,
                  ),
                  backgroundColor: const Color(0xFFF2F3F7),
                  side: BorderSide.none,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                  ),
                );
              },
            ),
          ),
        ),
        Expanded(
          child: _filtrlanganSozlar.isEmpty
              ? const Center(
                  child: Text(
                    'Bu soʻz topilmadi',
                    style: TextStyle(color: Colors.grey, fontSize: 16),
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.all(14),
                  itemCount: _filtrlanganSozlar.length,
                  itemBuilder: (context, index) {
                    final item = _filtrlanganSozlar[index];
                    final tr = item['turkcha']?.toString() ?? '';
                    final uz = item['ozbekcha']?.toString() ?? '';
                    final turkum = item['turkum']?.toString() ?? '';
                    final kopManoli = uz.contains('/');
                    final toliqMos = normQidiruv.isNotEmpty &&
                        (_normallashtir(tr) == normQidiruv ||
                            _normallashtir(uz) == normQidiruv);

                    return Card(
                      elevation: toliqMos ? 2 : 0,
                      color: toliqMos ? const Color(0xFFFFF8F8) : Colors.white,
                      margin: const EdgeInsets.only(bottom: 10),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                        side: BorderSide(
                          color: toliqMos
                              ? const Color(0xFFE53935)
                              : Colors.grey.shade200,
                          width: toliqMos ? 1.5 : 1,
                        ),
                      ),
                      child: ListTile(
                        contentPadding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 6),
                        title: Row(
                          children: [
                            Expanded(
                              child: _ajratilganMatn(
                                tr,
                                qidiruvMatni,
                                const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 18,
                                  color: Color(0xFF1E2229),
                                ),
                                const Color(0xFFFFCDD2),
                              ),
                            ),
                            if (toliqMos)
                              Container(
                                margin: const EdgeInsets.only(left: 8),
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 8, vertical: 2),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFE53935),
                                  borderRadius: BorderRadius.circular(8),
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
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const SizedBox(height: 4),
                            _ajratilganMatn(
                              uz,
                              qidiruvMatni,
                              const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w500,
                                color: Color(0xFF374151),
                              ),
                              const Color(0xFFFFCDD2),
                            ),
                            const SizedBox(height: 6),
                            Wrap(
                              spacing: 6,
                              runSpacing: 4,
                              children: [
                                if (kopManoli)
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 8, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFFFF3E0),
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Text(
                                      '${uz.split('/').length} xil maʼno',
                                      style: const TextStyle(
                                        fontSize: 11,
                                        color: Color(0xFFE65100),
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                if (item['guruh'] != null)
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 8, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFFFEBEE),
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Text(
                                      item['guruh'],
                                      style: const TextStyle(
                                        fontSize: 11,
                                        color: Color(0xFFD32F2F),
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                if (turkum.isNotEmpty)
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 8, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFE8F0FE),
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Text(
                                      turkum,
                                      style: const TextStyle(
                                        fontSize: 11,
                                        color: Color(0xFF1967D2),
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ],
                        ),
                        trailing: IconButton.filledTonal(
                          icon: const Icon(Icons.volume_up_rounded,
                              color: Color(0xFFE53935)),
                          style: IconButton.styleFrom(
                            backgroundColor: const Color(0xFFFFEBEE),
                          ),
                          onPressed: () => _ovozliOqish(tr),
                        ),
                        onTap: () => _sozTafsilotlariSahifasi(context, item),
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

    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (ctx) => Scaffold(
          backgroundColor: const Color(0xFFF6F7FB),
          appBar: AppBar(
            title: const Text(
              'Soʻz tahlili',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            backgroundColor: Colors.white,
            surfaceTintColor: Colors.white,
            elevation: 0,
          ),
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 1. So'z va uning barcha ma'nolari (Yüz -> 100 / Chehra / Suzish)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: Colors.grey.shade200),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              turkcha,
                              style: const TextStyle(
                                fontSize: 28,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF1E2229),
                              ),
                            ),
                          ),
                          IconButton.filled(
                            onPressed: () => _ovozliOqish(turkcha),
                            icon:
                                const Icon(Icons.volume_up_rounded, size: 26),
                            style: IconButton.styleFrom(
                              backgroundColor: const Color(0xFFE53935),
                              padding: const EdgeInsets.all(12),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Text(
                        manolarRoyxati.length > 1
                            ? 'Barcha maʼnolari (${manolarRoyxati.length} xil):'
                            : 'Maʼnosi:',
                        style: const TextStyle(
                          fontSize: 13,
                          color: Colors.grey,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        ozbekcha,
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF2E7D32),
                        ),
                      ),
                      if (manolarRoyxati.length > 1) ...[
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: List.generate(manolarRoyxati.length, (i) {
                            return Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 12, vertical: 6),
                              decoration: BoxDecoration(
                                color: const Color(0xFFE8F5E9),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                    color: const Color(0xFFA5D6A7)),
                              ),
                              child: Text(
                                '${i + 1}. ${manolarRoyxati[i]}',
                                style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  color: Color(0xFF1B5E20),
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

                // 2. Grammatik tahlil
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: Colors.grey.shade200),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Row(
                        children: [
                          Icon(Icons.account_tree_outlined,
                              color: Color(0xFF1967D2), size: 20),
                          SizedBox(width: 8),
                          Text(
                            'Grammatik tahlil',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF1E2229),
                            ),
                          ),
                        ],
                      ),
                      const Divider(height: 22),
                      _grammatikaQatori('Soʻz turkumi:', turkum),
                      if (zamon.isNotEmpty) ...[
                        const SizedBox(height: 10),
                        _grammatikaQatori('Zamon / Shakl:', zamon),
                      ],
                      if (guruh.isNotEmpty) ...[
                        const SizedBox(height: 10),
                        _grammatikaQatori('Mavzu guruhi:', guruh),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 14),

                // 3. Gap tarkibida qo'llanilishi
                if (misolTr.isNotEmpty)
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: Colors.grey.shade200),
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
                                    color: Color(0xFFE53935), size: 22),
                                SizedBox(width: 6),
                                Text(
                                  'Gap tarkibida qoʻllanilishi',
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                    color: Color(0xFF1E2229),
                                  ),
                                ),
                              ],
                            ),
                            IconButton.filledTonal(
                              onPressed: () => _ovozliOqish(misolTr),
                              icon: const Icon(Icons.volume_up_rounded,
                                  size: 20, color: Color(0xFFE53935)),
                              style: IconButton.styleFrom(
                                backgroundColor: const Color(0xFFFFEBEE),
                              ),
                              tooltip: 'Gapni tinglash',
                            ),
                          ],
                        ),
                        const Divider(height: 20),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF8F9FC),
                            borderRadius: BorderRadius.circular(14),
                            border: const Border(
                              left: BorderSide(
                                  color: Color(0xFFE53935), width: 4),
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                misolTr,
                                style: const TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.w600,
                                  color: Color(0xFF1E2229),
                                ),
                              ),
                              if (misolUz.isNotEmpty) ...[
                                const SizedBox(height: 6),
                                Text(
                                  misolUz,
                                  style: const TextStyle(
                                    fontSize: 15,
                                    color: Color(0xFF5A616E),
                                    fontStyle: FontStyle.italic,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),

                // 4. Agar so'z fe'l bo'lsa, dinamik tuslanish jadvali
                if (tuslanishlar.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: Colors.grey.shade200),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Row(
                          children: [
                            Icon(Icons.table_chart_outlined,
                                color: Color(0xFF7B1FA2), size: 20),
                            SizedBox(width: 8),
                            Text(
                              'Feʼlning zamonlarda tuslanishi',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF1E2229),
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
                                  color: const Color(0xFFF9F6FC),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      t['zamon'] ?? '',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 13,
                                        color: Color(0xFF6A1B9A),
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      t['shakllar'] ?? '',
                                      style: const TextStyle(
                                        fontSize: 14,
                                        height: 1.4,
                                        color: Color(0xFF1E2229),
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

                // 5. O'xshash so'zlar tavsiyasi
                if (oxshashSozlar.isNotEmpty) ...[
                  const Row(
                    children: [
                      Icon(Icons.auto_awesome,
                          color: Color(0xFFF57C00), size: 20),
                      SizedBox(width: 8),
                      Text(
                        'Shunga oʻxshash soʻzlar (Tavsiya)',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF1E2229),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  ...oxshashSozlar.map((oxshash) {
                    return Card(
                      elevation: 0,
                      color: Colors.white,
                      margin: const EdgeInsets.only(bottom: 8),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                        side: BorderSide(color: Colors.grey.shade200),
                      ),
                      child: ListTile(
                        title: Text(
                          oxshash['turkcha'] ?? '',
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                          ),
                        ),
                        subtitle: Text(
                          '${oxshash['ozbekcha'] ?? ''}  •  ${oxshash['turkum'] ?? ''}',
                          style: const TextStyle(fontSize: 14),
                        ),
                        trailing: const Icon(Icons.arrow_forward_ios_rounded,
                            size: 16, color: Colors.grey),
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
        ),
      ),
    );
  }

  Widget _grammatikaQatori(String sarlavha, String qiymat) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 120,
          child: Text(
            sarlavha,
            style: const TextStyle(
              color: Colors.grey,
              fontSize: 14,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
        Expanded(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: const Color(0xFFF2F4F8),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              qiymat,
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 14,
                color: Color(0xFF1E2229),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class FlashcardsBolimi extends StatefulWidget {
  final List<Map<String, dynamic>> sozlar;
  final List<String> guruhlar;
  final String tanlanganGuruh;
  final ValueChanged<String> onGuruhTanlandi;
  final Function(String) onOvozliOqish;

  const FlashcardsBolimi({
    super.key,
    required this.sozlar,
    required this.guruhlar,
    required this.tanlanganGuruh,
    required this.onGuruhTanlandi,
    required this.onOvozliOqish,
  });

  @override
  State<FlashcardsBolimi> createState() => _FlashcardsBolimiState();
}

class _FlashcardsBolimiState extends State<FlashcardsBolimi> {
  int _hozirgiIndex = 0;
  bool _orqaTomon = false;

  @override
  void didUpdateWidget(covariant FlashcardsBolimi oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.tanlanganGuruh != widget.tanlanganGuruh) {
      setState(() {
        _hozirgiIndex = 0;
        _orqaTomon = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final xavfsizIndex = widget.sozlar.isEmpty
        ? 0
        : _hozirgiIndex.clamp(0, widget.sozlar.length - 1);

    return Column(
      children: [
        Container(
          color: Colors.white,
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 16),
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
                  selectedColor: const Color(0xFFE53935),
                  labelStyle: TextStyle(
                    color: tanlangan ? Colors.white : Colors.black87,
                    fontWeight:
                        tanlangan ? FontWeight.bold : FontWeight.normal,
                  ),
                  backgroundColor: const Color(0xFFF2F3F7),
                  side: BorderSide.none,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                  ),
                );
              },
            ),
          ),
        ),
        if (widget.sozlar.isEmpty)
          const Expanded(
            child: Center(child: Text('Kartochkalar uchun soʻzlar yoʻq')),
          )
        else
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(24.0),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    '${xavfsizIndex + 1} / ${widget.sozlar.length}',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: Colors.grey,
                    ),
                  ),
                  const SizedBox(height: 16),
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
                                    const Color(0xFF1E293B),
                                    const Color(0xFF334155)
                                  ]
                                : [
                                    const Color(0xFFE53935),
                                    const Color(0xFFC62828)
                                  ],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                          borderRadius: BorderRadius.circular(28),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withOpacity(0.12),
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
                                  horizontal: 12, vertical: 4),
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
                                    color: Colors.white, fontSize: 13),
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
                                fontSize: _orqaTomon ? 24 : 32,
                                fontWeight: FontWeight.bold,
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
                                  color: Colors.white.withOpacity(0.9),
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
                                foregroundColor: const Color(0xFFE53935),
                              ),
                            ),
                            const SizedBox(height: 12),
                            Text(
                              'Agʻdarish uchun kartochkani bosing',
                              style: TextStyle(
                                color: Colors.white.withOpacity(0.7),
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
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
                          backgroundColor: const Color(0xFFE53935),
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
