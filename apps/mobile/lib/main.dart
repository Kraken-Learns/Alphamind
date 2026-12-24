import 'dart:convert';
// Flutter 3.50 deprecates this compatibility library; material_ui is not yet
// available as a pub dependency in this app. Keep the stable SDK import for now.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'config.dart';

const _bg = Color(0xFF0A1119);
const _panel = Color(0xFF121F2B);
const _mint = Color(0xFF62D6A6);
const _muted = Colors.white60;

void main() => runApp(const AlphaMindApp());

class AlphaMindApp extends StatelessWidget {
  const AlphaMindApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'AlphaMind',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      brightness: Brightness.dark,
      colorScheme: ColorScheme.fromSeed(seedColor: _mint, brightness: Brightness.dark),
      scaffoldBackgroundColor: _bg,
      useMaterial3: true,
    ),
    home: const DashboardPage(),
  );
}

class Signal {
  final String ticker, company, market, direction, horizon, summary, status;
  final int score;
  Signal.fromJson(Map<String, dynamic> j)
      : ticker = j['ticker'] ?? '',
        company = j['company'] ?? j['ticker'] ?? '',
        market = j['market'] ?? 'US',
        direction = j['direction'] ?? 'neutral',
        horizon = j['horizon'] ?? 'swing',
        summary = j['summary'] ?? 'Demo signal; no live evidence attached.',
        status = j['status'] ?? 'DEMO',
        score = (j['score'] as num?)?.round() ?? 50;
}

class DashboardPage extends StatefulWidget {
  const DashboardPage({super.key});
  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
  List<Signal> signals = [];
  bool loading = true;
  String? error;

  @override
  void initState() { super.initState(); loadSignals(); }

  Future<void> loadSignals() async {
    try {
      final response = await http.get(Uri.parse('${AppConfig.apiBaseUrl}/api/v1/signals'));
      if (response.statusCode != 200) throw Exception('API ${response.statusCode}');
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      final items = (data['signals'] as List)
          .map((e) => Signal.fromJson(e as Map<String, dynamic>)).toList();
      if (mounted) setState(() { signals = items; loading = false; error = null; });
    } catch (e) {
      if (mounted) setState(() { loading = false; error = e.toString(); });
    }
  }

  Color directionColor(String d) => d == 'bullish' ? _mint
      : d == 'bearish' ? const Color(0xFFFF7777) : const Color(0xFFFFC66D);

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('AlphaMind', style: TextStyle(fontWeight: FontWeight.bold)),
      actions: [IconButton(onPressed: loadSignals, icon: const Icon(Icons.refresh)),
        const Padding(padding: EdgeInsets.only(right: 16), child: Icon(Icons.account_circle_outlined))],
    ),
    body: RefreshIndicator(
      onRefresh: () async { await loadSignals(); },
      child: ListView(key: const Key('dashboard-scroll'), padding: const EdgeInsets.all(16), children: [
        const Text('MARKET INTELLIGENCE', style: TextStyle(letterSpacing: 2, color: _muted, fontSize: 11)),
        const SizedBox(height: 8),
        const Text('Your market, understood.', style: TextStyle(fontSize: 27, fontWeight: FontWeight.bold)),
        const SizedBox(height: 16),
        const _DemoBanner(),
        const SizedBox(height: 16),
        const _LiveScannerPanel(),
        const SizedBox(height: 16),
        const _FundamentalsPanel(),
        const SizedBox(height: 16),
        const _AccountWatchlistPanel(),
        const SizedBox(height: 16),
        const _MarketAnalysisPanel(),
        const SizedBox(height: 16),
        const _BacktestPanel(),
        const SizedBox(height: 20),
        const Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Text('Example signals', style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold)),
          Text('DEMO', style: TextStyle(color: Color(0xFFFFC66D), letterSpacing: 1.2)),
        ]),
        const SizedBox(height: 12),
        if (loading) const Center(child: Padding(padding: EdgeInsets.all(24), child: CircularProgressIndicator())),
        if (error != null) Card(color: _panel, child: Padding(
          padding: const EdgeInsets.all(16), child: Text('Demo feed unavailable: $error'))),
        ...signals.map((s) => _SignalCard(signal: s, color: directionColor(s.direction))),
        const SizedBox(height: 24),
        const Text('Research tools, not personalised investment advice.',
          style: TextStyle(color: Colors.white54, fontSize: 12)),
      ]),
    ),
    bottomNavigationBar: NavigationBar(
      selectedIndex: 0,
      destinations: const [
        NavigationDestination(icon: Icon(Icons.dashboard_outlined), label: 'Markets'),
        NavigationDestination(icon: Icon(Icons.search), label: 'Discover'),
        NavigationDestination(icon: Icon(Icons.bookmark_border), label: 'Watchlist'),
        NavigationDestination(icon: Icon(Icons.insights), label: 'Research'),
      ],
    ),
  );
}

class _DemoBanner extends StatelessWidget {
  const _DemoBanner();
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(color: const Color(0xFF392D18), borderRadius: BorderRadius.circular(12),
      border: Border.all(color: const Color(0xFF8E6A2F))),
    child: const Row(children: [
      Icon(Icons.info_outline, color: Color(0xFFFFC66D)), SizedBox(width: 10),
      Expanded(child: Text('DEMO FEED BELOW — Synthetic examples are not live market signals.',
        style: TextStyle(color: Color(0xFFFFD99A), fontSize: 12))),
    ]),
  );
}

class _LiveScannerPanel extends StatefulWidget {
  const _LiveScannerPanel();
  @override
  State<_LiveScannerPanel> createState() => _LiveScannerPanelState();
}

class _LiveScannerPanelState extends State<_LiveScannerPanel> {
  final _tickers = TextEditingController(text: 'AAPL,MSFT');
  String _horizon = 'swing';
  bool _busy = false;
  String? _error;
  List<Map<String, dynamic>> _results = [];
  List<dynamic> _failures = [];
  String? _retrievedAt;

  Future<void> _scan() async {
    final symbols = _tickers.text.trim().toUpperCase();
    if (symbols.isEmpty) {
      setState(() => _error = 'Enter at least one US ticker.');
      return;
    }
    setState(() { _busy = true; _error = null; _results = []; _failures = []; });
    try {
      final uri = Uri.parse('${AppConfig.apiBaseUrl}/api/v1/market/scan')
          .replace(queryParameters: {'tickers': symbols, 'horizon': _horizon});
      final response = await http.get(uri).timeout(const Duration(seconds: 45));
      final body = jsonDecode(response.body) as Map<String, dynamic>;
      if (response.statusCode != 200) throw Exception(body['detail'] ?? 'Scan failed (${response.statusCode})');
      final rows = (body['results'] as List? ?? [])
          .map((e) => Map<String, dynamic>.from(e as Map)).toList();
      if (mounted) {
        setState(() {
        _results = rows;
        _failures = body['failures'] as List? ?? [];
        final firstData = rows.isNotEmpty ? rows.first['data'] : null;
        _retrievedAt = firstData is Map ? firstData['retrieved_at']?.toString() : null;
        if (rows.isEmpty) _error = 'No symbols could be analysed. Check the ticker symbols and data provider.';
        });
      }
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Color _color(String direction) => direction == 'bullish' ? _mint
      : direction == 'bearish' ? const Color(0xFFFF7777) : const Color(0xFFFFC66D);

  @override
  void dispose() { _tickers.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) => Card(
    color: _panel,
    child: Padding(padding: const EdgeInsets.all(16), child: Column(
      crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const Expanded(child: Text('LIVE US STOCK SCANNER',
            style: TextStyle(fontSize: 11, letterSpacing: 1.5, color: _muted))),
          Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(color: const Color(0xFF17382F), borderRadius: BorderRadius.circular(20)),
            child: const Text('TWELVE DATA', style: TextStyle(fontSize: 9, color: _mint, letterSpacing: 1))),
        ]),
        const SizedBox(height: 8),
        const Text('Find the strongest technical setups',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        const SizedBox(height: 6),
        const Text('Scan up to 10 US-listed tickers. Results are technical heuristics, not forecasts.',
          style: TextStyle(color: _muted, fontSize: 12)),
        const SizedBox(height: 14),
        TextField(controller: _tickers, textCapitalization: TextCapitalization.characters,
          decoration: const InputDecoration(labelText: 'Ticker symbols', hintText: 'AAPL,MSFT,NVDA',
            helperText: 'Comma-separated · maximum 10', border: OutlineInputBorder(), isDense: true)),
        const SizedBox(height: 10),
        Row(children: [
          Expanded(child: SegmentedButton<String>(
            segments: const [
              ButtonSegment(value: 'intraday', label: Text('Intraday')),
              ButtonSegment(value: 'swing', label: Text('Swing')),
            ],
            selected: {_horizon},
            onSelectionChanged: (v) => setState(() => _horizon = v.first),
          )),
          const SizedBox(width: 8),
          FilledButton.icon(onPressed: _busy ? null : _scan,
            icon: _busy ? const SizedBox(width: 14, height: 14,
              child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.radar, size: 17),
            label: Text(_busy ? 'Scanning' : 'Scan')),
        ]),
        if (_error != null) ...[
          const SizedBox(height: 12),
          Text(_error!, style: const TextStyle(color: Color(0xFFFF9999), fontSize: 12)),
        ],
        if (_results.isNotEmpty) ...[
          const SizedBox(height: 16),
          Row(children: [
            Text('${_results.length} analysed', style: const TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(width: 8),
            if (_failures.isEmpty) const Text('· All successful', style: TextStyle(color: _mint, fontSize: 11)),
            const Spacer(),
            const Text('LIVE RESULTS', style: TextStyle(color: _mint, fontSize: 9, letterSpacing: 1)),
          ]),
          const SizedBox(height: 8),
          ..._results.map((r) => _ScanResultRow(result: r, color: _color(r['direction']?.toString() ?? 'neutral'))),
          if (_failures.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text('${_failures.length} ticker(s) failed: ${_failures.map((e) => e['ticker'] ?? e).join(', ')}',
              style: const TextStyle(color: Color(0xFFFFC66D), fontSize: 11)),
          ],
          if (_retrievedAt != null) ...[
            const SizedBox(height: 8),
            Text('Retrieved ${_retrievedAt!.replaceFirst('T', ' ').split('.').first} UTC',
              style: const TextStyle(color: Colors.white38, fontSize: 10)),
          ],
          const SizedBox(height: 8),
          const Text('Score = heuristic alignment, not predictive confidence or probability of profit.',
            style: TextStyle(color: Color(0xFFFFC66D), fontSize: 10)),
        ],
      ],
    )),
  );
}

class _ScanResultRow extends StatelessWidget {
  final Map<String, dynamic> result;
  final Color color;
  const _ScanResultRow({required this.result, required this.color});

  @override
  Widget build(BuildContext context) {
    final indicators = Map<String, dynamic>.from(result['indicators'] as Map? ?? {});
    final data = Map<String, dynamic>.from(result['data'] as Map? ?? {});
    final score = (result['score'] as num?)?.toDouble() ?? 50;
    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: const Color(0xFF0D1822),
        borderRadius: BorderRadius.circular(10), border: Border.all(color: Colors.white10)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Text(result['rank']?.toString().padLeft(2, '0') ?? '--',
            style: const TextStyle(color: Colors.white38, fontSize: 11)),
          const SizedBox(width: 10),
          Expanded(child: Text(result['ticker']?.toString() ?? '—',
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16))),
          Text((result['direction']?.toString() ?? 'neutral').toUpperCase(),
            style: TextStyle(color: color, fontWeight: FontWeight.bold, fontSize: 11)),
          const SizedBox(width: 10),
          Text(score.toStringAsFixed(1), style: TextStyle(color: color, fontWeight: FontWeight.bold)),
        ]),
        const SizedBox(height: 8),
        ClipRRect(borderRadius: BorderRadius.circular(5), child: LinearProgressIndicator(
          value: (score / 100).clamp(0, 1), minHeight: 5, backgroundColor: Colors.white12, color: color)),
        const SizedBox(height: 8),
        Wrap(spacing: 14, runSpacing: 4, children: [
          _metric('Close', indicators['last_close']),
          _metric('RSI 14', indicators['rsi14']),
          _metric('SMA 20', indicators['sma20']),
          _metric('SMA 50', indicators['sma50']),
        ]),
        const SizedBox(height: 5),
        Text('Daily bars · ${data['latest_bar_at'] ?? 'date unavailable'} · ${data['provider'] ?? 'provider unavailable'}',
          style: const TextStyle(color: Colors.white38, fontSize: 10)),
      ]),
    );
  }

  Widget _metric(String label, dynamic value) => Text('$label: ${value ?? '—'}',
    style: const TextStyle(color: Colors.white70, fontSize: 11));
}


class _FundamentalsPanel extends StatefulWidget {
  const _FundamentalsPanel();
  @override
  State<_FundamentalsPanel> createState() => _FundamentalsPanelState();
}

class _FundamentalsPanelState extends State<_FundamentalsPanel> {
  final _ticker = TextEditingController(text: 'AAPL');
  bool _busy = false;
  String? _error;
  Map<String, dynamic>? _result;

