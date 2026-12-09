import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

// ---------------- 6 color themes ----------------

class Pal {
  final String name;
  final bool dark;
  final Color bg1, bg2, key, text, muted, accent, op;
  const Pal(this.name, this.dark, this.bg1, this.bg2, this.key, this.text,
      this.muted, this.accent, this.op);
}

const pals = <Pal>[
  Pal('Nova Night', true, Color(0xFF090D1B), Color(0xFF1B2748), Color(0xFF1A2742),
      Color(0xFFF3F6FF), Color(0xFF8490AD), Color(0xFF54DFFF), Color(0xFF8C72FF)),
  Pal('Sunset Glow', true, Color(0xFF2A0E26), Color(0xFF6B1F3F), Color(0xFF3B1634),
      Color(0xFFFFF1EC), Color(0xFFC79AA8), Color(0xFFFF9A5A), Color(0xFFFF4D79)),
  Pal('Forest Mint', true, Color(0xFF04201A), Color(0xFF0F4535), Color(0xFF123A2E),
      Color(0xFFEAFFF6), Color(0xFF8DBFAA), Color(0xFF5EEAA8), Color(0xFF2DD4BF)),
  Pal('Royal Gold', true, Color(0xFF150B33), Color(0xFF3A1F7A), Color(0xFF2A1A58),
      Color(0xFFF6F0FF), Color(0xFFB4A5DB), Color(0xFFFFC857), Color(0xFFB388FF)),
  Pal('Ocean Breeze', false, Color(0xFFEAF5FF), Color(0xFFB9DBFF), Color(0xFFFFFFFF),
      Color(0xFF0B2545), Color(0xFF5B7394), Color(0xFF0077FF), Color(0xFF00B4D8)),
  Pal('Rose Blush', false, Color(0xFFFFF3F7), Color(0xFFFFCFE0), Color(0xFFFFFFFF),
      Color(0xFF4A1230), Color(0xFF9C6B80), Color(0xFFE11D74), Color(0xFFFF7A9C)),
];

// ---------------- Calculator engine (no eval) ----------------

class Calc {
  final String s;
  final bool rad;
  int i = 0;
  Calc(this.s, this.rad);

  static double eval(String src, bool rad) {
    var t = src.replaceAll('−', '-').replaceAll(' ', '');
    final open = '('.allMatches(t).length - ')'.allMatches(t).length;
    if (open > 0) t += ')' * open;
    final c = Calc(t, rad);
    final v = c._expr();
    if (c.i != t.length) throw const FormatException('syntax');
    if (v.isNaN || v.isInfinite) throw const FormatException('math');
    return v.abs() < 1e-12 ? 0 : v;
  }

  bool _eat(String ch) {
    if (i < s.length && s[i] == ch) {
      i++;
      return true;
    }
    return false;
  }

  double _expr() {
    var v = _term();
    while (true) {
      if (_eat('+')) {
        v += _term();
      } else if (_eat('-')) {
        v -= _term();
      } else {
        return v;
      }
    }
  }

  double _term() {
    var v = _unary();
    while (true) {
      if (_eat('×')) {
        v *= _unary();
      } else if (_eat('÷')) {
        final d = _unary();
        if (d == 0) throw const FormatException('div0');
        v /= d;
      } else {
        return v;
      }
    }
  }

  double _unary() {
    if (_eat('-')) return -_unary();
    if (_eat('+')) return _unary();
    return _pow();
  }

  double _pow() {
    final b = _post();
    if (_eat('^')) return math.pow(b, _unary()).toDouble();
    return b;
  }

  double _post() {
    var v = _prim();
    while (true) {
      if (_eat('%')) {
        v /= 100;
      } else if (_eat('!')) {
        if (v < 0 || v != v.floorToDouble() || v > 170) {
          throw const FormatException('fact');
        }
        var r = 1.0;
        for (var k = 2; k <= v; k++) {
          r *= k;
        }
        v = r;
      } else {
        return v;
      }
    }
  }

