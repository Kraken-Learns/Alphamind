import 'dart:convert';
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
      final response=await http.get(Uri.parse('\u0024{AppConfig.apiBaseUrl}/api/v1/signals'));
      if(response.statusCode!=200) throw Exception('API \u0024{response.statusCode}');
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
      const Text('MARKET INTELLIGENCE',style:TextStyle(letterSpacing:2,color:Colors.white60,fontSize:11)),const SizedBox(height:8),const Text('Your market, understood.',style:TextStyle(fontSize:27,fontWeight:FontWeight.bold)),const SizedBox(height:16),const _DemoBanner(),const SizedBox(height:20),
      const Row(mainAxisAlignment:MainAxisAlignment.spaceBetween,children:[Text('Research signals',style:TextStyle(fontSize:19,fontWeight:FontWeight.bold)),Text('US + UK',style:TextStyle(color:Colors.white60))]),const SizedBox(height:12),
      if(loading) const Center(child:Padding(padding:EdgeInsets.all(32),child:CircularProgressIndicator())),
      if(error!=null) Card(child:Padding(padding:const EdgeInsets.all(16),child:Text('Could not load signals: \u0024error'))),
      ...signals.map((s)=>_SignalCard(signal:s,color:directionColor(s.direction))),const SizedBox(height:24),const Text('Built for evidence-led research. Signals are not personalised advice.',style:TextStyle(color:Colors.white54,fontSize:12)),
    ])),
    bottomNavigationBar:const NavigationBar(selectedIndex:0,destinations:[NavigationDestination(icon:Icon(Icons.dashboard_outlined),label:'Markets'),NavigationDestination(icon:Icon(Icons.search),label:'Discover'),NavigationDestination(icon:Icon(Icons.bookmark_border),label:'Watchlist'),NavigationDestination(icon:Icon(Icons.insights),label:'Research')]),
  );
}

class _DemoBanner extends StatelessWidget {
  const _DemoBanner();
  @override
  Widget build(BuildContext context)=>Container(padding:const EdgeInsets.all(12),decoration:BoxDecoration(color:const Color(0xFF392D18),borderRadius:BorderRadius.circular(12),border:Border.all(color:const Color(0xFF8E6A2F))),child:const Row(children:[Icon(Icons.info_outline,color:Color(0xFFFFC66D)),SizedBox(width:10),Expanded(child:Text('DEMO DATA — Synthetic examples, not live market signals.',style:TextStyle(color:Color(0xFFFFD99A),fontSize:12))) ]));
}

class _SignalCard extends StatelessWidget {
  final Signal signal; final Color color;
  const _SignalCard({required this.signal,required this.color});
  @override
  Widget build(BuildContext context)=>Card(margin:const EdgeInsets.only(bottom:12),color:const Color(0xFF121F2B),child:Padding(padding:const EdgeInsets.all(16),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
    Row(children:[Expanded(child:Text(signal.ticker,style:const TextStyle(fontSize:20,fontWeight:FontWeight.bold))),Text(signal.direction.toUpperCase(),style:TextStyle(color:color,fontWeight:FontWeight.bold))]),const SizedBox(height:4),Text('\u0024{signal.company} · \u0024{signal.market} · \u0024{signal.horizon}',style:const TextStyle(color:Colors.white60,fontSize:12)),const SizedBox(height:14),
    Row(children:[Expanded(child:ClipRRect(borderRadius:BorderRadius.circular(8),child:LinearProgressIndicator(value:signal.score/100,minHeight:7,backgroundColor:Colors.white12,color:color))),const SizedBox(width:12),Text('\u0024{signal.score}/100',style:const TextStyle(fontWeight:FontWeight.bold))]),const SizedBox(height:10),Text(signal.summary,style:const TextStyle(color:Colors.white70)),const SizedBox(height:8),Text(signal.status,style:const TextStyle(color:Color(0xFFFFC66D),fontSize:10,letterSpacing:1.5)),
  ])));
}