  Future<void> _load() async {
    final symbol = _ticker.text.trim().toUpperCase();
    class _FundamentalsPanel extends StatefulWidget {
  const _FundamentalsPanel();
  @override
  State<_FundamentalsPanel> createState() => _FundamentalsPanelState();
}

class _FundamentalsPanelState extends State<_FundamentalsPanel> {
  final _ticker = TextEditingController(text: 'AAPL');
  bool _busy = false;
  String? _error;
  Map<String, dynamic>? _result;

  Future<void> _load() async {
    final symbol = _ticker.text.trim().toUpperCase();
    if (!RegExp(r'^[A-Z][A-Z0-9.-]{0,14}
  @override
  State<_AccountWatchlistPanel> createState() => _AccountWatchlistPanelState();
}

class _AccountWatchlistPanelState extends State<_AccountWatchlistPanel> {
  static const _secureStorage = FlutterSecureStorage();
  static const _sessionKey = 'alphamind_access_token';
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _ticker = TextEditingController();
  final _researchTicker = TextEditingController(text: 'AAPL');
  final _researchQuestion = TextEditingController(text: 'What are the key drivers and risks for this setup?');
  String _researchHorizon = 'swing';
  String _researchDepth = 'lean';
  bool _researchBusy = false;
  Map<String, dynamic>? _latestResearch;
  String? _token;
  String? _accountEmail;
  String? _error;
  bool _registerMode = false;
  bool _busy = false;
  List<String> _watchlist = [];
  List<Map<String, dynamic>> _researchHistory = [];
  bool _historyBusy = false;

  @override
  void initState() {
    super.initState();
    _restoreSession();
  }

  Future<void> _restoreSession() async {
    try {
      final savedToken = await _secureStorage.read(key: _sessionKey);
      if (savedToken == null || savedToken.isEmpty || !mounted) return;
      setState(() { _token = savedToken; _busy = true; });
      final response = await http.get(
        Uri.parse('${AppConfig.apiBaseUrl}/api/v1/auth/me'),
        headers: {'Authorization': 'Bearer $savedToken'},
      ).timeout(const Duration(seconds: 15));
      if (response.statusCode != 200) {
        await _secureStorage.delete(key: _sessionKey);
        if (mounted) setState(() { _token = null; _accountEmail = null; });
        return;
      }
      final user = jsonDecode(response.body) as Map<String, dynamic>;
      if (!mounted) return;
      setState(() => _accountEmail = user['email']?.toString());
      await _loadWatchlist();
      await _loadResearchHistory();
    } catch (_) {
      // Keep the saved session for transient network failures; the next app
      // launch can retry validation without forcing the user to sign in again.
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Map<String, String> get _headers => {
    'Authorization': 'Bearer $_token',
    'Content-Type': 'application/json',
  };

  Future<void> _authenticate() async {
    setState(() { _busy = true; _error = null; });
    try {
      final action = _registerMode ? 'register' : 'login';
      final response = await http.post(
        Uri.parse('${AppConfig.apiBaseUrl}/api/v1/auth/$action'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'email': _email.text.trim(), 'password': _password.text}),
      ).timeout(const Duration(seconds: 20));
      final body = jsonDecode(response.body) as Map<String, dynamic>;
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw Exception(body['detail'] ?? 'Authentication failed');
      }
      final accessToken = body['access_token'] as String;
      await _secureStorage.write(key: _sessionKey, value: accessToken);
      if (!mounted) return;
      setState(() {
        _token = accessToken;
        final userData = body['user'];
        _accountEmail = userData is Map ? userData['email']?.toString() : null;
      });
      await _loadWatchlist();
      await _loadResearchHistory();
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _loadWatchlist() async {
    if (_token == null) return;
    try {
      final response = await http.get(
        Uri.parse('${AppConfig.apiBaseUrl}/api/v1/watchlist'),
        headers: _headers,
      );
      if (response.statusCode == 401) {
        await _secureStorage.delete(key: _sessionKey);
        if (mounted) setState(() { _token = null; _accountEmail = null; _watchlist = []; _researchHistory = []; _latestResearch = null; });
        return;
      }
      if (response.statusCode != 200) throw Exception('Watchlist unavailable (${response.statusCode})');
      final rows = jsonDecode(response.body) as List;
      if (mounted) setState(() => _watchlist = rows.map((e) => e['ticker'].toString()).toList());
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    }
  }

  Future<void> _loadResearchHistory() async {
    if (_token == null) return;
    if (mounted) setState(() => _historyBusy = true);
    try {
      final response = await http.get(
        Uri.parse('${AppConfig.apiBaseUrl}/api/v1/research/history?limit=50'),
        headers: _headers,
      ).timeout(const Duration(seconds: 20));
      if (response.statusCode == 401) {
        await _secureStorage.delete(key: _sessionKey);
        if (mounted) {
          setState(() {
            _token = null;
            _accountEmail = null;
            _watchlist = [];
            _researchHistory = [];
          });
        }
        return;
      }
      if (response.statusCode != 200) {
        throw Exception('Research history unavailable (${response.statusCode})');
      }
      final rows = jsonDecode(response.body) as List;
      if (mounted) {
          setState(() {
            _researchHistory =
                rows.map((e) => Map<String, dynamic>.from(e as Map)).toList();
          });
        }
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _historyBusy = false);
    }
  }

  Future<void> _runResearch() async {
    final symbol = _researchTicker.text.trim().toUpperCase();
    final question = _researchQuestion.text.trim();
    if (!RegExp(r'^[A-Z][A-Z0-9.-]{0,14}$').hasMatch(symbol)) {
      setState(() => _error = 'Enter a valid US ticker symbol.');
      return;
    }
    if (question.isEmpty || question.length > 1000) {
      setState(() => _error = 'Enter a research question (maximum 1,000 characters).');
      return;
    }
    if (_token == null) {
      setState(() => _error = 'Sign in to run and save private AI research.');
      return;
    }
    setState(() { _researchBusy = true; _error = null; _latestResearch = null; });
    try {
      final response = await http.post(
        Uri.parse('${AppConfig.apiBaseUrl}/api/v1/research'),
        headers: _headers,
        body: jsonEncode({
          'ticker': symbol,
          'market': 'US',
          'horizon': _researchHorizon,
          'question': question,
          'depth': _researchDepth,
        }),
      ).timeout(const Duration(seconds: 180));
      final body = jsonDecode(response.body) as Map<String, dynamic>;
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw Exception(body['detail'] ?? 'Research request failed (${response.statusCode})');
      }
      if (mounted) setState(() => _latestResearch = body);
      await _loadResearchHistory();
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _researchBusy = false);
    }
  }
  Future<void> _deleteResearchRun(int id) async {
    try {
      final response = await http.delete(
        Uri.parse('${AppConfig.apiBaseUrl}/api/v1/research/history/$id'),
        headers: _headers,
      ).timeout(const Duration(seconds: 15));
      if (response.statusCode != 204) {
        throw Exception('Could not delete saved research (${response.statusCode})');
      }
      if (mounted) {
          setState(() {
            _researchHistory.removeWhere((item) => item['id'] == id);
          });
        }
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    }
  }

  Future<void> _addTicker() async {
    final symbol = _ticker.text.trim().toUpperCase();
    if (symbol.isEmpty || _token == null) return;
    setState(() { _busy = true; _error = null; });
    try {
      final response = await http.post(
        Uri.parse('${AppConfig.apiBaseUrl}/api/v1/watchlist/$symbol'),
        headers: _headers,
      );
      final body = response.body.isNotEmpty ? jsonDecode(response.body) : {};
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw Exception(body['detail'] ?? 'Could not save ticker');
      }
      _ticker.clear();
      await _loadWatchlist();
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _removeTicker(String symbol) async {
    try {
      final response = await http.delete(
        Uri.parse('${AppConfig.apiBaseUrl}/api/v1/watchlist/$symbol'),
        headers: _headers,
      );
      if (response.statusCode != 204) throw Exception('Could not remove ticker');
      await _loadWatchlist();
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    }
  }

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    _ticker.dispose();
    _researchTicker.dispose();
    _researchQuestion.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Card(
    color: _panel,
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('YOUR ALPHAMIND ACCOUNT',
          style: TextStyle(fontSize: 11, letterSpacing: 1.5, color: _muted)),
        const SizedBox(height: 8),
        if (_token == null) ...[
          Text(_registerMode ? 'Create your account' : 'Sign in to sync your watchlist',
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
          const SizedBox(height: 10),
          TextField(controller: _email, keyboardType: TextInputType.emailAddress,
            decoration: const InputDecoration(labelText: 'Email', border: OutlineInputBorder(), isDense: true)),
          const SizedBox(height: 8),
          TextField(controller: _password, obscureText: true,
            decoration: InputDecoration(labelText: 'Password',
              helperText: _registerMode ? 'Use at least 10 characters.' : null,
              border: const OutlineInputBorder(), isDense: true)),
          const SizedBox(height: 10),
          Row(children: [
            Expanded(child: FilledButton(
              onPressed: _busy ? null : _authenticate,
              child: Text(_busy ? 'Please wait…' : _registerMode ? 'Create account' : 'Sign in'))),
            TextButton(onPressed: _busy ? null : () => setState(() {
              _registerMode = !_registerMode; _error = null;
            }), child: Text(_registerMode ? 'Sign in' : 'Register')),
          ]),
          const Text('Accounts require the app owner to configure PostgreSQL and a JWT secret on the API.',
            style: TextStyle(color: Colors.white54, fontSize: 10)),
        ] else ...[
          Row(children: [
            Expanded(child: Text(_accountEmail ?? 'Signed in',
              style: const TextStyle(fontWeight: FontWeight.bold))),
            TextButton(onPressed: () async {
              await _secureStorage.delete(key: _sessionKey);
              if (mounted) {
                setState(() {
                  _token = null; _accountEmail = null; _watchlist = []; _researchHistory = []; _latestResearch = null; _error = null;
                });
              }
            }, child: const Text('Sign out')),
          ]),
          const Divider(height: 24),
          const Text('AI MARKET RESEARCH',
            style: TextStyle(fontSize: 11, letterSpacing: 1.5, color: _muted)),
          const SizedBox(height: 8),
          const Text('Ask the research agents',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          TextField(controller: _researchTicker,
            textCapitalization: TextCapitalization.characters,
            decoration: const InputDecoration(labelText: 'US ticker', hintText: 'AAPL',
              border: OutlineInputBorder(), isDense: true)),
          const SizedBox(height: 8),
          TextField(controller: _researchQuestion, maxLength: 1000, minLines: 2, maxLines: 4,
            decoration: const InputDecoration(labelText: 'Research question',
              border: OutlineInputBorder(), alignLabelWithHint: true)),
          const SizedBox(height: 8),
          SegmentedButton<String>(
            segments: const [
              ButtonSegment(value: 'intraday', label: Text('Intraday')),
              ButtonSegment(value: 'swing', label: Text('Swing')),
            ],
            selected: {_researchHorizon},
            onSelectionChanged: _researchBusy ? null : (v) => setState(() => _researchHorizon = v.first),
          ),
          const SizedBox(height: 8),
          Row(children: [
            const Text('Depth', style: TextStyle(color: _muted, fontSize: 12)),
            const SizedBox(width: 10),
            Expanded(child: SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'lean', label: Text('Lean')),
                ButtonSegment(value: 'deep', label: Text('Deep')),
              ],
              selected: {_researchDepth},
              onSelectionChanged: _researchBusy ? null : (v) => setState(() => _researchDepth = v.first),
            )),
          ]),
          const SizedBox(height: 8),
          SizedBox(width: double.infinity, child: FilledButton.icon(
            onPressed: _researchBusy ? null : _runResearch,
            icon: _researchBusy
                ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.auto_awesome),
            label: Text(_researchBusy ? 'Researching…' : 'Run AI research'),
          )),
          if (_latestResearch != null) ...[
            const SizedBox(height: 12),
            Container(width: double.infinity, padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: const Color(0xFF0D1822),
                borderRadius: BorderRadius.circular(10), border: Border.all(color: Colors.white10)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${_latestResearch!['ticker']} · ${_latestResearch!['horizon']} · ${_latestResearch!['status']}',
                  style: const TextStyle(fontWeight: FontWeight.bold, color: _mint)),
                const SizedBox(height: 8),
                SelectableText(_latestResearch!['analysis']?.toString() ?? '',
                  style: const TextStyle(fontSize: 12, height: 1.45)),
                const SizedBox(height: 8),
                Text(_latestResearch!['disclaimer']?.toString() ??
                    'AI-generated research, not investment advice.',
                  style: const TextStyle(fontSize: 10, color: Color(0xFFFFC66D))),
              ]),
            ),
          ],
          const SizedBox(height: 16),
          Row(children: [
            Expanded(child: TextField(controller: _ticker,
              textCapitalization: TextCapitalization.characters,
              decoration: const InputDecoration(labelText: 'Add US ticker',
                hintText: 'NVDA', border: OutlineInputBorder(), isDense: true))),
            const SizedBox(width: 8),
            FilledButton(onPressed: _busy ? null : _addTicker, child: const Text('Add')),
          ]),
          const SizedBox(height: 8),
          if (_watchlist.isEmpty)
            const Text('Your watchlist is empty. Add a ticker to get started.',
              style: TextStyle(color: _muted, fontSize: 12)),
          ..._watchlist.map((symbol) => ListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.bookmark, color: _mint, size: 18),
            title: Text(symbol),
            trailing: IconButton(
              tooltip: 'Remove $symbol',
              onPressed: () => _removeTicker(symbol),
              icon: const Icon(Icons.close, size: 18),
            ),
          )),
          const Divider(height: 24),
          Row(children: [
            const Expanded(child: Text('SAVED RESEARCH',
              style: TextStyle(fontSize: 11, letterSpacing: 1.5, color: _muted))),
            IconButton(
              tooltip: 'Refresh research history',
              onPressed: _historyBusy ? null : _loadResearchHistory,
              icon: const Icon(Icons.refresh, size: 18),
            ),
          ]),
          if (_historyBusy && _researchHistory.isEmpty)
            const Padding(padding: EdgeInsets.all(12),
              child: Center(child: CircularProgressIndicator())),
          if (!_historyBusy && _researchHistory.isEmpty)
            const Text('Your saved research will appear here after an authenticated research run.',
              style: TextStyle(color: _muted, fontSize: 12)),
          ..._researchHistory.map((item) {
            final id = (item['id'] as num).toInt();
            final created = DateTime.tryParse(item['created_at']?.toString() ?? '');
            final dateLabel = created == null ? 'Date unavailable'
                : created.toLocal().toString().substring(0, 16);
            return ExpansionTile(
              tilePadding: EdgeInsets.zero,
              title: Text('${item['ticker'] ?? '—'} · ${item['horizon'] ?? '—'}',
                style: const TextStyle(fontWeight: FontWeight.bold)),
              subtitle: Text(dateLabel, style: const TextStyle(color: _muted, fontSize: 11)),
              trailing: IconButton(
                tooltip: 'Delete saved research',
                onPressed: () => _deleteResearchRun(id),
                icon: const Icon(Icons.delete_outline, size: 18),
              ),
              children: [
                Align(alignment: Alignment.centerLeft,
                  child: Text(item['question']?.toString() ?? '',
                    style: const TextStyle(color: Colors.white70, fontSize: 12))),
                const SizedBox(height: 8),
                Container(width: double.infinity, padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(color: const Color(0xFF0D1822),
                    borderRadius: BorderRadius.circular(10)),
                  child: SelectableText(item['analysis']?.toString() ?? '',
                    style: const TextStyle(fontSize: 12, height: 1.45))),
              ],
            );
          }),
        ],
        if (_error != null) ...[
          const SizedBox(height: 8),
          Text(_error!, style: const TextStyle(color: Color(0xFFFF9999), fontSize: 11)),
        ],
      ]),
    ),
  );
}

class _MarketAnalysisPanel extends StatefulWidget {
  const _MarketAnalysisPanel();
  @override
  State<_MarketAnalysisPanel> createState() => _MarketAnalysisPanelState();
}

class _MarketAnalysisPanelState extends State<_MarketAnalysisPanel> {
  final _ticker = TextEditingController(text: 'AAPL');
  String _horizon = 'swing';
  bool _busy = false;
  String? _error;
  Map<String, dynamic>? _result;

  Future<void> _analyse() async {
    final ticker = _ticker.text.trim().toUpperCase();
    if (ticker.isEmpty) return;
    setState(() { _busy = true; _error = null; _result = null; });
    try {
      final uri = Uri.parse('${AppConfig.apiBaseUrl}/api/v1/market/$ticker/analysis')
          .replace(queryParameters: {'market': 'US', 'horizon': _horizon});
      final response = await http.get(uri).timeout(const Duration(seconds: 30));
      final body = jsonDecode(response.body) as Map<String, dynamic>;
      if (response.statusCode != 200) throw Exception(body['detail'] ?? 'Analysis unavailable');
      if (mounted) setState(() => _result = body);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  void dispose() { _ticker.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) => Card(
    color: _panel,
    child: Padding(padding: const EdgeInsets.all(16), child: Column(
      crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('SINGLE STOCK ANALYSIS', style: TextStyle(fontSize: 11, letterSpacing: 1.5, color: _muted)),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(child: TextField(controller: _ticker, textCapitalization: TextCapitalization.characters,
            decoration: const InputDecoration(labelText: 'US ticker', hintText: 'AAPL',
              border: OutlineInputBorder(), isDense: true))),
          const SizedBox(width: 8),
          FilledButton(onPressed: _busy ? null : _analyse,
            child: _busy ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
              : const Text('Analyse')),
        ]),
        const SizedBox(height: 8),
        SegmentedButton<String>(
          segments: const [ButtonSegment(value: 'intraday', label: Text('Intraday')),
            ButtonSegment(value: 'swing', label: Text('Swing'))],
          selected: {_horizon}, onSelectionChanged: (v) => setState(() => _horizon = v.first)),
        if (_error != null) ...[const SizedBox(height: 10),
          Text(_error!, style: const TextStyle(color: Color(0xFFFF9999), fontSize: 12))],
        if (_result != null) ...[
          const SizedBox(height: 14),
          Row(children: [
            Expanded(child: Text('${_result!['ticker']} · US · ${_result!['horizon']}',
              style: const TextStyle(fontWeight: FontWeight.bold))),
            Text((_result!['direction'] as String? ?? 'neutral').toUpperCase(),
              style: const TextStyle(color: _mint, fontWeight: FontWeight.bold)),
          ]),
          const SizedBox(height: 8),
          Text('Alignment score: ${_result!['score']}/100 — not a probability',
            style: const TextStyle(color: Colors.white70)),
          const SizedBox(height: 8),
          Text('RSI 14: ${_result!['indicators']?['rsi14']}  ·  SMA 20: ${_result!['indicators']?['sma20']}',
            style: const TextStyle(fontSize: 12, color: _muted)),
          Text('Provider: ${_result!['data']?['provider']} · Latest bar: ${_result!['data']?['latest_bar_at']}',
            style: const TextStyle(fontSize: 11, color: Colors.white54)),
          const SizedBox(height: 8),
          const Text('Research-only heuristic. Not a validated prediction or investment advice.',
            style: TextStyle(fontSize: 11, color: Color(0xFFFFC66D))),
        ],
      ],
    )),
  );
}