  double _prim() {
    if (_eat('(')) {
      final v = _expr();
      if (!_eat(')')) throw const FormatException('paren');
      return v;
    }
    if (_eat('π')) return math.pi;
    if (_eat('e')) return math.e;
    for (final f in const ['sin', 'cos', 'tan', 'ln', 'log', '√']) {
      if (s.startsWith(f, i)) {
        i += f.length;
        if (!_eat('(')) throw const FormatException('syntax');
        final a = _expr();
        if (!_eat(')')) throw const FormatException('paren');
        final x = rad ? a : a * math.pi / 180;
        switch (f) {
          case 'sin':
            return math.sin(x);
          case 'cos':
            return math.cos(x);
          case 'tan':
            return math.tan(x);
          case 'ln':
            if (a <= 0) throw const FormatException('math');
            return math.log(a);
          case 'log':
            if (a <= 0) throw const FormatException('math');
            return math.log(a) / math.ln10;
          default:
            if (a < 0) throw const FormatException('math');
            return math.sqrt(a);
        }
      }
    }
    final st = i;
    while (i < s.length && '0123456789.'.contains(s[i])) {
      i++;
    }
    if (st == i) throw const FormatException('syntax');
    return double.parse(s.substring(st, i));
  }
}

String fmt(double v) {
  if (v.abs() < 1e-12) v = 0;
  if (v == v.roundToDouble() && v.abs() < 1e15) return v.toInt().toString();
  return double.parse(v.toStringAsPrecision(12)).toString();
}

// ---------------- App ----------------

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();
  runApp(NovaApp(prefs: prefs));
}

class NovaApp extends StatefulWidget {
  final SharedPreferences prefs;
  const NovaApp({super.key, required this.prefs});
  @override
  State<NovaApp> createState() => _NovaAppState();
}

class _NovaAppState extends State<NovaApp> {
  late int _t;

  @override
  void initState() {
    super.initState();
    final v = widget.prefs.getInt('theme') ?? 0;
    _t = (v >= 0 && v < pals.length) ? v : 0;
  }

  void _setTheme(int i) {
    setState(() => _t = i);
    widget.prefs.setInt('theme', i);
  }

  @override
  Widget build(BuildContext context) {
    final p = pals[_t];
    return MaterialApp(
      title: 'NovaCalc',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        brightness: p.dark ? Brightness.dark : Brightness.light,
        colorSchemeSeed: p.accent,
      ),
      home: CalcPage(
          pal: p, themeIndex: _t, onTheme: _setTheme, prefs: widget.prefs),
    );
  }
}

class CalcPage extends StatefulWidget {
  final Pal pal;
  final int themeIndex;
  final ValueChanged<int> onTheme;
  final SharedPreferences prefs;
  const CalcPage(
      {super.key,
      required this.pal,
      required this.themeIndex,
      required this.onTheme,
      required this.prefs});
  @override
  State<CalcPage> createState() => _CalcPageState();
}

class _CalcPageState extends State<CalcPage> {
  static const _ops = ['+', '−', '×', '÷', '^'];
  static const _fns = ['sin', 'cos', 'tan', 'ln', 'log', '√'];
  static const _sciRows = [
    ['sin', 'cos', 'tan', '√'],
    ['ln', 'log', '^', '!'],
    ['π', 'e', '(', ')'],
  ];
  static const _stdRows = [
    ['AC', '⌫', '%', '÷'],
    ['7', '8', '9', '×'],
    ['4', '5', '6', '−'],
    ['1', '2', '3', '+'],
    ['±', '0', '.', '='],
  ];

  String _expr = '', _result = '0';
  bool _rad = false, _sci = false, _done = false, _err = false;
  double _mem = 0;
  late final List<String> _hist =
      List<String>.of(widget.prefs.getStringList('hist') ?? <String>[]);

