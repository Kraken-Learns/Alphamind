import 'dart:convert';
// TODO: Migrate to the SDK's replacement Material package after its cross-platform API stabilises.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'config.dart';

void main() => runApp(const AlphaMindApp());

class AlphaMindApp extends StatelessWidget {
  const AlphaMindApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(title: 'AlphaMind', debugShowCheckedModeBanner: false, theme: ThemeData(brightness: Brightness.dark, colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF62D6A6), brightness: Brightness.dark), scaffoldBackgroundColor: const Color(0xFF0A1119), useMaterial3: true), home: const DashboardPage());
}

class Signal {
  final String ticker, company, market, direction, horizon, summary, status;
  final int score;
  Signal.fromJson(Map<String, dynamic> j) : ticker=j['ticker'], company=j['company'], market=j['market'], direction=j['direction'], horizon=j['horizon'], summary=j['summary'], status=j['status'], score=j['score'];
}

class DashboardPage extends StatefulWidget {
  const DashboardPage({super.key});
  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
  List<Signal> signals=[];
  bool loading=true;
  String? error;
  @override
  void initState(){super.initState(); loadSignals();}
  Future<void> loadSignals() async {
    try {
      final response=await http.get(Uri.parse('${AppConfig.apiBaseUrl}/api/v1/signals'));
      if(response.statusCode!=200) throw Exception('API ${response.statusCode}');
      final data=jsonDecode(response.body) as Map<String,dynamic>;
      final items=(data['signals'] as List).map((e)=>Signal.fromJson(e as Map<String,dynamic>)).toList();
      if(mounted) setState((){signals=items;loading=false;error=null;});
    } catch(e){if(mounted) setState((){loading=false;error=e.toString();});}
  }
  Color directionColor(String d)=>d=='bullish'?const Color(0xFF62D6A6):d=='bearish'?const Color(0xFFFF7777):const Color(0xFFFFC66D);
  @override
  Widget build(BuildContext context)=>Scaffold(
    appBar:AppBar(title:const Text('AlphaMind',style:TextStyle(fontWeight:FontWeight.bold)),actions:[IconButton(onPressed:loadSignals,icon:const Icon(Icons.refresh)),const Padding(padding:EdgeInsets.only(right:16),child:Icon(Icons.account_circle_outlined))]),
    body:RefreshIndicator(onRefresh:loadSignals,child:ListView(padding:const EdgeInsets.all(16),children:[
      const Text('MARKET INTELLIGENCE',style:TextStyle(letterSpacing:2,color:Colors.white60,fontSize:11)),const SizedBox(height:8),const Text('Your market, understood.',style:TextStyle(fontSize:27,fontWeight:FontWeight.bold)),const SizedBox(height:16),const _DemoBanner(),const SizedBox(height:16),const _MarketAnalysisPanel(),const SizedBox(height:20),
      const Row(mainAxisAlignment:MainAxisAlignment.spaceBetween,children:[Text('Research signals',style:TextStyle(fontSize:19,fontWeight:FontWeight.bold)),Text('US + UK',style:TextStyle(color:Colors.white60))]),const SizedBox(height:12),
      if(loading) const Center(child:Padding(padding:EdgeInsets.all(32),child:CircularProgressIndicator())),
      if(error!=null) Card(child:Padding(padding:const EdgeInsets.all(16),child:Text('Could not load signals: $error'))),
      ...signals.map((s)=>_SignalCard(signal:s,color:directionColor(s.direction))),const SizedBox(height:24),const Text('Built for evidence-led research. Signals are not personalised advice.',style:TextStyle(color:Colors.white54,fontSize:12)),
    ])),
    bottomNavigationBar:NavigationBar(selectedIndex:0,destinations:const [NavigationDestination(icon:Icon(Icons.dashboard_outlined),label:'Markets'),NavigationDestination(icon:Icon(Icons.search),label:'Discover'),NavigationDestination(icon:Icon(Icons.bookmark_border),label:'Watchlist'),NavigationDestination(icon:Icon(Icons.insights),label:'Research')]),
  );
}

class _DemoBanner extends StatelessWidget {
  const _DemoBanner();
  @override
  Widget build(BuildContext context)=>Container(padding:const EdgeInsets.all(12),decoration:BoxDecoration(color:const Color(0xFF392D18),borderRadius:BorderRadius.circular(12),border:Border.all(color:const Color(0xFF8E6A2F))),child:const Row(children:[Icon(Icons.info_outline,color:Color(0xFFFFC66D)),SizedBox(width:10),Expanded(child:Text('DEMO DATA — Synthetic examples, not live market signals.',style:TextStyle(color:Color(0xFFFFD99A),fontSize:12))) ]));
}


class _MarketAnalysisPanel extends StatefulWidget {
  const _MarketAnalysisPanel();
  @override
  State<_MarketAnalysisPanel> createState() => _MarketAnalysisPanelState();
}