class _BacktestPanel extends StatefulWidget {
  const _BacktestPanel();
  @override
  State<_BacktestPanel> createState() => _BacktestPanelState();
}

class _BacktestPanelState extends State<_BacktestPanel> {
  final _ticker = TextEditingController(text: 'AAPL');
  final _cost = TextEditingController(text: '5');
  bool _busy = false;
  String? _error;
  Map<String, dynamic>? _result;

  Future<void> _runBacktest() async {
    final symbol = _ticker.text.trim().toUpperCase();
    final cost = double.tryParse(_cost.text.trim());
    if (!RegExp(r'^[A-Z][A-Z0-9.-]{0,14}$').hasMatch(symbol)) {
      setState(() => _error = 'Enter a valid US ticker symbol.');
      return;
    }
    if (cost == null || cost < 0 || cost > 100) {
      setState(() => _error = 'Trading cost must be between 0 and 100 basis points.');
      return;
    }
    setState(() { _busy = true; _error = null; _result = null; });
    try {
      final uri = Uri.parse('${AppConfig.apiBaseUrl}/api/v1/market/$symbol/backtest')
          .replace(queryParameters: {'market': 'US', 'horizon': 'swing', 'cost_bps': cost.toString()});
      final response = await http.get(uri).timeout(const Duration(seconds: 45));
      final body = jsonDecode(response.body) as Map<String, dynamic>;
      if (response.statusCode != 200) throw Exception(body['detail'] ?? 'Backtest unavailable');
      if (mounted) setState(() => _result = body);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  void dispose() { _ticker.dispose(); _cost.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) => Card(
    color: _panel,
    child: Padding(padding: const EdgeInsets.all(16), child: Column(
      crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('HISTORICAL STRATEGY TEST', style: TextStyle(fontSize: 11, letterSpacing: 1.5, color: _muted)),
        const SizedBox(height: 8),
        const Text('Test a simple moving-average rule', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        const SizedBox(height: 6),
        const Text('Daily US bars · SMA20/SMA50 long/flat · compared with buy-and-hold.',
          style: TextStyle(color: _muted, fontSize: 12)),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(flex: 2, child: TextField(controller: _ticker,
            textCapitalization: TextCapitalization.characters,
            decoration: const InputDecoration(labelText: 'US ticker', border: OutlineInputBorder(), isDense: true))),
          const SizedBox(width: 8),
          Expanded(child: TextField(controller: _cost, keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(labelText: 'Cost (bps)', border: OutlineInputBorder(), isDense: true))),
        ]),
        const SizedBox(height: 10),
        SizedBox(width: double.infinity, child: FilledButton.icon(
          onPressed: _busy ? null : _runBacktest,
          icon: _busy ? const SizedBox(width: 15, height: 15, child: CircularProgressIndicator(strokeWidth: 2))
              : const Icon(Icons.science_outlined, size: 17),
          label: Text(_busy ? 'Testing…' : 'Run historical test'))),
        if (_error != null) ...[
          const SizedBox(height: 10),
          Text(_error!, style: const TextStyle(color: Color(0xFFFF9999), fontSize: 12)),
        ],
        if (_result != null) ...[
          const SizedBox(height: 14),
          Text('${_result!['ticker']} · ${_result!['observations']} return periods',
            style: const TextStyle(fontWeight: FontWeight.bold)),
          const SizedBox(height: 10),
          _backtestMetrics('SMA20 / SMA50 strategy', _result!['strategy'] as Map<String, dynamic>),
          const SizedBox(height: 8),
          _backtestMetrics('Buy-and-hold benchmark', _result!['buy_and_hold_benchmark'] as Map<String, dynamic>),
          const SizedBox(height: 8),
          Text('Market exposure: ${_result!['exposure_pct']}% · Cost: ${_result!['cost_bps_per_position_change']} bps per position change',
            style: const TextStyle(color: Colors.white70, fontSize: 11)),
          const SizedBox(height: 10),
          const Text('Historical simulation only. Simplified execution; excludes spreads, slippage, taxes, corporate actions and survivorship bias. Past results do not establish a trading edge.',
            style: TextStyle(color: Color(0xFFFFC66D), fontSize: 11)),
        ],
      ],
    )),
  );

  Widget _backtestMetrics(String label, Map<String, dynamic> metrics) => Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(color: const Color(0xFF0D1822), borderRadius: BorderRadius.circular(10)),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(label, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
      const SizedBox(height: 8),
      Wrap(spacing: 16, runSpacing: 8, children: [
        _metric('Return', '${metrics['total_return_pct']}%'),
        _metric('Max drawdown', '${metrics['max_drawdown_pct']}%'),
        _metric('Positive periods', '${metrics['positive_periods_pct']}%'),
      ]),
    ]),
  );

  Widget _metric(String label, dynamic value) => Text('$label: $value',
    style: const TextStyle(color: Colors.white70, fontSize: 11));
}

class _SignalCard extends StatelessWidget {
  final Signal signal;
  final Color color;
  const _SignalCard({required this.signal, required this.color});
  @override
  Widget build(BuildContext context) => Card(
    margin: const EdgeInsets.only(bottom: 12), color: _panel,
    child: Padding(padding: const EdgeInsets.all(16), child: Column(
      crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text(signal.ticker, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold))),
          Text(signal.direction.toUpperCase(), style: TextStyle(color: color, fontWeight: FontWeight.bold)),
        ]),
        const SizedBox(height: 4),
        Text('${signal.company} · ${signal.market} · ${signal.horizon}',
          style: const TextStyle(color: _muted, fontSize: 12)),
        const SizedBox(height: 14),
        Row(children: [
          Expanded(child: ClipRRect(borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(value: (signal.score / 100).clamp(0, 1),
              minHeight: 7, backgroundColor: Colors.white12, color: color))),
          const SizedBox(width: 12),
          Text('${signal.score}/100', style: const TextStyle(fontWeight: FontWeight.bold)),
        ]),
        const SizedBox(height: 10),
        Text(signal.summary, style: const TextStyle(color: Colors.white70)),
        const SizedBox(height: 8),
        Text(signal.status, style: const TextStyle(color: Color(0xFFFFC66D), fontSize: 10, letterSpacing: 1.5)),
      ],
    )),
  );
}
).hasMatch(symbol)) {
      setState(() => _error = 'Enter a valid US ticker symbol.');
      return;
    }
    setState(() { _busy = true; _error = null; _result = null; });
    try {
      final uri = Uri.parse('${AppConfig.apiBaseUrl}/api/v1/market/$symbol/fundamentals');
      final response = await http.get(uri).timeout(const Duration(seconds: 20));
      final body = jsonDecode(response.body) as Map<String, dynamic>;
      if (response.statusCode != 200) throw Exception(body['detail'] ?? 'Fundamentals unavailable');
      if (mounted) setState(() => _result = body);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _money(dynamic value) {
    if (value is! num) return '—';
    final absolute = value.abs();
    if (absolute >= 1e12) return '${(value / 1e12).toStringAsFixed(2)}T';
    if (absolute >= 1e9) return '${(value / 1e9).toStringAsFixed(2)}B';
    if (absolute >= 1e6) return '${(value / 1e6).toStringAsFixed(1)}M';
    return value.toStringAsFixed(2);
  }

  String _number(dynamic value) => value is num ? value.toStringAsFixed(2) : '—';
  String _percent(dynamic value) => value is num ? '${(value * 100).toStringAsFixed(1)}%' : '—';

  Widget _metric(String label, String value) => SizedBox(
    width: 142,
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(label, style: const TextStyle(color: Colors.white54, fontSize: 10)),
      const SizedBox(height: 3),
      Text(value, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
    ]),
  );

  @override
  void dispose() { _ticker.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) => Card(
    color: _panel,
    child: Padding(padding: const EdgeInsets.all(16), child: Column(
      crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('COMPANY FUNDAMENTALS', style: TextStyle(fontSize: 11, letterSpacing: 1.5, color: _muted)),
        const SizedBox(height: 7),
        const Text('Look beyond the price chart', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        const SizedBox(height: 6),
        const Text('Provider-reported valuation, growth, profitability and balance-sheet metrics.',
          style: TextStyle(color: _muted, fontSize: 12)),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(child: TextField(controller: _ticker, textCapitalization: TextCapitalization.characters,
            decoration: const InputDecoration(labelText: 'US ticker', border: OutlineInputBorder(), isDense: true))),
          const SizedBox(width: 8),
          FilledButton.icon(onPressed: _busy ? null : _load,
            icon: _busy ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.assessment_outlined, size: 17),
            label: Text(_busy ? 'Loading' : 'Load')),
        ]),
        if (_error != null) ...[
          const SizedBox(height: 10),
          Text(_error!, style: const TextStyle(color: Color(0xFFFF9999), fontSize: 12)),
        ],
        if (_result != null) ...[
          const SizedBox(height: 14),
          Text('${_result!['company'] ?? _result!['ticker']} · ${_result!['exchange'] ?? 'Exchange unavailable'}',
            style: const TextStyle(fontWeight: FontWeight.bold)),
          const SizedBox(height: 12),
          Builder(builder: (context) {
            final valuation = Map<String, dynamic>.from(_result!['valuations'] as Map? ?? {});
            final profitability = Map<String, dynamic>.from(_result!['profitability'] as Map? ?? {});
            final growth = Map<String, dynamic>.from(_result!['growth'] as Map? ?? {});
            final trading = Map<String, dynamic>.from(_result!['trading'] as Map? ?? {});
            return Wrap(spacing: 16, runSpacing: 14, children: [
              _metric('Market cap', _money(valuation['market_capitalization'])),
              _metric('Trailing P/E', _number(valuation['trailing_pe'])),
              _metric('Forward P/E', _number(valuation['forward_pe'])),
              _metric('Revenue (TTM)', _money(growth['revenue_ttm'])),
              _metric('Gross margin', _percent(profitability['gross_margin'])),
              _metric('Operating margin', _percent(profitability['operating_margin'])),
              _metric('Return on equity', _percent(profitability['return_on_equity_ttm'])),
              _metric('Beta', _number(trading['beta'])),
              _metric('52-week range', '${_number(trading['fifty_two_week_low'])} – ${_number(trading['fifty_two_week_high'])}'),
            ]);
          }),
          const SizedBox(height: 12),
          Text('Twelve Data · retrieved ${_result!['retrieved_at']?.toString().replaceFirst('T', ' ').split('.').first ?? 'timestamp unavailable'} UTC',
            style: const TextStyle(color: Colors.white38, fontSize: 10)),
          const SizedBox(height: 6),
          const Text('Provider data can be delayed or revised. Metrics are descriptive, not a valuation or recommendation.',
            style: TextStyle(color: Color(0xFFFFC66D), fontSize: 10)),
        ],
      ],
    )),
  );
}

class _AccountWatchlistPanel extends StatefulWidget {
  const _AccountWatchlistPanel();
  @override
  State<_AccountWatchlistPanel> createState() => _AccountWatchlistPanelState();
}

class _AccountWatchlistPanelState extends State<_AccountWatchlistPanel> {
  static const _secureStorage = FlutterSecureStorage();
  static const _sessionKey = 'alphamind_access_token';
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _ticker = TextEditingController();
  final _researchTicker = TextEditingController(text: 'AAPL');
  final _researchQuestion = TextEditingController(text: 'What are the key drivers and risks for this setup?');
  String _researchHorizon = 'swing';
  String _researchDepth = 'lean';
  bool _researchBusy = false;
  Map<String, dynamic>? _latestResearch;
  String? _token;
  String? _accountEmail;
  String? _error;
  bool _registerMode = false;
  bool _busy = false;
  List<String> _watchlist = [];
  List<Map<String, dynamic>> _researchHistory = [];
  bool _historyBusy = false;

  @override
  void initState() {
    super.initState();
    _restoreSession();
  }