  void _press(String k) {
    HapticFeedback.selectionClick();
    setState(() {
      if (_err) {
        _err = false;
        _result = '0';
      }
      switch (k) {
        case 'AC':
          _expr = '';
          _done = false;
          break;
        case '⌫':
          if (_expr.isNotEmpty) {
            final m = RegExp(r'(sin\(|cos\(|tan\(|ln\(|log\(|√\()$')
                .firstMatch(_expr);
            _expr = _expr.substring(0, m != null ? m.start : _expr.length - 1);
          }
          _done = false;
          break;
        case '=':
          _equals();
          return;
        case '±':
          if (_expr.isEmpty) {
            _expr = '−';
          } else if (_expr.startsWith('−(') && _expr.endsWith(')')) {
            _expr = _expr.substring(2, _expr.length - 1);
          } else {
            _expr = '−($_expr)';
          }
          break;
        case 'MC':
          _mem = 0;
          return;
        case 'MR':
          _insert(fmt(_mem));
          break;
        case 'M+':
        case 'M−':
          try {
            final v = Calc.eval(_expr, _rad);
            _mem += k == 'M+' ? v : -v;
          } catch (_) {}
          return;
        default:
          _insert(k);
      }
      _live();
    });
  }

  void _insert(String k) {
    final isOp = _ops.contains(k);
    final isPost = k == '!' || k == '%';
    if (_done) {
      if (!isOp && !isPost) _expr = '';
      _done = false;
    }
    if (_fns.contains(k)) k = '$k(';
    if (isOp) {
      if (_expr.isEmpty) {
        if (k == '−') _expr = '−';
        return;
      }
      final last = _expr[_expr.length - 1];
      if (_ops.contains(last)) {
        _expr = _expr.substring(0, _expr.length - 1);
      } else if (last == '(' && k != '−') {
        return;
      }
    }
    if (isPost &&
        (_expr.isEmpty ||
            _ops.contains(_expr[_expr.length - 1]) ||
            _expr.endsWith('('))) {
      return;
    }
    if (k == '.') {
      final cur = RegExp(r'[0-9.]*$').firstMatch(_expr)!.group(0)!;
      if (cur.contains('.')) return;
      if (cur.isEmpty) k = '0.';
    }
    _expr += k;
  }

  void _live() {
    if (_expr.isEmpty) {
      _result = '0';
      return;
    }
    try {
      _result = fmt(Calc.eval(_expr, _rad));
    } catch (_) {
      // Adhoora expression: pichla result dikhta rehta hai.
    }
  }

  void _equals() {
    if (_expr.isEmpty) return;
    try {
      final r = fmt(Calc.eval(_expr, _rad));
      _hist.insert(0, '$_expr\t$r');
      if (_hist.length > 50) _hist.removeLast();
      widget.prefs.setStringList('hist', _hist);
      _expr = r;
      _result = r;
      _done = true;
    } catch (_) {
      _result = 'Error';
      _err = true;
    }
  }

  // ---------- UI ----------