class _MarketAnalysisPanelState extends State<_MarketAnalysisPanel> {
  final _ticker = TextEditingController(text: 'AAPL');
  String _market = 'US';
  String _horizon = 'swing';
  bool _busy = false;
  String? _error;
  Map<String, dynamic>? _result;

  Future<void> _analyse() async {
    final ticker = _ticker.text.trim().toUpperCase();
    if (ticker.isEmpty) return;
    setState(() { _busy = true; _error = null; _result = null; });
    try {
      final uri = Uri.parse('${AppConfig.apiBaseUrl}/api/v1/market/$ticker/analysis').replace(queryParameters: {'market': _market, 'horizon': _horizon});
      final response = await http.get(uri);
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
    color: const Color(0xFF121F2B),
    child: Padding(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Text('LIVE TECHNICAL ANALYSIS', style: TextStyle(fontSize: 11, letterSpacing: 1.5, color: Colors.white60)),
      const SizedBox(height: 12),
      Row(children: [
        Expanded(child: TextField(controller: _ticker, textCapitalization: TextCapitalization.characters, decoration: const InputDecoration(labelText: 'Ticker', hintText: 'AAPL', border: OutlineInputBorder(), isDense: true))),
        const SizedBox(width: 8),
        DropdownButton<String>(value: _market, items: const [DropdownMenuItem(value: 'US', child: Text('US')), DropdownMenuItem(value: 'UK', child: Text('UK'))], onChanged: (v) { if (v != null) setState(() => _market = v); }),
      ]),
      const SizedBox(height: 8),
      Row(children: [
        Expanded(child: SegmentedButton<String>(segments: const [ButtonSegment(value: 'intraday', label: Text('Intraday')), ButtonSegment(value: 'swing', label: Text('Swing'))], selected: {_horizon}, onSelectionChanged: (v) => setState(() => _horizon = v.first))),
        const SizedBox(width: 8),
        FilledButton(onPressed: _busy ? null : _analyse, child: _busy ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)) : const Text('Analyse')),
      ]),
      if (_error != null) ...[const SizedBox(height: 12), Text(_error!, style: const TextStyle(color: Color(0xFFFF9999)))],
      if (_result != null) ...[
        const SizedBox(height: 16),
        Row(children: [Expanded(child: Text('${_result!['ticker']} · ${_result!['market']} · ${_result!['horizon']}', style: const TextStyle(fontWeight: FontWeight.bold))), Text((_result!['direction'] as String).toUpperCase(), style: const TextStyle(color: Color(0xFF62D6A6), fontWeight: FontWeight.bold))]),
        const SizedBox(height: 8),
        Text('Alignment score: ${_result!['score']}/100 — not a probability', style: const TextStyle(color: Colors.white70)),
        const SizedBox(height: 8),
        Text('RSI 14: ${_result!['indicators']['rsi14']}  ·  SMA 20: ${_result!['indicators']['sma20']}', style: const TextStyle(fontSize: 12, color: Colors.white60)),
        Text('Provider: ${_result!['data']['provider']} · Latest bar: ${_result!['data']['latest_bar_at']}', style: const TextStyle(fontSize: 11, color: Colors.white54)),
        const SizedBox(height: 8),
        const Text('Research-only heuristic. Not a validated prediction or investment advice.', style: TextStyle(fontSize: 11, color: Color(0xFFFFC66D))),
      ],
    ])),
  );
}

class _SignalCard extends StatelessWidget {
  final Signal signal; final Color color;
  const _SignalCard({required this.signal,required this.color});
  @override
  Widget build(BuildContext context)=>Card(margin:const EdgeInsets.only(bottom:12),color:const Color(0xFF121F2B),child:Padding(padding:const EdgeInsets.all(16),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
    Row(children:[Expanded(child:Text(signal.ticker,style:const TextStyle(fontSize:20,fontWeight:FontWeight.bold))),Text(signal.direction.toUpperCase(),style:TextStyle(color:color,fontWeight:FontWeight.bold))]),const SizedBox(height:4),Text('${signal.company} · ${signal.market} · ${signal.horizon}',style:const TextStyle(color:Colors.white60,fontSize:12)),const SizedBox(height:14),
    Row(children:[Expanded(child:ClipRRect(borderRadius:BorderRadius.circular(8),child:LinearProgressIndicator(value:signal.score/100,minHeight:7,backgroundColor:Colors.white12,color:color))),const SizedBox(width:12),Text('${signal.score}/100',style:const TextStyle(fontWeight:FontWeight.bold))]),const SizedBox(height:10),Text(signal.summary,style:const TextStyle(color:Colors.white70)),const SizedBox(height:8),Text(signal.status,style:const TextStyle(color:Color(0xFFFFC66D),fontSize:10,letterSpacing:1.5)),
  ])));
}