  Future<void> _restoreSession() async {
    try {
      final savedToken = await _secureStorage.read(key: _sessionKey);
      if (savedToken == null || savedToken.isEmpty || !mounted) return;
      setState(() { _token = savedToken; _busy = true; });
      final response = await http.get(
        Uri.parse('${AppConfig.apiBaseUrl}/api/v1/auth/me'),
        headers: {'Authorization': 'Bearer $savedToken'},
      ).timeout(const Duration(seconds: 15));
      if (response.statusCode != 200) {
        await _secureStorage.delete(key: _sessionKey);
        if (mounted) setState(() { _token = null; _accountEmail = null; });
        return;
      }
      final user = jsonDecode(response.body) as Map<String, dynamic>;
      if (!mounted) return;
      setState(() => _accountEmail = user['email']?.toString());
      await _loadWatchlist();
      await _loadResearchHistory();
    } catch (_) {
      // Keep the saved session for transient network failures; the next app
      // launch can retry validation without forcing the user to sign in again.
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Map<String, String> get _headers => {
    'Authorization': 'Bearer $_token',
    'Content-Type': 'application/json',
  };

  Future<void> _authenticate() async {
    setState(() { _busy = true; _error = null; });
    try {
      final action = _registerMode ? 'register' : 'login';
      final response = await http.post(
        Uri.parse('${AppConfig.apiBaseUrl}/api/v1/auth/$action'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'email': _email.text.trim(), 'password': _password.text}),
      ).timeout(const Duration(seconds: 20));
      final body = jsonDecode(response.body) as Map<String, dynamic>;
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw Exception(body['detail'] ?? 'Authentication failed');
      }
      final accessToken = body['access_token'] as String;
      await _secureStorage.write(key: _sessionKey, value: accessToken);
      if (!mounted) return;
      setState(() {
        _token = accessToken;
        final userData = body['user'];
        _accountEmail = userData is Map ? userData['email']?.toString() : null;
      });
      await _loadWatchlist();
      await _loadResearchHistory();
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _loadWatchlist() async {
    if (_token == null) return;
    try {
      final response = await http.get(
        Uri.parse('${AppConfig.apiBaseUrl}/api/v1/watchlist'),
        headers: _headers,
      );
      if (response.statusCode == 401) {
        await _secureStorage.delete(key: _sessionKey);
        if (mounted) setState(() { _token = null; _accountEmail = null; _watchlist = []; _researchHistory = []; _latestResearch = null; });
        return;
      }
      if (response.statusCode != 200) throw Exception('Watchlist unavailable (${response.statusCode})');
      final rows = jsonDecode(response.body) as List;
      if (mounted) setState(() => _watchlist = rows.map((e) => e['ticker'].toString()).toList());
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    }
  }

  Future<void> _loadResearchHistory() async {
    if (_token == null) return;
    if (mounted) setState(() => _historyBusy = true);
    try {
      final response = await http.get(
        Uri.parse('${AppConfig.apiBaseUrl}/api/v1/research/history?limit=50'),
        headers: _headers,
      ).timeout(const Duration(seconds: 20));
      if (response.statusCode == 401) {
        await _secureStorage.delete(key: _sessionKey);
        if (mounted) {
          setState(() {
            _token = null;
            _accountEmail = null;
            _watchlist = [];
            _researchHistory = [];
          });
        }
        return;
      }
      if (response.statusCode != 200) {
        throw Exception('Research history unavailable (${response.statusCode})');
      }
      final rows = jsonDecode(response.body) as List;
      if (mounted) {
          setState(() {
            _researchHistory =
                rows.map((e) => Map<String, dynamic>.from(e as Map)).toList();
          });
        }
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _historyBusy = false);
    }
  }

  Future<void> _runResearch() async {
    final symbol = _researchTicker.text.trim().toUpperCase();
    final question = _researchQuestion.text.trim();
    if (!RegExp(r'^[A-Z][A-Z0-9.-]{0,14}$').hasMatch(symbol)) {
      setState(() => _error = 'Enter a valid US ticker symbol.');
      return;
    }
    if (question.isEmpty || question.length > 1000) {
      setState(() => _error = 'Enter a research question (maximum 1,000 characters).');
      return;
    }
    if (_token == null) {
      setState(() => _error = 'Sign in to run and save private AI research.');
      return;
    }
    setState(() { _researchBusy = true; _error = null; _latestResearch = null; });
    try {
      final response = await http.post(
        Uri.parse('${AppConfig.apiBaseUrl}/api/v1/research'),
        headers: _headers,
        body: jsonEncode({
          'ticker': symbol,
          'market': 'US',
          'horizon': _researchHorizon,
          'question': question,
          'depth': _researchDepth,
        }),
      ).timeout(const Duration(seconds: 180));
      final body = jsonDecode(response.body) as Map<String, dynamic>;
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw Exception(body['detail'] ?? 'Research request failed (${response.statusCode})');
      }
      if (mounted) setState(() => _latestResearch = body);
      await _loadResearchHistory();
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _researchBusy = false);
    }
  }
  Future<void> _deleteResearchRun(int id) async {
    try {
      final response = await http.delete(
        Uri.parse('${AppConfig.apiBaseUrl}/api/v1/research/history/$id'),
        headers: _headers,
      ).timeout(const Duration(seconds: 15));
      if (response.statusCode != 204) {
        throw Exception('Could not delete saved research (${response.statusCode})');
      }
      if (mounted) {
          setState(() {
            _researchHistory.removeWhere((item) => item['id'] == id);
          });
        }
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    }
  }

  Future<void> _addTicker() async {
    final symbol = _ticker.text.trim().toUpperCase();
    if (symbol.isEmpty || _token == null) return;
    setState(() { _busy = true; _error = null; });
    try {
      final response = await http.post(
        Uri.parse('${AppConfig.apiBaseUrl}/api/v1/watchlist/$symbol'),
        headers: _headers,
      );
      final body = response.body.isNotEmpty ? jsonDecode(response.body) : {};
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw Exception(body['detail'] ?? 'Could not save ticker');
      }
      _ticker.clear();
      await _loadWatchlist();
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _removeTicker(String symbol) async {
    try {
      final response = await http.delete(
        Uri.parse('${AppConfig.apiBaseUrl}/api/v1/watchlist/$symbol'),
        headers: _headers,
      );
      if (response.statusCode != 204) throw Exception('Could not remove ticker');
      await _loadWatchlist();
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    }
  }

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    _ticker.dispose();
    _researchTicker.dispose();
    _researchQuestion.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Card(
    color: _panel,
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('YOUR ALPHAMIND ACCOUNT',
          style: TextStyle(fontSize: 11, letterSpacing: 1.5, color: _muted)),
        const SizedBox(height: 8),
        if (_token == null) ...[
          Text(_registerMode ? 'Create your account' : 'Sign in to sync your watchlist',
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
          const SizedBox(height: 10),
          TextField(controller: _email, keyboardType: TextInputType.emailAddress,
            decoration: const InputDecoration(labelText: 'Email', border: OutlineInputBorder(), isDense: true)),
          const SizedBox(height: 8),
          TextField(controller: _password, obscureText: true,
            decoration: InputDecoration(labelText: 'Password',
              helperText: _registerMode ? 'Use at least 10 characters.' : null,
              border: const OutlineInputBorder(), isDense: true)),
          const SizedBox(height: 10),
          Row(children: [
            Expanded(child: FilledButton(
              onPressed: _busy ? null : _authenticate,
              child: Text(_busy ? 'Please wait…' : _registerMode ? 'Create account' : 'Sign in'))),
            TextButton(onPressed: _busy ? null : () => setState(() {
              _registerMode = !_registerMode; _error = null;
            }), child: Text(_registerMode ? 'Sign in' : 'Register')),
          ]),
          const Text('Accounts require the app owner to configure PostgreSQL and a JWT secret on the API.',
            style: TextStyle(color: Colors.white54, fontSize: 10)),
        ] else ...[
          Row(children: [
            Expanded(child: Text(_accountEmail ?? 'Signed in',
              style: const TextStyle(fontWeight: FontWeight.bold))),
            TextButton(onPressed: () async {
              await _secureStorage.delete(key: _sessionKey);
              if (mounted) {
                setState(() {
                  _token = null; _accountEmail = null; _watchlist = []; _researchHistory = []; _latestResearch = null; _error = null;
                });
              }
            }, child: const Text('Sign out')),
          ]),
          const Divider(height: 24),
          const Text('AI MARKET RESEARCH',
            style: TextStyle(fontSize: 11, letterSpacing: 1.5, color: _muted)),
          const SizedBox(height: 8),
          const Text('Ask the research agents',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          TextField(controller: _researchTicker,
            textCapitalization: TextCapitalization.characters,
            decoration: const InputDecoration(labelText: 'US ticker', hintText: 'AAPL',
              border: OutlineInputBorder(), isDense: true)),
          const SizedBox(height: 8),
          TextField(controller: _researchQuestion, maxLength: 1000, minLines: 2, maxLines: 4,
            decoration: const InputDecoration(labelText: 'Research question',
              border: OutlineInputBorder(), alignLabelWithHint: true)),
          const SizedBox(height: 8),
          SegmentedButton<String>(
            segments: const [
              ButtonSegment(value: 'intraday', label: Text('Intraday')),
              ButtonSegment(value: 'swing', label: Text('Swing')),
            ],
            selected: {_researchHorizon},
            onSelectionChanged: _researchBusy ? null : (v) => setState(() => _researchHorizon = v.first),
          ),
          const SizedBox(height: 8),
          Row(children: [
            const Text('Depth', style: TextStyle(color: _muted, fontSize: 12)),
            const SizedBox(width: 10),
            Expanded(child: SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'lean', label: Text('Lean')),
                ButtonSegment(value: 'deep', label: Text('Deep')),
              ],
              selected: {_researchDepth},
              onSelectionChanged: _researchBusy ? null : (v) => setState(() => _researchDepth = v.first),
            )),
          ]),
          const SizedBox(height: 8),
          SizedBox(width: double.infinity, child: FilledButton.icon(
            onPressed: _researchBusy ? null : _runResearch,
            icon: _researchBusy
                ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.auto_awesome),
            label: Text(_researchBusy ? 'Researching…' : 'Run AI research'),
          )),
          if (_latestResearch != null) ...[
            const SizedBox(height: 12),
            Container(width: double.infinity, padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: const Color(0xFF0D1822),
                borderRadius: BorderRadius.circular(10), border: Border.all(color: Colors.white10)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${_latestResearch!['ticker']} · ${_latestResearch!['horizon']} · ${_latestResearch!['status']}',
                  style: const TextStyle(fontWeight: FontWeight.bold, color: _mint)),
                const SizedBox(height: 8),
                SelectableText(_latestResearch!['analysis']?.toString() ?? '',
                  style: const TextStyle(fontSize: 12, height: 1.45)),
                const SizedBox(height: 8),
                Text(_latestResearch!['disclaimer']?.toString() ??
                    'AI-generated research, not investment advice.',
                  style: const TextStyle(fontSize: 10, color: Color(0xFFFFC66D))),
              ]),
            ),
          ],
          const SizedBox(height: 16),
          Row(children: [
            Expanded(child: TextField(controller: _ticker,
              textCapitalization: TextCapitalization.characters,
              decoration: const InputDecoration(labelText: 'Add US ticker',
                hintText: 'NVDA', border: OutlineInputBorder(), isDense: true))),
            const SizedBox(width: 8),
            FilledButton(onPressed: _busy ? null : _addTicker, child: const Text('Add')),
          ]),
          const SizedBox(height: 8),
          if (_watchlist.isEmpty)
            const Text('Your watchlist is empty. Add a ticker to get started.',
              style: TextStyle(color: _muted, fontSize: 12)),
          ..._watchlist.map((symbol) => ListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.bookmark, color: _mint, size: 18),
            title: Text(symbol),
            trailing: IconButton(
              tooltip: 'Remove $symbol',
              onPressed: () => _removeTicker(symbol),
              icon: const Icon(Icons.close, size: 18),
            ),
          )),
          const Divider(height: 24),
          Row(children: [
            const Expanded(child: Text('SAVED RESEARCH',
              style: TextStyle(fontSize: 11, letterSpacing: 1.5, color: _muted))),
            IconButton(
              tooltip: 'Refresh research history',
              onPressed: _historyBusy ? null : _loadResearchHistory,
              icon: const Icon(Icons.refresh, size: 18),
            ),
          ]),
          if (_historyBusy && _researchHistory.isEmpty)
            const Padding(padding: EdgeInsets.all(12),
              child: Center(child: CircularProgressIndicator())),
          if (!_historyBusy && _researchHistory.isEmpty)
            const Text('Your saved research will appear here after an authenticated research run.',
              style: TextStyle(color: _muted, fontSize: 12)),
          ..._researchHistory.map((item) {
            final id = (item['id'] as num).toInt();
            final created = DateTime.tryParse(item['created_at']?.toString() ?? '');
            final dateLabel = created == null ? 'Date unavailable'
                : created.toLocal().toString().substring(0, 16);
            return ExpansionTile(
              tilePadding: EdgeInsets.zero,
              title: Text('${item['ticker'] ?? '—'} · ${item['horizon'] ?? '—'}',
                style: const TextStyle(fontWeight: FontWeight.bold)),
              subtitle: Text(dateLabel, style: const TextStyle(color: _muted, fontSize: 11)),
              trailing: IconButton(
                tooltip: 'Delete saved research',
                onPressed: () => _deleteResearchRun(id),
                icon: const Icon(Icons.delete_outline, size: 18),
              ),
              children: [
                Align(alignment: Alignment.centerLeft,
                  child: Text(item['question']?.toString() ?? '',
                    style: const TextStyle(color: Colors.white70, fontSize: 12))),
                const SizedBox(height: 8),
                Container(width: double.infinity, padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(color: const Color(0xFF0D1822),
                    borderRadius: BorderRadius.circular(10)),
                  child: SelectableText(item['analysis']?.toString() ?? '',
                    style: const TextStyle(fontSize: 12, height: 1.45))),
              ],
            );
          }),
        ],
        if (_error != null) ...[
          const SizedBox(height: 8),
          Text(_error!, style: const TextStyle(color: Color(0xFFFF9999), fontSize: 11)),
        ],
      ]),
    ),
  );
}

class _MarketAnalysisPanel extends StatefulWidget {
  const _MarketAnalysisPanel();
  @override
  State<_MarketAnalysisPanel> createState() => _MarketAnalysisPanelState();
}

class _MarketAnalysisPanelState extends State<_MarketAnalysisPanel> {
  final _ticker = TextEditingController(text: 'AAPL');
  String _horizon = 'swing';
  bool _busy = false;
  String? _error;
  Map<String, dynamic>? _result;

  Future<void> _analyse() async {
    final ticker = _ticker.text.trim().toUpperCase();
    if (ticker.isEmpty) return;
    setState(() { _busy = true; _error = null; _result = null; });
    try {
      final uri = Uri.parse('${AppConfig.apiBaseUrl}/api/v1/market/$ticker/analysis')
          .replace(queryParameters: {'market': 'US', 'horizon': _horizon});
      final response = await http.get(uri).timeout(const Duration(seconds: 30));
      final body = jsonDecode(response.body) as Map<String, dynamic>;
      if (response.statusCode != 200) throw Exception(body['detail'] ?? 'Analysis unavailable');
      if (mounted) setState(() => _result = body);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  void dispose() { _ticker.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) => Card(
    color: _panel,
    child: Padding(padding: const EdgeInsets.all(16), child: Column(
      crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('SINGLE STOCK ANALYSIS', style: TextStyle(fontSize: 11, letterSpacing: 1.5, color: _muted)),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(child: TextField(controller: _ticker, textCapitalization: TextCapitalization.characters,
            decoration: const InputDecoration(labelText: 'US ticker', hintText: 'AAPL',
              border: OutlineInputBorder(), isDense: true))),
          const SizedBox(width: 8),
          FilledButton(onPressed: _busy ? null : _analyse,
            child: _busy ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
              : const Text('Analyse')),
        ]),
        const SizedBox(height: 8),
        SegmentedButton<String>(
          segments: const [ButtonSegment(value: 'intraday', label: Text('Intraday')),
            ButtonSegment(value: 'swing', label: Text('Swing'))],
          selected: {_horizon}, onSelectionChanged: (v) => setState(() => _horizon = v.first)),
        if (_error != null) ...[const SizedBox(height: 10),
          Text(_error!, style: const TextStyle(color: Color(0xFFFF9999), fontSize: 12))],
        if (_result != null) ...[
          const SizedBox(height: 14),
          Row(children: [
            Expanded(child: Text('${_result!['ticker']} · US · ${_result!['horizon']}',
              style: const TextStyle(fontWeight: FontWeight.bold))),
            Text((_result!['direction'] as String? ?? 'neutral').toUpperCase(),
              style: const TextStyle(color: _mint, fontWeight: FontWeight.bold)),
          ]),
          const SizedBox(height: 8),
          Text('Alignment score: ${_result!['score']}/100 — not a probability',
            style: const TextStyle(color: Colors.white70)),
          const SizedBox(height: 8),
          Text('RSI 14: ${_result!['indicators']?['rsi14']}  ·  SMA 20: ${_result!['indicators']?['sma20']}',
            style: const TextStyle(fontSize: 12, color: _muted)),
          Text('Provider: ${_result!['data']?['provider']} · Latest bar: ${_result!['data']?['latest_bar_at']}',
            style: const TextStyle(fontSize: 11, color: Colors.white54)),
          const SizedBox(height: 8),
          const Text('Research-only heuristic. Not a validated prediction or investment advice.',
            style: TextStyle(fontSize: 11, color: Color(0xFFFFC66D))),
        ],
      ],
    )),
  );
}


class _BacktestPanel extends StatefulWidget {
  const _BacktestPanel();
  @override
  State<_BacktestPanel> createState() => _BacktestPanelState();
}

class _BacktestPanelState extends State<_BacktestPanel> {
  final _ticker = TextEditingController(text: 'AAPL');
  final _cost = TextEditingController(text: '5');
  bool _busy = false;
  String? _error;
  Map<String, dynamic>? _result;