  Widget _chip(String text, bool on, VoidCallback f) {
    final p = widget.pal;
    return GestureDetector(
      onTap: f,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: on ? p.accent.withValues(alpha: 0.2) : Colors.transparent,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: on ? p.accent : p.muted.withValues(alpha: 0.4)),
        ),
        child: Text(text,
            style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                letterSpacing: 1,
                color: on ? p.accent : p.muted)),
      ),
    );
  }

  Widget _btn(String k) {
    final p = widget.pal;
    final isEq = k == '=';
    final isOp = const ['÷', '×', '−', '+'].contains(k);
    final isUtil = const ['AC', '⌫', '%'].contains(k);
    final isNum = RegExp(r'^[0-9.±]$').hasMatch(k);
    Color fg = p.text;
    Color? bg = p.key;
    Gradient? grad;
    var size = 28.0;
    if (isEq) {
      grad = LinearGradient(colors: [p.accent, p.op]);
      fg = ThemeData.estimateBrightnessForColor(p.accent) == Brightness.dark
          ? Colors.white
          : Colors.black;
      bg = null;
    } else if (isOp) {
      bg = p.op.withValues(alpha: 0.2);
      fg = p.op;
      size = 30;
    } else if (isUtil) {
      fg = p.accent;
    } else if (!isNum) {
      fg = p.muted == p.text ? p.text : p.text.withValues(alpha: 0.85);
      size = 19;
    }
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.all(5),
        child: Material(
          type: MaterialType.transparency,
          child: Ink(
            decoration: BoxDecoration(
              color: bg,
              gradient: grad,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: p.text.withValues(alpha: 0.07)),
              boxShadow: isEq
                  ? [BoxShadow(color: p.accent.withValues(alpha: 0.35), blurRadius: 18)]
                  : null,
            ),
            child: InkWell(
              borderRadius: BorderRadius.circular(24),
              onTap: () => _press(k),
              child: Center(
                child: k == '⌫'
                    ? Icon(Icons.backspace_outlined, color: fg, size: 24)
                    : Text(k,
                        style: TextStyle(
                            fontSize: size,
                            fontWeight: FontWeight.w600,
                            color: fg)),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _memKey(String k) {
    final p = widget.pal;
    return Expanded(
      child: TextButton(
        onPressed: () => _press(k),
        child: Text(k,
            style: TextStyle(
                color: p.muted, fontWeight: FontWeight.w800, fontSize: 14)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.pal;
    final rows = [if (_sci) ..._sciRows, ..._stdRows];
    final bar = p.dark ? Brightness.light : Brightness.dark;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: bar,
        systemNavigationBarColor: Colors.transparent,
        systemNavigationBarIconBrightness: bar,
      ),
      child: Scaffold(
        body: AnimatedContainer(
          duration: const Duration(milliseconds: 400),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [p.bg1, p.bg2],
            ),
          ),
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 8, 14, 10),
              child: Column(children: [
                Row(children: [
                  Container(
                    width: 38,
                    height: 38,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(colors: [p.accent, p.op]),
                      borderRadius: BorderRadius.circular(13),
                    ),
                    child: const Text('N',
                        style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w900,
                            color: Colors.white)),
                  ),
                  const SizedBox(width: 10),
                  Text('NovaCalc',
                      style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1,
                          color: p.text)),
                  const Spacer(),
                  IconButton(
                    tooltip: 'History',
                    icon: Icon(Icons.history, color: p.text),
                    onPressed: _showHistory,
                  ),
                  IconButton(
                    tooltip: 'Themes',
                    icon: Icon(Icons.palette_outlined, color: p.text),
                    onPressed: _showThemes,
                  ),
                ]),
                const SizedBox(height: 8),
                Expanded(
                  flex: 3,
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.fromLTRB(18, 14, 18, 14),
                    decoration: BoxDecoration(
                      color: p.key.withValues(alpha: p.dark ? 0.55 : 0.8),
                      borderRadius: BorderRadius.circular(28),
                      border: Border.all(color: p.text.withValues(alpha: 0.08)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(children: [
                          _chip('SCI', _sci, () => setState(() => _sci = !_sci)),
                          const SizedBox(width: 8),
                          _chip(_rad ? 'RAD' : 'DEG', true, () {
                            setState(() {
                              _rad = !_rad;
                              _live();
                            });
                          }),
                          const Spacer(),
                          if (_mem != 0)
                            Text('M',
                                style: TextStyle(
                                    color: p.accent,
                                    fontWeight: FontWeight.w900)),
                        ]),
                        const Spacer(),
                        SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          reverse: true,
                          child: Text(_expr.isEmpty ? '0' : _expr,
                              style: TextStyle(fontSize: 24, color: p.muted)),
                        ),
                        const SizedBox(height: 4),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerRight,
                          child: Text(_result,
                              style: TextStyle(
                                  fontSize: 58,
                                  fontWeight: FontWeight.w700,
                                  color: _err ? Colors.redAccent : p.text)),
                        ),
                      ],
                    ),
                  ),
                ),
                SizedBox(
                  height: 38,
                  child: Row(children: [
                    _memKey('MC'),
                    _memKey('MR'),
                    _memKey('M+'),
                    _memKey('M−'),
                  ]),
                ),
                Expanded(
                  flex: _sci ? 8 : 6,
                  child: Column(children: [
                    for (final r in rows)
                      Expanded(child: Row(children: [for (final k in r) _btn(k)])),
                  ]),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }

  // ---------- Sheets ----------

  Widget _sheet(String title, Widget child, {Widget? trailing}) {
    final p = widget.pal;
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 24),
      decoration: BoxDecoration(
        color: p.dark ? Color.lerp(p.bg1, p.bg2, 0.3) : Colors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: SafeArea(
        top: false,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                  color: p.muted.withValues(alpha: 0.5),
                  borderRadius: BorderRadius.circular(2))),
          const SizedBox(height: 14),
          Row(children: [
            Expanded(
              child: Text(title,
                  style: TextStyle(
                      fontSize: 20, fontWeight: FontWeight.w800, color: p.text)),
            ),
            if (trailing != null) trailing,
          ]),
          const SizedBox(height: 12),
          child,
        ]),
      ),
    );
  }

  void _showThemes() {
    final cur = widget.themeIndex;
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => _sheet(
        'Choose theme',
        GridView.count(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisCount: 2,
          mainAxisSpacing: 12,
          crossAxisSpacing: 12,
          childAspectRatio: 1.6,
          children: [
            for (var i = 0; i < pals.length; i++)
              GestureDetector(
                onTap: () {
                  widget.onTheme(i);
                  Navigator.pop(ctx);
                },
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [pals[i].bg1, pals[i].bg2]),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: i == cur ? pals[i].accent : pals[i].text.withValues(alpha: 0.12),
                      width: i == cur ? 2.5 : 1,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(children: [
                        for (final c in [pals[i].key, pals[i].accent, pals[i].op])
                          Container(
                            width: 18,
                            height: 18,
                            margin: const EdgeInsets.only(right: 6),
                            decoration: BoxDecoration(
                                color: c,
                                shape: BoxShape.circle,
                                border: Border.all(
                                    color: pals[i].text.withValues(alpha: 0.3))),
                          ),
                        const Spacer(),
                        if (i == cur)
                          Icon(Icons.check_circle, size: 20, color: pals[i].accent),
                      ]),
                      const Spacer(),
                      Text(pals[i].name,
                          style: TextStyle(
                              fontWeight: FontWeight.w800,
                              color: pals[i].text)),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  void _showHistory() {
    final p = widget.pal;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => _sheet(
        'History',
        ConstrainedBox(
          constraints: BoxConstraints(
              maxHeight: MediaQuery.of(context).size.height * 0.55),
          child: _hist.isEmpty
              ? Padding(
                  padding: const EdgeInsets.symmetric(vertical: 36),
                  child: Text('Your calculations will appear here.',
                      style: TextStyle(color: p.muted)),
                )
              : ListView(
                  shrinkWrap: true,
                  children: [
                    for (final h in _hist)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(h.split('\t').first,
                            style: TextStyle(color: p.muted)),
                        subtitle: Text('= ${h.split('\t').last}',
                            style: TextStyle(
                                fontSize: 22,
                                fontWeight: FontWeight.w800,
                                color: p.text)),
                        onTap: () {
                          setState(() {
                            _expr = h.split('\t').first;
                            _done = false;
                            _live();
                          });
                          Navigator.pop(ctx);
                        },
                      ),
                  ],
                ),
        ),
        trailing: TextButton(
          onPressed: () {
            setState(() => _hist.clear());
            widget.prefs.setStringList('hist', _hist);
            Navigator.pop(ctx);
          },
          child: const Text('Clear all'),
        ),
      ),
    );
  }
}