  Future<void> _runBacktest() async {
    final symbol = _ticker.text.trim().toUpperCase();
    final cost = double.tryParse(_cost.text.trim());
    if (!RegExp(r'^[A-Z][A-Z0-9.-]{0,14}$').hasMatch(symbol)) {
      setState(() => _error = 'Enter a valid US ticker symbol.');
      return;
    }
    if (cost == null || cost < 0 || cost > 100) {
      setState(() => _error = 'Trading cost must be between 0 and 100 basis points.');
      return;
    }
    setState(() { _busy = true; _error = null; _result = null; });
    try {
      final uri = Uri.parse('${AppConfig.apiBaseUrl}/api/v1/market/$symbol/backtest')
          .replace(queryParameters: {'market': 'US', 'horizon': 'swing', 'cost_bps': cost.toString()});
      final response = await http.get(uri).timeout(const Duration(seconds: 45));
      final body = jsonDecode(response.body) as Map<String, dynamic>;
      if (response.statusCode != 200) throw Exception(body['detail'] ?? 'Backtest unavailable');
      if (mounted) setState(() => _result = body);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  void dispose() { _ticker.dispose(); _cost.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) => Card(
    color: _panel,
    child: Padding(padding: const EdgeInsets.all(16), child: Column(
      crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('HISTORICAL STRATEGY TEST', style: TextStyle(fontSize: 11, letterSpacing: 1.5, color: _muted)),
        const SizedBox(height: 8),
        const Text('Test a simple moving-average rule', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        const SizedBox(height: 6),
        const Text('Daily US bars · SMA20/SMA50 long/flat · compared with buy-and-hold.',
          style: TextStyle(color: _muted, fontSize: 12)),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(flex: 2, child: TextField(controller: _ticker,
            textCapitalization: TextCapitalization.characters,
            decoration: const InputDecoration(labelText: 'US ticker', border: OutlineInputBorder(), isDense: true))),
          const SizedBox(width: 8),
          Expanded(child: TextField(controller: _cost, keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(labelText: 'Cost (bps)', border: OutlineInputBorder(), isDense: true))),
        ]),
        const SizedBox(height: 10),
        SizedBox(width: double.infinity, child: FilledButton.icon(
          onPressed: _busy ? null : _runBacktest,
          icon: _busy ? const SizedBox(width: 15, height: 15, child: CircularProgressIndicator(strokeWidth: 2))
              : const Icon(Icons.science_outlined, size: 17),
          label: Text(_busy ? 'Testing…' : 'Run historical test'))),
        if (_error != null) ...[
          const SizedBox(height: 10),
          Text(_error!, style: const TextStyle(color: Color(0xFFFF9999), fontSize: 12)),
        ],
        if (_result != null) ...[
          const SizedBox(height: 14),
          Text('${_result!['ticker']} · ${_result!['observations']} return periods',
            style: const TextStyle(fontWeight: FontWeight.bold)),
          const SizedBox(height: 10),
          _backtestMetrics('SMA20 / SMA50 strategy', _result!['strategy'] as Map<String, dynamic>),
          const SizedBox(height: 8),
          _backtestMetrics('Buy-and-hold benchmark', _result!['buy_and_hold_benchmark'] as Map<String, dynamic>),
          const SizedBox(height: 8),
          Text('Market exposure: ${_result!['exposure_pct']}% · Cost: ${_result!['cost_bps_per_position_change']} bps per position change',
            style: const TextStyle(color: Colors.white70, fontSize: 11)),
          const SizedBox(height: 10),
          const Text('Historical simulation only. Simplified execution; excludes spreads, slippage, taxes, corporate actions and survivorship bias. Past results do not establish a trading edge.',
            style: TextStyle(color: Color(0xFFFFC66D), fontSize: 11)),
        ],
      ],
    )),
  );

  Widget _backtestMetrics(String label, Map<String, dynamic> metrics) => Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(color: const Color(0xFF0D1822), borderRadius: BorderRadius.circular(10)),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(label, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
      const SizedBox(height: 8),
      Wrap(spacing: 16, runSpacing: 8, children: [
        _metric('Return', '${metrics['total_return_pct']}%'),
        _metric('Max drawdown', '${metrics['max_drawdown_pct']}%'),
        _metric('Positive periods', '${metrics['positive_periods_pct']}%'),
      ]),
    ]),
  );

  Widget _metric(String label, dynamic value) => Text('$label: $value',
    style: const TextStyle(color: Colors.white70, fontSize: 11));
}

class _SignalCard extends StatelessWidget {
  final Signal signal;
  final Color color;
  const _SignalCard({required this.signal, required this.color});
  @override
  Widget build(BuildContext context) => Card(
    margin: const EdgeInsets.only(bottom: 12), color: _panel,
    child: Padding(padding: const EdgeInsets.all(16), child: Column(
      crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text(signal.ticker, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold))),
          Text(signal.direction.toUpperCase(), style: TextStyle(color: color, fontWeight: FontWeight.bold)),
        ]),
        const SizedBox(height: 4),
        Text('${signal.company} · ${signal.market} · ${signal.horizon}',
          style: const TextStyle(color: _muted, fontSize: 12)),
        const SizedBox(height: 14),
        Row(children: [
          Expanded(child: ClipRRect(borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(value: (signal.score / 100).clamp(0, 1),
              minHeight: 7, backgroundColor: Colors.white12, color: color))),
          const SizedBox(width: 12),
          Text('${signal.score}/100', style: const TextStyle(fontWeight: FontWeight.bold)),
        ]),
        const SizedBox(height: 10),
        Text(signal.summary, style: const TextStyle(color: Colors.white70)),
        const SizedBox(height: 8),
        Text(signal.status, style: const TextStyle(color: Color(0xFFFFC66D), fontSize: 10, letterSpacing: 1.5)),
      ],
    )),
  );
}
).hasMatch(symbol)) {
      setState(() => _error = 'Enter a valid US ticker symbol.');
      return;
    }
    setState(() { _busy = true; _error = null; _result = null; });
    try {
      final uri = Uri.parse('${AppConfig.apiBaseUrl}/api/v1/market/$symbol/fundamentals');
      final response = await http.get(uri).timeout(const Duration(seconds: 20));
      final body = jsonDecode(response.body) as Map<String, dynamic>;
      if (response.statusCode != 200) throw Exception(body['detail'] ?? 'Fundamentals unavailable');
      if (mounted) setState(() => _result = body);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _money(dynamic value) {
    if (value is! num) return '—';
    final absolute = value.abs();
    if (absolute >= 1e12) return '${(value / 1e12).toStringAsFixed(2)}T';
    if (absolute >= 1e9) return '${(value / 1e9).toStringAsFixed(2)}B';
    if (absolute >= 1e6) return '${(value / 1e6).toStringAsFixed(1)}M';
    return value.toStringAsFixed(2);
  }

  String _number(dynamic value) => value is num ? value.toStringAsFixed(2) : '—';
  String _percent(dynamic value) => value is num ? '${(value * 100).toStringAsFixed(1)}%' : '—';

  Widget _metric(String label, String value) => SizedBox(
    width: 142,
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(label, style: const TextStyle(color: Colors.white54, fontSize: 10)),
      const SizedBox(height: 3),
      Text(value, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
    ]),
  );

  @override
  void dispose() { _ticker.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) => Card(
    color: _panel,
    child: Padding(padding: const EdgeInsets.all(16), child: Column(
      crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('COMPANY FUNDAMENTALS', style: TextStyle(fontSize: 11, letterSpacing: 1.5, color: _muted)),
        const SizedBox(height: 7),
        const Text('Look beyond the price chart', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        const SizedBox(height: 6),
        const Text('Provider-reported valuation, growth, profitability and balance-sheet metrics.',
          style: TextStyle(color: _muted, fontSize: 12)),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(child: TextField(controller: _ticker, textCapitalization: TextCapitalization.characters,
            decoration: const InputDecoration(labelText: 'US ticker', border: OutlineInputBorder(), isDense: true))),
          const SizedBox(width: 8),
          FilledButton.icon(onPressed: _busy ? null : _load,
            icon: _busy ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.assessment_outlined, size: 17),
            label: Text(_busy ? 'Loading' : 'Load')),
        ]),
        if (_error != null) ...[
          const SizedBox(height: 10),
          Text(_error!, style: const TextStyle(color: Color(0xFFFF9999), fontSize: 12)),
        ],
        if (_result != null) ...[
          const SizedBox(height: 14),
          Text('${_result!['company'] ?? _result!['ticker']} · ${_result!['exchange'] ?? 'Exchange unavailable'}',
            style: const TextStyle(fontWeight: FontWeight.bold)),
          const SizedBox(height: 12),
          Builder(builder: (context) {
            final valuation = Map<String, dynamic>.from(_result!['valuations'] as Map? ?? {});
            final profitability = Map<String, dynamic>.from(_result!['profitability'] as Map? ?? {});
            final growth = Map<String, dynamic>.from(_result!['growth'] as Map? ?? {});
            final trading = Map<String, dynamic>.from(_result!['trading'] as Map? ?? {});
            return Wrap(spacing: 16, runSpacing: 14, children: [
              _metric('Market cap', _money(valuation['market_capitalization'])),
              _metric('Trailing P/E', _number(valuation['trailing_pe'])),
              _metric('Forward P/E', _number(valuation['forward_pe'])),
              _metric('Revenue (TTM)', _money(growth['revenue_ttm'])),
              _metric('Gross margin', _percent(profitability['gross_margin'])),
              _metric('Operating margin', _percent(profitability['operating_margin'])),
              _metric('Return on equity', _percent(profitability['return_on_equity_ttm'])),
              _metric('Beta', _number(trading['beta'])),
              _metric('52-week range', '${_number(trading['fifty_two_week_low'])} – ${_number(trading['fifty_two_week_high'])}'),
            ]);
          }),
          const SizedBox(height: 12),
          Text('Twelve Data · retrieved ${_result!['retrieved_at']?.toString().replaceFirst('T', ' ').split('.').first ?? 'timestamp unavailable'} UTC',
            style: const TextStyle(color: Colors.white38, fontSize: 10)),
          const SizedBox(height: 6),
          const Text('Provider data can be delayed or revised. Metrics are descriptive, not a valuation or recommendation.',
            style: TextStyle(color: Color(0xFFFFC66D), fontSize: 10)),
        ],
      ],
    )),
  );
}

class _AccountWatchlistPanel extends StatefulWidget {
  const _AccountWatchlistPanel();
  @override
  State<_AccountWatchlistPanel> createState() => _AccountWatchlistPanelState();
}

class _AccountWatchlistPanelState extends State<_AccountWatchlistPanel> {
  static const _secureStorage = FlutterSecureStorage();
  static const _sessionKey = 'alphamind_access_token';
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _ticker = TextEditingController();
  final _researchTicker = TextEditingController(text: 'AAPL');
  final _researchQuestion = TextEditingController(text: 'What are the key drivers and risks for this setup?');
  String _researchHorizon = 'swing';
  String _researchDepth = 'lean';
  bool _researchBusy = false;
  Map<String, dynamic>? _latestResearch;
  String? _token;
  String? _accountEmail;
  String? _error;
  bool _registerMode = false;
  bool _busy = false;
  List<String> _watchlist = [];
  List<Map<String, dynamic>> _researchHistory = [];
  bool _historyBusy = false;

  @override
  void initState() {
    super.initState();
    _restoreSession();
  }

  Future<void> _restoreSession() async {
    try {
      final savedToken = await _secureStorage.read(key: _sessionKey);
      if (savedToken == null || savedToken.isEmpty || !mounted) return;
      setState(() { _token = savedToken; _busy = true; });
      final response = await http.get(
        Uri.parse('${AppConfig.apiBaseUrl}/api/v1/auth/me'),
        headers: {'Authorization': 'Bearer $savedToken'},
      ).timeout(const Duration(seconds: 15));
      if (response.statusCode != 200) {
        await _secureStorage.delete(key: _sessionKey);
        if (mounted) setState(() { _token = null; _accountEmail = null; });
        return;
      }
      final user = jsonDecode(response.body) as Map<String, dynamic>;
      if (!mounted) return;
      setState(() => _accountEmail = user['email']?.toString());
      await _loadWatchlist();
      await _loadResearchHistory();
    } catch (_) {
      // Keep the saved session for transient network failures; the next app
      // launch can retry validation without forcing the user to sign in again.
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Map<String, String> get _headers => {
    'Authorization': 'Bearer $_token',
    'Content-Type': 'application/json',
  };

  Future<void> _authenticate() async {
    setState(() { _busy = true; _error = null; });
    try {
      final action = _registerMode ? 'register' : 'login';
      final response = await http.post(
        Uri.parse('${AppConfig.apiBaseUrl}/api/v1/auth/$action'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'email': _email.text.trim(), 'password': _password.text}),
      ).timeout(const Duration(seconds: 20));
      final body = jsonDecode(response.body) as Map<String, dynamic>;
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw Exception(body['detail'] ?? 'Authentication failed');
      }
      final accessToken = body['access_token'] as String;
      await _secureStorage.write(key: _sessionKey, value: accessToken);
      if (!mounted) return;
      setState(() {
        _token = accessToken;
        final userData = body['user'];
        _accountEmail = userData is Map ? userData['email']?.toString() : null;
      });
      await _loadWatchlist();
      await _loadResearchHistory();
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _loadWatchlist() async {
    if (_token == null) return;
    try {
      final response = await http.get(
        Uri.parse('${AppConfig.apiBaseUrl}/api/v1/watchlist'),
        headers: _headers,
      );
      if (response.statusCode == 401) {
        await _secureStorage.delete(key: _sessionKey);
        if (mounted) setState(() { _token = null; _accountEmail = null; _watchlist = []; _researchHistory = []; _latestResearch = null; });
        return;
      }
      if (response.statusCode != 200) throw Exception('Watchlist unavailable (${response.statusCode})');
      final rows = jsonDecode(response.body) as List;
      if (mounted) setState(() => _watchlist = rows.map((e) => e['ticker'].toString()).toList());
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    }
  }

  Future<void> _loadResearchHistory() async {
    if (_token == null) return;
    if (mounted) setState(() => _historyBusy = true);
    try {
      final response = await http.get(
        Uri.parse('${AppConfig.apiBaseUrl}/api/v1/research/history?limit=50'),
        headers: _headers,
      ).timeout(const Duration(seconds: 20));
      if (response.statusCode == 401) {
        await _secureStorage.delete(key: _sessionKey);
        if (mounted) {
          setState(() {
            _token = null;
            _accountEmail = null;
            _watchlist = [];
            _researchHistory = [];
          });
        }
        return;
      }
      if (response.statusCode != 200) {
        throw Exception('Research history unavailable (${response.statusCode})');
      }
      final rows = jsonDecode(response.body) as List;
      if (mounted) {
          setState(() {
            _researchHistory =
                rows.map((e) => Map<String, dynamic>.from(e as Map)).toList();
          });
        }
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _historyBusy = false);
    }
  }

  Future<void> _runResearch() async {
    final symbol = _researchTicker.text.trim().toUpperCase();
    final question = _researchQuestion.text.trim();
    if (!RegExp(r'^[A-Z][A-Z0-9.-]{0,14}$').hasMatch(symbol)) {
      setState(() => _error = 'Enter a valid US ticker symbol.');
      return;
    }
    if (question.isEmpty || question.length > 1000) {
      setState(() => _error = 'Enter a research question (maximum 1,000 characters).');
      return;
    }
    if (_token == null) {
      setState(() => _error = 'Sign in to run and save private AI research.');
      return;
    }
    setState(() { _researchBusy = true; _error = null; _latestResearch = null; });
    try {
      final response = await http.post(
        Uri.parse('${AppConfig.apiBaseUrl}/api/v1/research'),
        headers: _headers,
        body: jsonEncode({
          'ticker': symbol,
          'market': 'US',
          'horizon': _researchHorizon,
          'question': question,
          'depth': _researchDepth,
        }),
      ).timeout(const Duration(seconds: 180));
      final body = jsonDecode(response.body) as Map<String, dynamic>;
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw Exception(body['detail'] ?? 'Research request failed (${response.statusCode})');
      }
      if (mounted) setState(() => _latestResearch = body);
      await _loadResearchHistory();
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _researchBusy = false);
    }
  }
  Future<void> _deleteResearchRun(int id) async {
    try {
      final response = await http.delete(
        Uri.parse('${AppConfig.apiBaseUrl}/api/v1/research/history/$id'),
        headers: _headers,
      ).timeout(const Duration(seconds: 15));
      if (response.statusCode != 204) {
        throw Exception('Could not delete saved research (${response.statusCode})');
      }
      if (mounted) {
          setState(() {
            _researchHistory.removeWhere((item) => item['id'] == id);
          });
        }
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    }
  }

  Future<void> _addTicker() async {
    final symbol = _ticker.text.trim().toUpperCase();
    if (symbol.isEmpty || _token == null) return;
    setState(() { _busy = true; _error = null; });
    try {
      final response = await http.post(
        Uri.parse('${AppConfig.apiBaseUrl}/api/v1/watchlist/$symbol'),
        headers: _headers,
      );
      final body = response.body.isNotEmpty ? jsonDecode(response.body) : {};
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw Exception(body['detail'] ?? 'Could not save ticker');
      }
      _ticker.clear();
      await _loadWatchlist();
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _removeTicker(String symbol) async {
    try {
      final response = await http.delete(
        Uri.parse('${AppConfig.apiBaseUrl}/api/v1/watchlist/$symbol'),
        headers: _headers,
      );
      if (response.statusCode != 204) throw Exception('Could not remove ticker');
      await _loadWatchlist();
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    }
  }

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    _ticker.dispose();
    _researchTicker.dispose();
    _researchQuestion.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Card(
    color: _panel,
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('YOUR ALPHAMIND ACCOUNT',
          style: TextStyle(fontSize: 11, letterSpacing: 1.5, color: _muted)),
        const SizedBox(height: 8),
        if (_token == null) ...[
          Text(_registerMode ? 'Create your account' : 'Sign in to sync your watchlist',
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
          const SizedBox(height: 10),
          TextField(controller: _email, keyboardType: TextInputType.emailAddress,
            decoration: const InputDecoration(labelText: 'Email', border: OutlineInputBorder(), isDense: true)),
          const SizedBox(height: 8),
          TextField(controller: _password, obscureText: true,
            decoration: InputDecoration(labelText: 'Password',
              helperText: _registerMode ? 'Use at least 10 characters.' : null,
              border: const OutlineInputBorder(), isDense: true)),
          const SizedBox(height: 10),
          Row(children: [
            Expanded(child: FilledButton(
              onPressed: _busy ? null : _authenticate,
              child: Text(_busy ? 'Please wait…' : _registerMode ? 'Create account' : 'Sign in'))),
            TextButton(onPressed: _busy ? null : () => setState(() {
              _registerMode = !_registerMode; _error = null;
            }), child: Text(_registerMode ? 'Sign in' : 'Register')),
          ]),
          const Text('Accounts require the app owner to configure PostgreSQL and a JWT secret on the API.',
            style: TextStyle(color: Colors.white54, fontSize: 10)),
        ] else ...[
          Row(children: [
            Expanded(child: Text(_accountEmail ?? 'Signed in',
              style: const TextStyle(fontWeight: FontWeight.bold))),
            TextButton(onPressed: () async {
              await _secureStorage.delete(key: _sessionKey);
              if (mounted) {
                setState(() {
                  _token = null; _accountEmail = null; _watchlist = []; _researchHistory = []; _latestResearch = null; _error = null;
                });
              }
            }, child: const Text('Sign out')),
          ]),
          const Divider(height: 24),
          const Text('AI MARKET RESEARCH',
            style: TextStyle(fontSize: 11, letterSpacing: 1.5, color: _muted)),
          const SizedBox(height: 8),
          const Text('Ask the research agents',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          TextField(controller: _researchTicker,
            textCapitalization: TextCapitalization.characters,
            decoration: const InputDecoration(labelText: 'US ticker', hintText: 'AAPL',
              border: OutlineInputBorder(), isDense: true)),
          const SizedBox(height: 8),
          TextField(controller: _researchQuestion, maxLength: 1000, minLines: 2, maxLines: 4,
            decoration: const InputDecoration(labelText: 'Research question',
              border: OutlineInputBorder(), alignLabelWithHint: true)),
          const SizedBox(height: 8),
          SegmentedButton<String>(
            segments: const [
              ButtonSegment(value: 'intraday', label: Text('Intraday')),
              ButtonSegment(value: 'swing', label: Text('Swing')),
            ],
            selected: {_researchHorizon},
            onSelectionChanged: _researchBusy ? null : (v) => setState(() => _researchHorizon = v.first),
          ),
          const SizedBox(height: 8),
          Row(children: [
            const Text('Depth', style: TextStyle(color: _muted, fontSize: 12)),
            const SizedBox(width: 10),
            Expanded(child: SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'lean', label: Text('Lean')),
                ButtonSegment(value: 'deep', label: Text('Deep')),
              ],
              selected: {_researchDepth},
              onSelectionChanged: _researchBusy ? null : (v) => setState(() => _researchDepth = v.first),
            )),
          ]),
          const SizedBox(height: 8),
          SizedBox(width: double.infinity, child: FilledButton.icon(
            onPressed: _researchBusy ? null : _runResearch,
            icon: _researchBusy
                ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.auto_awesome),
            label: Text(_researchBusy ? 'Researching…' : 'Run AI research'),
          )),
          if (_latestResearch != null) ...[
            const SizedBox(height: 12),
            Container(width: double.infinity, padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: const Color(0xFF0D1822),
                borderRadius: BorderRadius.circular(10), border: Border.all(color: Colors.white10)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${_latestResearch!['ticker']} · ${_latestResearch!['horizon']} · ${_latestResearch!['status']}',
                  style: const TextStyle(fontWeight: FontWeight.bold, color: _mint)),
                const SizedBox(height: 8),
                SelectableText(_latestResearch!['analysis']?.toString() ?? '',
                  style: const TextStyle(fontSize: 12, height: 1.45)),
                const SizedBox(height: 8),
                Text(_latestResearch!['disclaimer']?.toString() ??
                    'AI-generated research, not investment advice.',
                  style: const TextStyle(fontSize: 10, color: Color(0xFFFFC66D))),
              ]),
            ),
          ],
          const SizedBox(height: 16),
          Row(children: [
            Expanded(child: TextField(controller: _ticker,
              textCapitalization: TextCapitalization.characters,
              decoration: const InputDecoration(labelText: 'Add US ticker',
                hintText: 'NVDA', border: OutlineInputBorder(), isDense: true))),
            const SizedBox(width: 8),
            FilledButton(onPressed: _busy ? null : _addTicker, child: const Text('Add')),
          ]),
          const SizedBox(height: 8),
          if (_watchlist.isEmpty)
            const Text('Your watchlist is empty. Add a ticker to get started.',
              style: TextStyle(color: _muted, fontSize: 12)),
          ..._watchlist.map((symbol) => ListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.bookmark, color: _mint, size: 18),
            title: Text(symbol),
            trailing: IconButton(
              tooltip: 'Remove $symbol',
              onPressed: () => _removeTicker(symbol),
              icon: const Icon(Icons.close, size: 18),
            ),
          )),
          const Divider(height: 24),
          Row(children: [
            const Expanded(child: Text('SAVED RESEARCH',
              style: TextStyle(fontSize: 11, letterSpacing: 1.5, color: _muted))),
            IconButton(
              tooltip: 'Refresh research history',
              onPressed: _historyBusy ? null : _loadResearchHistory,
              icon: const Icon(Icons.refresh, size: 18),
            ),
          ]),
          if (_historyBusy && _researchHistory.isEmpty)
            const Padding(padding: EdgeInsets.all(12),
              child: Center(child: CircularProgressIndicator())),
          if (!_historyBusy && _researchHistory.isEmpty)
            const Text('Your saved research will appear here after an authenticated research run.',
              style: TextStyle(color: _muted, fontSize: 12)),
          ..._researchHistory.map((item) {
            final id = (item['id'] as num).toInt();
            final created = DateTime.tryParse(item['created_at']?.toString() ?? '');
            final dateLabel = created == null ? 'Date unavailable'
                : created.toLocal().toString().substring(0, 16);
            return ExpansionTile(
              tilePadding: EdgeInsets.zero,
              title: Text('${item['ticker'] ?? '—'} · ${item['horizon'] ?? '—'}',
                style: const TextStyle(fontWeight: FontWeight.bold)),
              subtitle: Text(dateLabel, style: const TextStyle(color: _muted, fontSize: 11)),
              trailing: IconButton(
                tooltip: 'Delete saved research',
                onPressed: () => _deleteResearchRun(id),
                icon: const Icon(Icons.delete_outline, size: 18),
              ),
              children: [
                Align(alignment: Alignment.centerLeft,
                  child: Text(item['question']?.toString() ?? '',
                    style: const TextStyle(color: Colors.white70, fontSize: 12))),
                const SizedBox(height: 8),
                Container(width: double.infinity, padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(color: const Color(0xFF0D1822),
                    borderRadius: BorderRadius.circular(10)),
                  child: SelectableText(item['analysis']?.toString() ?? '',
                    style: const TextStyle(fontSize: 12, height: 1.45))),
              ],
            );
          }),
        ],
        if (_error != null) ...[
          const SizedBox(height: 8),
          Text(_error!, style: const TextStyle(color: Color(0xFFFF9999), fontSize: 11)),
        ],
      ]),
    ),
  );
}

class _MarketAnalysisPanel extends StatefulWidget {
  const _MarketAnalysisPanel();
  @override
  State<_MarketAnalysisPanel> createState() => _MarketAnalysisPanelState();
}

class _MarketAnalysisPanelState extends State<_MarketAnalysisPanel> {
  final _ticker = TextEditingController(text: 'AAPL');
  String _horizon = 'swing';
  bool _busy = false;
  String? _error;
  Map<String, dynamic>? _result;

  Future<void> _analyse() async {
    final ticker = _ticker.text.trim().toUpperCase();
    if (ticker.isEmpty) return;
    setState(() { _busy = true; _error = null; _result = null; });
    try {
      final uri = Uri.parse('${AppConfig.apiBaseUrl}/api/v1/market/$ticker/analysis')
          .replace(queryParameters: {'market': 'US', 'horizon': _horizon});
      final response = await http.get(uri).timeout(const Duration(seconds: 30));
      final body = jsonDecode(response.body) as Map<String, dynamic>;
      if (response.statusCode != 200) throw Exception(body['detail'] ?? 'Analysis unavailable');
      if (mounted) setState(() => _result = body);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  void dispose() { _ticker.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) => Card(
    color: _panel,
    child: Padding(padding: const EdgeInsets.all(16), child: Column(
      crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('SINGLE STOCK ANALYSIS', style: TextStyle(fontSize: 11, letterSpacing: 1.5, color: _muted)),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(child: TextField(controller: _ticker, textCapitalization: TextCapitalization.characters,
            decoration: const InputDecoration(labelText: 'US ticker', hintText: 'AAPL',
              border: OutlineInputBorder(), isDense: true))),
          const SizedBox(width: 8),
          FilledButton(onPressed: _busy ? null : _analyse,
            child: _busy ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
              : const Text('Analyse')),
        ]),
        const SizedBox(height: 8),
        SegmentedButton<String>(
          segments: const [ButtonSegment(value: 'intraday', label: Text('Intraday')),
            ButtonSegment(value: 'swing', label: Text('Swing'))],
          selected: {_horizon}, onSelectionChanged: (v) => setState(() => _horizon = v.first)),
        if (_error != null) ...[const SizedBox(height: 10),
          Text(_error!, style: const TextStyle(color: Color(0xFFFF9999), fontSize: 12))],
        if (_result != null) ...[
          const SizedBox(height: 14),
          Row(children: [
            Expanded(child: Text('${_result!['ticker']} · US · ${_result!['horizon']}',
              style: const TextStyle(fontWeight: FontWeight.bold))),
            Text((_result!['direction'] as String? ?? 'neutral').toUpperCase(),
              style: const TextStyle(color: _mint, fontWeight: FontWeight.bold)),
          ]),
          const SizedBox(height: 8),
          Text('Alignment score: ${_result!['score']}/100 — not a probability',
            style: const TextStyle(color: Colors.white70)),
          const SizedBox(height: 8),
          Text('RSI 14: ${_result!['indicators']?['rsi14']}  ·  SMA 20: ${_result!['indicators']?['sma20']}',
            style: const TextStyle(fontSize: 12, color: _muted)),
          Text('Provider: ${_result!['data']?['provider']} · Latest bar: ${_result!['data']?['latest_bar_at']}',
            style: const TextStyle(fontSize: 11, color: Colors.white54)),
          const SizedBox(height: 8),
          const Text('Research-only heuristic. Not a validated prediction or investment advice.',
            style: TextStyle(fontSize: 11, color: Color(0xFFFFC66D))),
        ],
      ],
    )),
  );
}


class _BacktestPanel extends StatefulWidget {
  const _BacktestPanel();
  @override
  State<_BacktestPanel> createState() => _BacktestPanelState();
}

class _BacktestPanelState extends State<_BacktestPanel> {
  final _ticker = TextEditingController(text: 'AAPL');
  final _cost = TextEditingController(text: '5');
  bool _busy = false;
  String? _error;
  Map<String, dynamic>? _result;

  Future<void> _runBacktest() async {
    final symbol = _ticker.text.trim().toUpperCase();
    final cost = double.tryParse(_cost.text.trim());
    if (!RegExp(r'^[A-Z][A-Z0-9.-]{0,14}$').hasMatch(symbol)) {
      setState(() => _error = 'Enter a valid US ticker symbol.');
      return;
    }
    if (cost == null || cost < 0 || cost > 100) {
      setState(() => _error = 'Trading cost must be between 0 and 100 basis points.');
      return;
    }
    setState(() { _busy = true; _error = null; _result = null; });
    try {
      final uri = Uri.parse('${AppConfig.apiBaseUrl}/api/v1/market/$symbol/backtest')
          .replace(queryParameters: {'market': 'US', 'horizon': 'swing', 'cost_bps': cost.toString()});
      final response = await http.get(uri).timeout(const Duration(seconds: 45));
      final body = jsonDecode(response.body) as Map<String, dynamic>;
      if (response.statusCode != 200) throw Exception(body['detail'] ?? 'Backtest unavailable');
      if (mounted) setState(() => _result = body);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  void dispose() { _ticker.dispose(); _cost.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) => Card(
    color: _panel,
    child: Padding(padding: const EdgeInsets.all(16), child: Column(
      crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('HISTORICAL STRATEGY TEST', style: TextStyle(fontSize: 11, letterSpacing: 1.5, color: _muted)),
        const SizedBox(height: 8),
        const Text('Test a simple moving-average rule', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        const SizedBox(height: 6),
        const Text('Daily US bars · SMA20/SMA50 long/flat · compared with buy-and-hold.',
          style: TextStyle(color: _muted, fontSize: 12)),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(flex: 2, child: TextField(controller: _ticker,
            textCapitalization: TextCapitalization.characters,
            decoration: const InputDecoration(labelText: 'US ticker', border: OutlineInputBorder(), isDense: true))),
          const SizedBox(width: 8),
          Expanded(child: TextField(controller: _cost, keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(labelText: 'Cost (bps)', border: OutlineInputBorder(), isDense: true))),
        ]),
        const SizedBox(height: 10),
        SizedBox(width: double.infinity, child: FilledButton.icon(
          onPressed: _busy ? null : _runBacktest,
          icon: _busy ? const SizedBox(width: 15, height: 15, child: CircularProgressIndicator(strokeWidth: 2))
              : const Icon(Icons.science_outlined, size: 17),
          label: Text(_busy ? 'Testing…' : 'Run historical test'))),
        if (_error != null) ...[
          const SizedBox(height: 10),
          Text(_error!, style: const TextStyle(color: Color(0xFFFF9999), fontSize: 12)),
        ],
        if (_result != null) ...[
          const SizedBox(height: 14),
          Text('${_result!['ticker']} · ${_result!['observations']} return periods',
            style: const TextStyle(fontWeight: FontWeight.bold)),
          const SizedBox(height: 10),
          _backtestMetrics('SMA20 / SMA50 strategy', _result!['strategy'] as Map<String, dynamic>),
          const SizedBox(height: 8),
          _backtestMetrics('Buy-and-hold benchmark', _result!['buy_and_hold_benchmark'] as Map<String, dynamic>),
          const SizedBox(height: 8),
          Text('Market exposure: ${_result!['exposure_pct']}% · Cost: ${_result!['cost_bps_per_position_change']} bps per position change',
            style: const TextStyle(color: Colors.white70, fontSize: 11)),
          const SizedBox(height: 10),
          const Text('Historical simulation only. Simplified execution; excludes spreads, slippage, taxes, corporate actions and survivorship bias. Past results do not establish a trading edge.',
            style: TextStyle(color: Color(0xFFFFC66D), fontSize: 11)),
        ],
      ],
    )),
  );

  Widget _backtestMetrics(String label, Map<String, dynamic> metrics) => Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(color: const Color(0xFF0D1822), borderRadius: BorderRadius.circular(10)),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(label, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
      const SizedBox(height: 8),
      Wrap(spacing: 16, runSpacing: 8, children: [
        _metric('Return', '${metrics['total_return_pct']}%'),
        _metric('Max drawdown', '${metrics['max_drawdown_pct']}%'),
        _metric('Positive periods', '${metrics['positive_periods_pct']}%'),
      ]),
    ]),
  );

  Widget _metric(String label, dynamic value) => Text('$label: $value',
    style: const TextStyle(color: Colors.white70, fontSize: 11));
}

class _SignalCard extends StatelessWidget {
  final Signal signal;
  final Color color;
  const _SignalCard({required this.signal, required this.color});
  @override
  Widget build(BuildContext context) => Card(
    margin: const EdgeInsets.only(bottom: 12), color: _panel,
    child: Padding(padding: const EdgeInsets.all(16), child: Column(
      crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text(signal.ticker, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold))),
          Text(signal.direction.toUpperCase(), style: TextStyle(color: color, fontWeight: FontWeight.bold)),
        ]),
        const SizedBox(height: 4),
        Text('${signal.company} · ${signal.market} · ${signal.horizon}',
          style: const TextStyle(color: _muted, fontSize: 12)),
        const SizedBox(height: 14),
        Row(children: [
          Expanded(child: ClipRRect(borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(value: (signal.score / 100).clamp(0, 1),
              minHeight: 7, backgroundColor: Colors.white12, color: color))),
          const SizedBox(width: 12),
          Text('${signal.score}/100', style: const TextStyle(fontWeight: FontWeight.bold)),
        ]),
        const SizedBox(height: 10),
        Text(signal.summary, style: const TextStyle(color: Colors.white70)),
        const SizedBox(height: 8),
        Text(signal.status, style: const TextStyle(color: Color(0xFFFFC66D), fontSize: 10, letterSpacing: 1.5)),
      ],
    )),
  );
}
).hasMatch(symbol)) {
      setState(() => _error = 'Enter a valid US ticker symbol.');
      return;
    }
    setState(() { _busy = true; _error = null; _result = null; });
    try {
      final uri = Uri.parse('${AppConfig.apiBaseUrl}/api/v1/market/$symbol/fundamentals');
      final response = await http.get(uri).timeout(const Duration(seconds: 20));
      final body = jsonDecode(response.body) as Map<String, dynamic>;
      if (response.statusCode != 200) throw Exception(body['detail'] ?? 'Fundamentals unavailable');
      if (mounted) setState(() => _result = body);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _money(dynamic value) {
    if (value is! num) return '—';
    final absolute = value.abs();
    if (absolute >= 1e12) return '${(value / 1e12).toStringAsFixed(2)}T';
    if (absolute >= 1e9) return '${(value / 1e9).toStringAsFixed(2)}B';
    if (absolute >= 1e6) return '${(value / 1e6).toStringAsFixed(1)}M';
    return value.toStringAsFixed(2);
  }

  String _number(dynamic value) => value is num ? value.toStringAsFixed(2) : '—';
  String _percent(dynamic value) => value is num ? '${(value * 100).toStringAsFixed(1)}%' : '—';

  Widget _metric(String label, String value) => SizedBox(
    width: 142,
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(label, style: const TextStyle(color: Colors.white54, fontSize: 10)),
      const SizedBox(height: 3),
      Text(value, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
    ]),
  );

  @override
  void dispose() { _ticker.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) => Card(
    color: _panel,
    child: Padding(padding: const EdgeInsets.all(16), child: Column(
      crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('COMPANY FUNDAMENTALS', style: TextStyle(fontSize: 11, letterSpacing: 1.5, color: _muted)),
        const SizedBox(height: 7),
        const Text('Look beyond the price chart', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        const SizedBox(height: 6),
        const Text('Provider-reported valuation, growth, profitability and balance-sheet metrics.',
          style: TextStyle(color: _muted, fontSize: 12)),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(child: TextField(controller: _ticker, textCapitalization: TextCapitalization.characters,
            decoration: const InputDecoration(labelText: 'US ticker', border: OutlineInputBorder(), isDense: true))),
          const SizedBox(width: 8),
          FilledButton.icon(onPressed: _busy ? null : _load,
            icon: _busy ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.assessment_outlined, size: 17),
            label: Text(_busy ? 'Loading' : 'Load')),
        ]),
        if (_error != null) ...[
          const SizedBox(height: 10),
          Text(_error!, style: const TextStyle(color: Color(0xFFFF9999), fontSize: 12)),
        ],
        if (_result != null) ...[
          const SizedBox(height: 14),
          Text('${_result!['company'] ?? _result!['ticker']} · ${_result!['exchange'] ?? 'Exchange unavailable'}',
            style: const TextStyle(fontWeight: FontWeight.bold)),
          const SizedBox(height: 12),
          Builder(builder: (context) {
            final valuation = Map<String, dynamic>.from(_result!['valuations'] as Map? ?? {});
            final profitability = Map<String, dynamic>.from(_result!['profitability'] as Map? ?? {});
            final growth = Map<String, dynamic>.from(_result!['growth'] as Map? ?? {});
            final trading = Map<String, dynamic>.from(_result!['trading'] as Map? ?? {});
            return Wrap(spacing: 16, runSpacing: 14, children: [
              _metric('Market cap', _money(valuation['market_capitalization'])),
              _metric('Trailing P/E', _number(valuation['trailing_pe'])),
              _metric('Forward P/E', _number(valuation['forward_pe'])),
              _metric('Revenue (TTM)', _money(growth['revenue_ttm'])),
              _metric('Gross margin', _percent(profitability['gross_margin'])),
              _metric('Operating margin', _percent(profitability['operating_margin'])),
              _metric('Return on equity', _percent(profitability['return_on_equity_ttm'])),
              _metric('Beta', _number(trading['beta'])),
              _metric('52-week range', '${_number(trading['fifty_two_week_low'])} – ${_number(trading['fifty_two_week_high'])}'),
            ]);
          }),
          const SizedBox(height: 12),
          Text('Twelve Data · retrieved ${_result!['retrieved_at']?.toString().replaceFirst('T', ' ').split('.').first ?? 'timestamp unavailable'} UTC',
            style: const TextStyle(color: Colors.white38, fontSize: 10)),
          const SizedBox(height: 6),
          const Text('Provider data can be delayed or revised. Metrics are descriptive, not a valuation or recommendation.',
            style: TextStyle(color: Color(0xFFFFC66D), fontSize: 10)),
        ],
      ],
    )),
  );
}

class _AccountWatchlistPanel extends StatefulWidget {
  const _AccountWatchlistPanel();
  @override
  State<_AccountWatchlistPanel> createState() => _AccountWatchlistPanelState();
}

class _AccountWatchlistPanelState extends State<_AccountWatchlistPanel> {
  static const _secureStorage = FlutterSecureStorage();
  static const _sessionKey = 'alphamind_access_token';
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _ticker = TextEditingController();
  final _researchTicker = TextEditingController(text: 'AAPL');
  final _researchQuestion = TextEditingController(text: 'What are the key drivers and risks for this setup?');
  String _researchHorizon = 'swing';
  String _researchDepth = 'lean';
  bool _researchBusy = false;
  Map<String, dynamic>? _latestResearch;
  String? _token;
  String? _accountEmail;
  String? _error;
  bool _registerMode = false;
  bool _busy = false;
  List<String> _watchlist = [];
  List<Map<String, dynamic>> _researchHistory = [];
  bool _historyBusy = false;

  @override
  void initState() {
    super.initState();
    _restoreSession();
  }

  Future<void> _restoreSession() async {
    try {
      final savedToken = await _secureStorage.read(key: _sessionKey);
      if (savedToken == null || savedToken.isEmpty || !mounted) return;
      setState(() { _token = savedToken; _busy = true; });
      final response = await http.get(
        Uri.parse('${AppConfig.apiBaseUrl}/api/v1/auth/me'),
        headers: {'Authorization': 'Bearer $savedToken'},
      ).timeout(const Duration(seconds: 15));
      if (response.statusCode != 200) {
        await _secureStorage.delete(key: _sessionKey);
        if (mounted) setState(() { _token = null; _accountEmail = null; });
        return;
      }
      final user = jsonDecode(response.body) as Map<String, dynamic>;
      if (!mounted) return;
      setState(() => _accountEmail = user['email']?.toString());
      await _loadWatchlist();
      await _loadResearchHistory();
    } catch (_) {
      // Keep the saved session for transient network failures; the next app
      // launch can retry validation without forcing the user to sign in again.
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Map<String, String> get _headers => {
    'Authorization': 'Bearer $_token',
    'Content-Type': 'application/json',
  };

  Future<void> _authenticate() async {
    setState(() { _busy = true; _error = null; });
    try {
      final action = _registerMode ? 'register' : 'login';
      final response = await http.post(
        Uri.parse('${AppConfig.apiBaseUrl}/api/v1/auth/$action'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'email': _email.text.trim(), 'password': _password.text}),
      ).timeout(const Duration(seconds: 20));
      final body = jsonDecode(response.body) as Map<String, dynamic>;
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw Exception(body['detail'] ?? 'Authentication failed');
      }
      final accessToken = body['access_token'] as String;
      await _secureStorage.write(key: _sessionKey, value: accessToken);
      if (!mounted) return;
      setState(() {
        _token = accessToken;
        final userData = body['user'];
        _accountEmail = userData is Map ? userData['email']?.toString() : null;
      });
      await _loadWatchlist();
      await _loadResearchHistory();
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _loadWatchlist() async {
    if (_token == null) return;
    try {
      final response = await http.get(
        Uri.parse('${AppConfig.apiBaseUrl}/api/v1/watchlist'),
        headers: _headers,
      );
      if (response.statusCode == 401) {
        await _secureStorage.delete(key: _sessionKey);
        if (mounted) setState(() { _token = null; _accountEmail = null; _watchlist = []; _researchHistory = []; _latestResearch = null; });
        return;
      }
      if (response.statusCode != 200) throw Exception('Watchlist unavailable (${response.statusCode})');
      final rows = jsonDecode(response.body) as List;
      if (mounted) setState(() => _watchlist = rows.map((e) => e['ticker'].toString()).toList());
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    }
  }

  Future<void> _loadResearchHistory() async {
    if (_token == null) return;
    if (mounted) setState(() => _historyBusy = true);
    try {
      final response = await http.get(
        Uri.parse('${AppConfig.apiBaseUrl}/api/v1/research/history?limit=50'),
        headers: _headers,
      ).timeout(const Duration(seconds: 20));
      if (response.statusCode == 401) {
        await _secureStorage.delete(key: _sessionKey);
        if (mounted) {
          setState(() {
            _token = null;
            _accountEmail = null;
            _watchlist = [];
            _researchHistory = [];
          });
        }
        return;
      }
      if (response.statusCode != 200) {
        throw Exception('Research history unavailable (${response.statusCode})');
      }
      final rows = jsonDecode(response.body) as List;
      if (mounted) {
          setState(() {
            _researchHistory =
                rows.map((e) => Map<String, dynamic>.from(e as Map)).toList();
          });
        }
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _historyBusy = false);
    }
  }

  Future<void> _runResearch() async {
    final symbol = _researchTicker.text.trim().toUpperCase();
    final question = _researchQuestion.text.trim();
    if (!RegExp(r'^[A-Z][A-Z0-9.-]{0,14}$').hasMatch(symbol)) {
      setState(() => _error = 'Enter a valid US ticker symbol.');
      return;
    }
    if (question.isEmpty || question.length > 1000) {
      setState(() => _error = 'Enter a research question (maximum 1,000 characters).');
      return;
    }
    if (_token == null) {
      setState(() => _error = 'Sign in to run and save private AI research.');
      return;
    }
    setState(() { _researchBusy = true; _error = null; _latestResearch = null; });
    try {
      final response = await http.post(
        Uri.parse('${AppConfig.apiBaseUrl}/api/v1/research'),
        headers: _headers,
        body: jsonEncode({
          'ticker': symbol,
          'market': 'US',
          'horizon': _researchHorizon,
          'question': question,
          'depth': _researchDepth,
        }),
      ).timeout(const Duration(seconds: 180));
      final body = jsonDecode(response.body) as Map<String, dynamic>;
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw Exception(body['detail'] ?? 'Research request failed (${response.statusCode})');
      }
      if (mounted) setState(() => _latestResearch = body);
      await _loadResearchHistory();
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _researchBusy = false);
    }
  }
  Future<void> _deleteResearchRun(int id) async {
    try {
      final response = await http.delete(
        Uri.parse('${AppConfig.apiBaseUrl}/api/v1/research/history/$id'),
        headers: _headers,
      ).timeout(const Duration(seconds: 15));
      if (response.statusCode != 204) {
        throw Exception('Could not delete saved research (${response.statusCode})');
      }
      if (mounted) {
          setState(() {
            _researchHistory.removeWhere((item) => item['id'] == id);
          });
        }
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    }
  }

  Future<void> _addTicker() async {
    final symbol = _ticker.text.trim().toUpperCase();
    if (symbol.isEmpty || _token == null) return;
    setState(() { _busy = true; _error = null; });
    try {
      final response = await http.post(
        Uri.parse('${AppConfig.apiBaseUrl}/api/v1/watchlist/$symbol'),
        headers: _headers,
      );
      final body = response.body.isNotEmpty ? jsonDecode(response.body) : {};
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw Exception(body['detail'] ?? 'Could not save ticker');
      }
      _ticker.clear();
      await _loadWatchlist();
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _removeTicker(String symbol) async {
    try {
      final response = await http.delete(
        Uri.parse('${AppConfig.apiBaseUrl}/api/v1/watchlist/$symbol'),
        headers: _headers,
      );
      if (response.statusCode != 204) throw Exception('Could not remove ticker');
      await _loadWatchlist();
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    }
  }

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    _ticker.dispose();
    _researchTicker.dispose();
    _researchQuestion.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Card(
    color: _panel,
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('YOUR ALPHAMIND ACCOUNT',
          style: TextStyle(fontSize: 11, letterSpacing: 1.5, color: _muted)),
        const SizedBox(height: 8),
        if (_token == null) ...[
          Text(_registerMode ? 'Create your account' : 'Sign in to sync your watchlist',
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
          const SizedBox(height: 10),
          TextField(controller: _email, keyboardType: TextInputType.emailAddress,
            decoration: const InputDecoration(labelText: 'Email', border: OutlineInputBorder(), isDense: true)),
          const SizedBox(height: 8),
          TextField(controller: _password, obscureText: true,
            decoration: InputDecoration(labelText: 'Password',
              helperText: _registerMode ? 'Use at least 10 characters.' : null,
              border: const OutlineInputBorder(), isDense: true)),
          const SizedBox(height: 10),
          Row(children: [
            Expanded(child: FilledButton(
              onPressed: _busy ? null : _authenticate,
              child: Text(_busy ? 'Please wait…' : _registerMode ? 'Create account' : 'Sign in'))),
            TextButton(onPressed: _busy ? null : () => setState(() {
              _registerMode = !_registerMode; _error = null;
            }), child: Text(_registerMode ? 'Sign in' : 'Register')),
          ]),
          const Text('Accounts require the app owner to configure PostgreSQL and a JWT secret on the API.',
            style: TextStyle(color: Colors.white54, fontSize: 10)),
        ] else ...[
          Row(children: [
            Expanded(child: Text(_accountEmail ?? 'Signed in',
              style: const TextStyle(fontWeight: FontWeight.bold))),
            TextButton(onPressed: () async {
              await _secureStorage.delete(key: _sessionKey);
              if (mounted) {
                setState(() {
                  _token = null; _accountEmail = null; _watchlist = []; _researchHistory = []; _latestResearch = null; _error = null;
                });
              }
            }, child: const Text('Sign out')),
          ]),
          const Divider(height: 24),
          const Text('AI MARKET RESEARCH',
            style: TextStyle(fontSize: 11, letterSpacing: 1.5, color: _muted)),
          const SizedBox(height: 8),
          const Text('Ask the research agents',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          TextField(controller: _researchTicker,
            textCapitalization: TextCapitalization.characters,
            decoration: const InputDecoration(labelText: 'US ticker', hintText: 'AAPL',
              border: OutlineInputBorder(), isDense: true)),
          const SizedBox(height: 8),
          TextField(controller: _researchQuestion, maxLength: 1000, minLines: 2, maxLines: 4,
            decoration: const InputDecoration(labelText: 'Research question',
              border: OutlineInputBorder(), alignLabelWithHint: true)),
          const SizedBox(height: 8),
          SegmentedButton<String>(
            segments: const [
              ButtonSegment(value: 'intraday', label: Text('Intraday')),
              ButtonSegment(value: 'swing', label: Text('Swing')),
            ],
            selected: {_researchHorizon},
            onSelectionChanged: _researchBusy ? null : (v) => setState(() => _researchHorizon = v.first),
          ),
          const SizedBox(height: 8),
          Row(children: [
            const Text('Depth', style: TextStyle(color: _muted, fontSize: 12)),
            const SizedBox(width: 10),
            Expanded(child: SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'lean', label: Text('Lean')),
                ButtonSegment(value: 'deep', label: Text('Deep')),
              ],
              selected: {_researchDepth},
              onSelectionChanged: _researchBusy ? null : (v) => setState(() => _researchDepth = v.first),
            )),
          ]),
          const SizedBox(height: 8),
          SizedBox(width: double.infinity, child: FilledButton.icon(
            onPressed: _researchBusy ? null : _runResearch,
            icon: _researchBusy
                ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.auto_awesome),
            label: Text(_researchBusy ? 'Researching…' : 'Run AI research'),
          )),
          if (_latestResearch != null) ...[
            const SizedBox(height: 12),
            Container(width: double.infinity, padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: const Color(0xFF0D1822),
                borderRadius: BorderRadius.circular(10), border: Border.all(color: Colors.white10)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${_latestResearch!['ticker']} · ${_latestResearch!['horizon']} · ${_latestResearch!['status']}',
                  style: const TextStyle(fontWeight: FontWeight.bold, color: _mint)),
                const SizedBox(height: 8),
                SelectableText(_latestResearch!['analysis']?.toString() ?? '',
                  style: const TextStyle(fontSize: 12, height: 1.45)),
                const SizedBox(height: 8),
                Text(_latestResearch!['disclaimer']?.toString() ??
                    'AI-generated research, not investment advice.',
                  style: const TextStyle(fontSize: 10, color: Color(0xFFFFC66D))),
              ]),
            ),
          ],
          const SizedBox(height: 16),
          Row(children: [
            Expanded(child: TextField(controller: _ticker,
              textCapitalization: TextCapitalization.characters,
              decoration: const InputDecoration(labelText: 'Add US ticker',
                hintText: 'NVDA', border: OutlineInputBorder(), isDense: true))),
            const SizedBox(width: 8),
            FilledButton(onPressed: _busy ? null : _addTicker, child: const Text('Add')),
          ]),
          const SizedBox(height: 8),
          if (_watchlist.isEmpty)
            const Text('Your watchlist is empty. Add a ticker to get started.',
              style: TextStyle(color: _muted, fontSize: 12)),
          ..._watchlist.map((symbol) => ListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.bookmark, color: _mint, size: 18),
            title: Text(symbol),
            trailing: IconButton(
              tooltip: 'Remove $symbol',
              onPressed: () => _removeTicker(symbol),
              icon: const Icon(Icons.close, size: 18),
            ),
          )),
          const Divider(height: 24),
          Row(children: [
            const Expanded(child: Text('SAVED RESEARCH',
              style: TextStyle(fontSize: 11, letterSpacing: 1.5, color: _muted))),
            IconButton(
              tooltip: 'Refresh research history',
              onPressed: _historyBusy ? null : _loadResearchHistory,
              icon: const Icon(Icons.refresh, size: 18),
            ),
          ]),
          if (_historyBusy && _researchHistory.isEmpty)
            const Padding(padding: EdgeInsets.all(12),
              child: Center(child: CircularProgressIndicator())),
          if (!_historyBusy && _researchHistory.isEmpty)
            const Text('Your saved research will appear here after an authenticated research run.',
              style: TextStyle(color: _muted, fontSize: 12)),
          ..._researchHistory.map((item) {
            final id = (item['id'] as num).toInt();
            final created = DateTime.tryParse(item['created_at']?.toString() ?? '');
            final dateLabel = created == null ? 'Date unavailable'
                : created.toLocal().toString().substring(0, 16);
            return ExpansionTile(
              tilePadding: EdgeInsets.zero,
              title: Text('${item['ticker'] ?? '—'} · ${item['horizon'] ?? '—'}',
                style: const TextStyle(fontWeight: FontWeight.bold)),
              subtitle: Text(dateLabel, style: const TextStyle(color: _muted, fontSize: 11)),
              trailing: IconButton(
                tooltip: 'Delete saved research',
                onPressed: () => _deleteResearchRun(id),
                icon: const Icon(Icons.delete_outline, size: 18),
              ),
              children: [
                Align(alignment: Alignment.centerLeft,
                  child: Text(item['question']?.toString() ?? '',
                    style: const TextStyle(color: Colors.white70, fontSize: 12))),
                const SizedBox(height: 8),
                Container(width: double.infinity, padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(color: const Color(0xFF0D1822),
                    borderRadius: BorderRadius.circular(10)),
                  child: SelectableText(item['analysis']?.toString() ?? '',
                    style: const TextStyle(fontSize: 12, height: 1.45))),
              ],
            );
          }),
        ],
        if (_error != null) ...[
          const SizedBox(height: 8),
          Text(_error!, style: const TextStyle(color: Color(0xFFFF9999), fontSize: 11)),
        ],
      ]),
    ),
  );
}

class _MarketAnalysisPanel extends StatefulWidget {
  const _MarketAnalysisPanel();
  @override
  State<_MarketAnalysisPanel> createState() => _MarketAnalysisPanelState();
}

class _MarketAnalysisPanelState extends State<_MarketAnalysisPanel> {
  final _ticker = TextEditingController(text: 'AAPL');
  String _horizon = 'swing';
  bool _busy = false;
  String? _error;
  Map<String, dynamic>? _result;

  Future<void> _analyse() async {
    final ticker = _ticker.text.trim().toUpperCase();
    if (ticker.isEmpty) return;
    setState(() { _busy = true; _error = null; _result = null; });
    try {
      final uri = Uri.parse('${AppConfig.apiBaseUrl}/api/v1/market/$ticker/analysis')
          .replace(queryParameters: {'market': 'US', 'horizon': _horizon});
      final response = await http.get(uri).timeout(const Duration(seconds: 30));
      final body = jsonDecode(response.body) as Map<String, dynamic>;
      if (response.statusCode != 200) throw Exception(body['detail'] ?? 'Analysis unavailable');
      if (mounted) setState(() => _result = body);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  void dispose() { _ticker.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) => Card(
    color: _panel,
    child: Padding(padding: const EdgeInsets.all(16), child: Column(
      crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('SINGLE STOCK ANALYSIS', style: TextStyle(fontSize: 11, letterSpacing: 1.5, color: _muted)),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(child: TextField(controller: _ticker, textCapitalization: TextCapitalization.characters,
            decoration: const InputDecoration(labelText: 'US ticker', hintText: 'AAPL',
              border: OutlineInputBorder(), isDense: true))),
          const SizedBox(width: 8),
          FilledButton(onPressed: _busy ? null : _analyse,
            child: _busy ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
              : const Text('Analyse')),
        ]),
        const SizedBox(height: 8),
        SegmentedButton<String>(
          segments: const [ButtonSegment(value: 'intraday', label: Text('Intraday')),
            ButtonSegment(value: 'swing', label: Text('Swing'))],
          selected: {_horizon}, onSelectionChanged: (v) => setState(() => _horizon = v.first)),
        if (_error != null) ...[const SizedBox(height: 10),
          Text(_error!, style: const TextStyle(color: Color(0xFFFF9999), fontSize: 12))],
        if (_result != null) ...[
          const SizedBox(height: 14),
          Row(children: [
            Expanded(child: Text('${_result!['ticker']} · US · ${_result!['horizon']}',
              style: const TextStyle(fontWeight: FontWeight.bold))),
            Text((_result!['direction'] as String? ?? 'neutral').toUpperCase(),
              style: const TextStyle(color: _mint, fontWeight: FontWeight.bold)),
          ]),
          const SizedBox(height: 8),
          Text('Alignment score: ${_result!['score']}/100 — not a probability',
            style: const TextStyle(color: Colors.white70)),
          const SizedBox(height: 8),
          Text('RSI 14: ${_result!['indicators']?['rsi14']}  ·  SMA 20: ${_result!['indicators']?['sma20']}',
            style: const TextStyle(fontSize: 12, color: _muted)),
          Text('Provider: ${_result!['data']?['provider']} · Latest bar: ${_result!['data']?['latest_bar_at']}',
            style: const TextStyle(fontSize: 11, color: Colors.white54)),
          const SizedBox(height: 8),
          const Text('Research-only heuristic. Not a validated prediction or investment advice.',
            style: TextStyle(fontSize: 11, color: Color(0xFFFFC66D))),
        ],
      ],
    )),
  );
}


class _BacktestPanel extends StatefulWidget {
  const _BacktestPanel();
  @override
  State<_BacktestPanel> createState() => _BacktestPanelState();
}

class _BacktestPanelState extends State<_BacktestPanel> {
  final _ticker = TextEditingController(text: 'AAPL');
  final _cost = TextEditingController(text: '5');
  bool _busy = false;
  String? _error;
  Map<String, dynamic>? _result;

  Future<void> _runBacktest() async {
    final symbol = _ticker.text.trim().toUpperCase();
    final cost = double.tryParse(_cost.text.trim());
    if (!RegExp(r'^[A-Z][A-Z0-9.-]{0,14}$').hasMatch(symbol)) {
      setState(() => _error = 'Enter a valid US ticker symbol.');
      return;
    }
    if (cost == null || cost < 0 || cost > 100) {
      setState(() => _error = 'Trading cost must be between 0 and 100 basis points.');
      return;
    }
    setState(() { _busy = true; _error = null; _result = null; });
    try {
      final uri = Uri.parse('${AppConfig.apiBaseUrl}/api/v1/market/$symbol/backtest')
          .replace(queryParameters: {'market': 'US', 'horizon': 'swing', 'cost_bps': cost.toString()});
      final response = await http.get(uri).timeout(const Duration(seconds: 45));
      final body = jsonDecode(response.body) as Map<String, dynamic>;
      if (response.statusCode != 200) throw Exception(body['detail'] ?? 'Backtest unavailable');
      if (mounted) setState(() => _result = body);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  void dispose() { _ticker.dispose(); _cost.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) => Card(
    color: _panel,
    child: Padding(padding: const EdgeInsets.all(16), child: Column(
      crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('HISTORICAL STRATEGY TEST', style: TextStyle(fontSize: 11, letterSpacing: 1.5, color: _muted)),
        const SizedBox(height: 8),
        const Text('Test a simple moving-average rule', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        const SizedBox(height: 6),
        const Text('Daily US bars · SMA20/SMA50 long/flat · compared with buy-and-hold.',
          style: TextStyle(color: _muted, fontSize: 12)),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(flex: 2, child: TextField(controller: _ticker,
            textCapitalization: TextCapitalization.characters,
            decoration: const InputDecoration(labelText: 'US ticker', border: OutlineInputBorder(), isDense: true))),
          const SizedBox(width: 8),
          Expanded(child: TextField(controller: _cost, keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(labelText: 'Cost (bps)', border: OutlineInputBorder(), isDense: true))),
        ]),
        const SizedBox(height: 10),
        SizedBox(width: double.infinity, child: FilledButton.icon(
          onPressed: _busy ? null : _runBacktest,
          icon: _busy ? const SizedBox(width: 15, height: 15, child: CircularProgressIndicator(strokeWidth: 2))
              : const Icon(Icons.science_outlined, size: 17),
          label: Text(_busy ? 'Testing…' : 'Run historical test'))),
        if (_error != null) ...[
          const SizedBox(height: 10),
          Text(_error!, style: const TextStyle(color: Color(0xFFFF9999), fontSize: 12)),
        ],
        if (_result != null) ...[
          const SizedBox(height: 14),
          Text('${_result!['ticker']} · ${_result!['observations']} return periods',
            style: const TextStyle(fontWeight: FontWeight.bold)),
          const SizedBox(height: 10),
          _backtestMetrics('SMA20 / SMA50 strategy', _result!['strategy'] as Map<String, dynamic>),
          const SizedBox(height: 8),
          _backtestMetrics('Buy-and-hold benchmark', _result!['buy_and_hold_benchmark'] as Map<String, dynamic>),
          const SizedBox(height: 8),
          Text('Market exposure: ${_result!['exposure_pct']}% · Cost: ${_result!['cost_bps_per_position_change']} bps per position change',
            style: const TextStyle(color: Colors.white70, fontSize: 11)),
          const SizedBox(height: 10),
          const Text('Historical simulation only. Simplified execution; excludes spreads, slippage, taxes, corporate actions and survivorship bias. Past results do not establish a trading edge.',
            style: TextStyle(color: Color(0xFFFFC66D), fontSize: 11)),
        ],
      ],
    )),
  );

  Widget _backtestMetrics(String label, Map<String, dynamic> metrics) => Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(color: const Color(0xFF0D1822), borderRadius: BorderRadius.circular(10)),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(label, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
      const SizedBox(height: 8),
      Wrap(spacing: 16, runSpacing: 8, children: [
        _metric('Return', '${metrics['total_return_pct']}%'),
        _metric('Max drawdown', '${metrics['max_drawdown_pct']}%'),
        _metric('Positive periods', '${metrics['positive_periods_pct']}%'),
      ]),
    ]),
  );

  Widget _metric(String label, dynamic value) => Text('$label: $value',
    style: const TextStyle(color: Colors.white70, fontSize: 11));
}

class _SignalCard extends StatelessWidget {
  final Signal signal;
  final Color color;
  const _SignalCard({required this.signal, required this.color});
  @override
  Widget build(BuildContext context) => Card(
    margin: const EdgeInsets.only(bottom: 12), color: _panel,
    child: Padding(padding: const EdgeInsets.all(16), child: Column(
      crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text(signal.ticker, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold))),
          Text(signal.direction.toUpperCase(), style: TextStyle(color: color, fontWeight: FontWeight.bold)),
        ]),
        const SizedBox(height: 4),
        Text('${signal.company} · ${signal.market} · ${signal.horizon}',
          style: const TextStyle(color: _muted, fontSize: 12)),
        const SizedBox(height: 14),
        Row(children: [
          Expanded(child: ClipRRect(borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(value: (signal.score / 100).clamp(0, 1),
              minHeight: 7, backgroundColor: Colors.white12, color: color))),
          const SizedBox(width: 12),
          Text('${signal.score}/100', style: const TextStyle(fontWeight: FontWeight.bold)),
        ]),
        const SizedBox(height: 10),
        Text(signal.summary, style: const TextStyle(color: Colors.white70)),
        const SizedBox(height: 8),
        Text(signal.status, style: const TextStyle(color: Color(0xFFFFC66D), fontSize: 10, letterSpacing: 1.5)),
      ],
    )),
  );
}
