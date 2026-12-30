import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:share_plus/share_plus.dart';
import 'package:csv/csv.dart';

const bg = Color(0xFF07111F), panel = Color(0xFF101F33), line = Color(0xFF263A55);
const green = Color(0xFF35D39A), red = Color(0xFFFF647C), muted = Color(0xFF9AAEC5);
const assets = <Map<String,String>>[
 {'symbol':'EUR/USD','name':'Euro / US Dollar','group':'FOREX'}, {'symbol':'GBP/USD','name':'Pound / US Dollar','group':'FOREX'},
 {'symbol':'USD/JPY','name':'US Dollar / Yen','group':'FOREX'}, {'symbol':'AUD/USD','name':'Australian Dollar / US Dollar','group':'FOREX'},
 {'symbol':'USD/CHF','name':'US Dollar / Swiss Franc','group':'FOREX'}, {'symbol':'USD/CAD','name':'US Dollar / Canadian Dollar','group':'FOREX'},
 {'symbol':'NZD/USD','name':'New Zealand Dollar / US Dollar','group':'FOREX'}, {'symbol':'EUR/JPY','name':'Euro / Yen','group':'FOREX'},
 {'symbol':'GBP/JPY','name':'Pound / Yen','group':'FOREX'}, {'symbol':'EUR/GBP','name':'Euro / Pound','group':'FOREX'},
 {'symbol':'AUD/JPY','name':'Australian Dollar / Yen','group':'FOREX'}, {'symbol':'USD/SGD','name':'US Dollar / Singapore Dollar','group':'FOREX'},
 {'symbol':'XAU/USD','name':'Gold / US Dollar','group':'METAL'}, {'symbol':'XAG/USD','name':'Silver / US Dollar','group':'METAL'},
];
const intervals = {'1 menit':'1min','5 menit':'5min','15 menit':'15min','30 menit':'30min','1 jam':'1h'};

class Candle {
 final String time; final double open,high,low,close;
 static double _price(dynamic value, String field) {
  if (value is num) return value.toDouble();
  final parsed = double.tryParse(value?.toString() ?? '');
  if (parsed == null || !parsed.isFinite) {
   throw FormatException('Nilai $field dari Twelve Data tidak valid: $value');
  }
  return parsed;
 }
 // Twelve Data diminta mengirim waktu dalam UTC. Jika timestamp tidak
 // menyertakan offset, perlakukan komponennya sebagai UTC (bukan waktu HP).
 static String _utcTime(dynamic value) {
  final raw = value?.toString() ?? '';
  if (raw.isEmpty) return '';
  final parsed = DateTime.parse(raw);
  final hasZone = RegExp(r'(Z|[+-]\d{2}:?\d{2})$', caseSensitive: false).hasMatch(raw);
  final utc = hasZone
      ? parsed.toUtc()
      : DateTime.utc(parsed.year, parsed.month, parsed.day,
          parsed.hour, parsed.minute, parsed.second, parsed.millisecond,
          parsed.microsecond);
  String two(int n) => n.toString().padLeft(2, '0');
  return '${utc.year}-${two(utc.month)}-${two(utc.day)} ${two(utc.hour)}:${two(utc.minute)}:${two(utc.second)} UTC';
 }
 Candle.fromJson(Map<String,dynamic> j)
  : time=_utcTime(j['time'] ?? j['datetime']),
    open=_price(j['open'],'open'),
    high=_price(j['high'],'high'),
    low=_price(j['low'],'low'),
    close=_price(j['close'],'close');
}
class Analysis {
 final String direction; final double confidence,rsi,ema9,ema21,macd,hist; final int buy,sell; final List<String> reasons; final Candle? candle;
 Analysis(this.direction,this.confidence,this.rsi,this.ema9,this.ema21,this.macd,this.hist,this.buy,this.sell,this.reasons,this.candle);
}
class JournalEntry {
 String time,symbol,direction,entry,expiry; String? exit,result;
 JournalEntry({required this.time,required this.symbol,required this.direction,required this.entry,required this.expiry,this.exit,this.result});
 Map<String,dynamic> toJson()=>{'time':time,'symbol':symbol,'direction':direction,'entry':entry,'expiry':expiry,'exit':exit,'result':result};
 JournalEntry.fromJson(Map<String,dynamic> j):time=j['time'],symbol=j['symbol'],direction=j['direction'],entry=j['entry'],expiry=j['expiry'],exit=j['exit'],result=j['result'];
}
List<double> ema(List<double> v,int p){final k=2/(p+1); final out=<double>[]; for(var i=0;i<v.length;i++){out.add(i==0?v[i]:v[i]*k+out[i-1]*(1-k));} return out;}
double rsi(List<double> v,{int period=14}){if(v.length<=period)return 50; double gain=0,loss=0; for(var i=1;i<=period;i++){final d=v[i]-v[i-1];if(d>0)gain+=d;else loss-=d;} var ag=gain/period,al=loss/period;for(var i=period+1;i<v.length;i++){final d=v[i]-v[i-1];ag=(ag*(period-1)+(d>0?d:0))/period;al=(al*(period-1)+(d<0?-d:0))/period;}if(al==0)return ag==0?50:100;return 100-100/(1+ag/al);}
Analysis analyze(List<Candle> data){final closed=data.length>1?data.sublist(0,data.length-1):<Candle>[]; if(closed.length<35)return Analysis('WAIT',0,50,0,0,0,0,0,0,['Menunggu minimal 35 candle tertutup'],null);
 final c=closed.map((e)=>e.close).toList(),e9=ema(c,9),e21=ema(c,21),fast=ema(c,12),slow=ema(c,26); final ml=List.generate(c.length,(i)=>fast[i]-slow[i]),sig=ema(ml,9); final hist=ml.last-sig.last,prevHist=ml[ml.length-2]-sig[sig.length-2],rv=rsi(c),last=closed.last,prev=closed[closed.length-2];
 final tu=e9.last>e21.last,td=e9.last<e21.last,mu=hist>0&&hist>prevHist,md=hist<0&&hist<prevHist,ru=rv>=52&&rv<=68,rd=rv<=48&&rv>=32,cu=last.close>last.open&&last.close>prev.close,cd=last.close<last.open&&last.close<prev.close;
 final buy=[tu,mu,ru,cu].where((x)=>x).length,sell=[td,md,rd,cd].where((x)=>x).length,dir=buy==4?'BUY':sell==4?'SELL':'WAIT';
 final reasons=<String>['EMA 9/21: ${tu?'bullish':td?'bearish':'belum searah'}','MACD histogram: ${mu?'menguat positif':md?'menguat negatif':'belum mengonfirmasi'}','RSI 14: ${rv.toStringAsFixed(1)}${ru?' (zona bullish)':rd?' (zona bearish)':' (netral/ekstrem)'}','Candle tertutup: ${cu?'konfirmasi naik':cd?'konfirmasi turun':'belum konfirmasi'}']; if(dir=='WAIT')reasons.add('WAIT: empat syarat belum searah; hindari entry saat indikator bertentangan');
 return Analysis(dir,(buy>sell?buy:sell)/4*100,rv,e9.last,e21.last,ml.last,hist,buy,sell,reasons,last);
}

void main()=>runApp(const MatrixApp());
class MatrixApp extends StatelessWidget {const MatrixApp({super.key}); @override Widget build(BuildContext context)=>MaterialApp(title:'Matrix AI V5',debugShowCheckedModeBanner:false,theme:ThemeData.dark().copyWith(scaffoldBackgroundColor:bg,colorScheme:const ColorScheme.dark(primary:green,secondary:green,surface:panel),cardColor:panel,appBarTheme:const AppBarTheme(backgroundColor:bg,elevation:0),inputDecorationTheme:InputDecorationTheme(filled:true,fillColor:bg,border:OutlineInputBorder(borderRadius:BorderRadius.circular(12),borderSide:const BorderSide(color:line)),enabledBorder:OutlineInputBorder(borderRadius:BorderRadius.circular(12),borderSide:const BorderSide(color:line)),contentPadding:const EdgeInsets.symmetric(horizontal:12,vertical:12))),home:const Dashboard());}
class Dashboard extends StatefulWidget {const Dashboard({super.key});@override State<Dashboard> createState()=>_DashboardState();}
class _DashboardState extends State<Dashboard>{String symbol='GBP/USD',interval='1min',apiKey='';bool auto=true,busy=false;List<Candle> candles=[];Analysis? analysis;String message='Masukkan API key Twelve Data di Pengaturan untuk mulai.';String source='Belum ada data';List<JournalEntry> history=[];Timer? timer;final keyCtrl=TextEditingController();
 @override void initState(){super.initState();_restore();}
 Future<void> _restore()async{final p=await SharedPreferences.getInstance();setState((){history=(jsonDecode(p.getString('history')??'[]') as List).map((e)=>JournalEntry.fromJson(e)).toList();apiKey=p.getString('twelveDataApiKey')??'';keyCtrl.text=apiKey;auto=p.getBool('auto')??true;});if(auto)_startTimer();}
 Future<void> _persist()async{final p=await SharedPreferences.getInstance();await p.setString('history',jsonEncode(history.map((e)=>e.toJson()).toList()));}
 void _startTimer(){timer?.cancel();timer=Timer.periodic(const Duration(seconds:60),(_){if(auto&&!busy)_load();});}
 Future<void> _load()async{if(busy)return;if(apiKey.trim().isEmpty){setState(()=>message='API key Twelve Data belum diisi. Buka Pengaturan.');return;}setState(()=>busy=true);try{final uri=Uri.https('api.twelvedata.com','/time_series',{'symbol':symbol,'interval':interval,'timezone':'UTC','outputsize':'120','apikey':apiKey.trim()});final res=await http.get(uri,headers:{'Accept':'application/json'}).timeout(const Duration(seconds:25));final data=jsonDecode(res.body) as Map<String,dynamic>;if(res.statusCode!=200||data['status']=='error'||data['values']==null){throw Exception(data['message']??'Data harga tidak tersedia. Periksa API key, kuota, aset, atau timeframe.');}final list=(data['values'] as List).map((e){final v=e as Map<String,dynamic>;return Candle.fromJson({'time':v['datetime'],'open':v['open'],'high':v['high'],'low':v['low'],'close':v['close']});}).toList().reversed.toList();if(list.length<36)throw Exception('Data candle kurang dari 36. Coba timeframe atau aset lain.');final a=analyze(list);setState((){candles=list;analysis=a;source='Twelve Data • $interval • ${list.length} candle';message='Data referensi Twelve Data, bukan feed Stockity/OTC. Analisis memakai candle tertutup terakhir; candle terbaru yang masih berjalan tidak dipakai.';});}catch(e){setState(()=>message=e.toString().replaceFirst('Exception: ',''));}finally{if(mounted)setState(()=>busy=false);}}
 @override void dispose(){timer?.cancel();keyCtrl.dispose();super.dispose();}
 Widget _panel(Widget child)=>Container(width:double.infinity,padding:const EdgeInsets.all(16),decoration:BoxDecoration(color:panel,borderRadius:BorderRadius.circular(18),border:Border.all(color:line)),child:child);
 Widget _metric(String name,String value)=>Padding(padding:const EdgeInsets.symmetric(vertical:9),child:Row(mainAxisAlignment:MainAxisAlignment.spaceBetween,children:[Text(name,style:const TextStyle(color:muted)),Flexible(child:Text(value,textAlign:TextAlign.right,style:const TextStyle(fontWeight:FontWeight.bold)))]));
 @override Widget build(BuildContext context){final a=analysis;final sigColor=a?.direction=='BUY'?green:a?.direction=='SELL'?red:muted;return Scaffold(appBar:AppBar(title:const Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text('MATRIX SIGNAL',style:TextStyle(fontWeight:FontWeight.w900,letterSpacing:1.5)),Text('V5 • NATIVE ANDROID',style:TextStyle(fontSize:10,color:muted,letterSpacing:1.4))]),actions:[IconButton(onPressed:_settings,icon:const Icon(Icons.settings_outlined))]),body:SafeArea(child:ListView(padding:const EdgeInsets.fromLTRB(16,8,16,28),children:[
 _panel(Column(crossAxisAlignment:CrossAxisAlignment.start,children:[const Text('KONTROL ANALISIS',style:TextStyle(color:green,fontSize:11,fontWeight:FontWeight.bold,letterSpacing:1.3)),const SizedBox(height:12),DropdownButtonFormField<String>(value:symbol,decoration:const InputDecoration(labelText:'ASET'),items:assets.map((e)=>DropdownMenuItem(value:e['symbol'],child:Text('${e['symbol']} — ${e['name']}'))).toList(),onChanged:(v)=>setState(()=>symbol=v??symbol)),const SizedBox(height:10),DropdownButtonFormField<String>(value:interval,decoration:const InputDecoration(labelText:'TIMEFRAME'),items:intervals.entries.map((e)=>DropdownMenuItem(value:e.value,child:Text(e.key))).toList(),onChanged:(v)=>setState(()=>interval=v??interval)),const SizedBox(height:14),SizedBox(width:double.infinity,child:FilledButton.icon(onPressed:busy?null:_load,icon:busy?const SizedBox(width:16,height:16,child:CircularProgressIndicator(strokeWidth:2)):const Icon(Icons.analytics_outlined),label:Text(busy?'MENGAMBIL DATA…':'AMBIL DATA & ANALISIS'))),SwitchListTile(contentPadding:EdgeInsets.zero,title:const Text('Pembaruan otomatis'),subtitle:const Text('Setiap 60 detik',style:TextStyle(color:muted,fontSize:12)),value:auto,activeColor:green,onChanged:(v)async{setState(()=>auto=v);final p=await SharedPreferences.getInstance();await p.setBool('auto',v);if(v)_startTimer();else timer?.cancel();})])),
 const SizedBox(height:12),_panel(Column(crossAxisAlignment:CrossAxisAlignment.start,children:[const Text('REKOMENDASI INDIKATOR',style:TextStyle(color:muted,fontSize:11,letterSpacing:1.2)),const SizedBox(height:10),Text(a?.direction??'MENUNGGU DATA',style:TextStyle(fontSize:36,fontWeight:FontWeight.w900,color:sigColor,letterSpacing:2)),Text('Konfirmasi teknikal: ${a?.confidence.round()??0}% • bukan win rate',style:const TextStyle(color:muted,fontSize:12)),const SizedBox(height:12),if(a!=null)...a.reasons.map((r)=>Padding(padding:const EdgeInsets.only(bottom:6),child:Text('• $r',style:const TextStyle(fontSize:13)))),_metric('Harga terakhir',candles.isEmpty?'—':candles.last.close.toStringAsFixed(5)),_metric('Waktu candle',a?.candle?.time??'—'),Container(width:double.infinity,padding:const EdgeInsets.all(10),decoration:BoxDecoration(color:bg,borderRadius:BorderRadius.circular(10)),child:Text(message,style:const TextStyle(color:muted,fontSize:12)))])),
 const SizedBox(height:12),_panel(Column(crossAxisAlignment:CrossAxisAlignment.start,children:[const Text('RINGKASAN INDIKATOR',style:TextStyle(color:green,fontSize:11,letterSpacing:1.2)),_metric('EMA 9 / 21',a==null?'—':'${a.ema9.toStringAsFixed(5)} / ${a.ema21.toStringAsFixed(5)}'),_metric('RSI 14',a?.rsi.toStringAsFixed(1)??'—'),_metric('MACD',a?.macd.toStringAsFixed(6)??'—'),_metric('Momentum',a==null?'—':a.hist>0?'Positif':a.hist<0?'Negatif':'Netral')])),
 const SizedBox(height:12),_panel(Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Row(mainAxisAlignment:MainAxisAlignment.spaceBetween,children:[const Text('PRICE CHART',style:TextStyle(color:green,fontWeight:FontWeight.bold,fontSize:11)),Flexible(child:Text(source,style:const TextStyle(color:muted,fontSize:10),textAlign:TextAlign.right))]),const SizedBox(height:12),SizedBox(
  height: 260,
  child: candles.isEmpty
      ? const Center(child: Text('Grafik menunggu data', style: TextStyle(color: muted)))
      : LayoutBuilder(
          builder: (context, constraints) {
            final chartWidth = constraints.maxWidth;
            return ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: InteractiveViewer(
                minScale: 1,
                maxScale: 5,
                scaleEnabled: true,
                panEnabled: true,
                constrained: false,
                boundaryMargin: const EdgeInsets.all(80),
                child: SizedBox(
                  width: chartWidth,
                  height: 260,
                  child: CustomPaint(
                    painter: CandlePainter(candles),
                    size: Size(chartWidth, 260),
                  ),
                ),
              ),
            );
          },
        ),
),const SizedBox(height:8),const Row(children:[Icon(Icons.circle,size:8,color:green),SizedBox(width:5),Text('Candle naik',style:TextStyle(color:muted,fontSize:11)),SizedBox(width:16),Icon(Icons.circle,size:8,color:red),SizedBox(width:5),Text('Candle turun',style:TextStyle(color:muted,fontSize:11))])])),
 const SizedBox(height:12),_journalPanel(),const SizedBox(height:18),const Text('Data referensi Twelve Data, bukan feed Stockity/OTC. Bukan sinyal resmi broker dan tidak menjamin hasil. Uji pada akun demo.',textAlign:TextAlign.center,style:TextStyle(color:muted,fontSize:11))])));}
 Widget _journalPanel()=>_panel(Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Row(mainAxisAlignment:MainAxisAlignment.spaceBetween,children:[const Expanded(child:Text('RIWAYAT WIN / LOSS',style:TextStyle(color:green,fontWeight:FontWeight.bold,fontSize:11))),TextButton(onPressed:_export,child:const Text('EXPORT CSV'))]),const Text('Simpan sinyal lalu isi harga akhir setelah expiry. Hasil tidak diverifikasi broker.',style:TextStyle(color:muted,fontSize:11)),const SizedBox(height:8),Row(children:[Expanded(child:FilledButton(onPressed:analysis==null||analysis!.direction=='WAIT'?null:()=>_saveSignal(),child:const Text('SIMPAN SINYAL'))),const SizedBox(width:8),IconButton(onPressed:()=>_clearHistory(),icon:const Icon(Icons.delete_outline,color:red))]),if(history.isEmpty)const Padding(padding:EdgeInsets.all(12),child:Text('Belum ada catatan.',style:TextStyle(color:muted))) else ...history.reversed.take(20).map((e)=>_journalRow(e))]));
 Widget _journalRow(JournalEntry e){final idx=history.indexOf(e);return Container(margin:const EdgeInsets.only(top:8),padding:const EdgeInsets.all(10),decoration:BoxDecoration(color:bg,borderRadius:BorderRadius.circular(10)),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Row(mainAxisAlignment:MainAxisAlignment.spaceBetween,children:[Text('${e.symbol} • ${e.direction}',style:TextStyle(fontWeight:FontWeight.bold,color:e.direction=='BUY'?green:red)),Text(e.result??'PENDING',style:TextStyle(color:e.result=='WIN'?green:e.result=='LOSS'?red:muted,fontSize:11))]),Text('${e.time} • Entry ${e.entry} • ${e.expiry}',style:const TextStyle(color:muted,fontSize:10)),if(e.exit==null)TextButton(onPressed:()=>_setExit(idx),child:const Text('ISI HARGA AKHIR'))else Text('Harga akhir: ${e.exit}',style:const TextStyle(color:muted,fontSize:11))]));}
 Future<void> _saveSignal()async{final a=analysis!;history.add(JournalEntry(time:'${DateTime.now().toUtc().toIso8601String()} UTC',symbol:symbol,direction:a.direction,entry:(a.candle?.close??candles.last.close).toStringAsFixed(5),expiry:interval));await _persist();setState((){});}
 Future<void> _setExit(int i)async{final c=TextEditingController();final ok=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(title:const Text('Harga akhir'),content:TextField(controller:c,keyboardType:const TextInputType.numberWithOptions(decimal:true),decoration:const InputDecoration(hintText:'Masukkan harga akhir')),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('BATAL')),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('SIMPAN'))]));final v=double.tryParse(c.text.replaceAll(',','.'));if(ok==true&&v!=null&&v>0){final e=history[i];e.exit=v.toStringAsFixed(5);e.result=(e.direction=='BUY'?v>double.parse(e.entry):v<double.parse(e.entry))?'WIN':'LOSS';await _persist();setState((){});}}
 Future<void> _clearHistory()async{final ok=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(title:const Text('Hapus semua riwayat?'),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('BATAL')),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('HAPUS'))]));if(ok==true){history.clear();await _persist();setState((){});}}
 Future<void> _export()async{final rows=<List<dynamic>>[['time','symbol','direction','entry','expiry','exit','result'],...history.map((e)=>[e.time,e.symbol,e.direction,e.entry,e.expiry,e.exit??'',e.result??'PENDING'])];final csv=const ListToCsvConverter().convert(rows);await Share.share(csv,subject:'matrix-signal-history.csv');}
 Future<void> _settings()async{final c=TextEditingController(text:apiKey);final ok=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(title:const Text('Pengaturan Data'),content:Column(mainAxisSize:MainAxisSize.min,children:[TextField(controller:c,obscureText:true,decoration:const InputDecoration(labelText:'Twelve Data API key',hintText:'Tempel API key kamu')),const SizedBox(height:10),const Text('Key disimpan lokal di perangkat. Jangan membagikan APK yang berisi key; pengguna lain sebaiknya memasukkan key masing-masing.',style:TextStyle(color:muted,fontSize:11))]),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('BATAL')),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('SIMPAN'))]));if(ok==true){apiKey=c.text.trim();final p=await SharedPreferences.getInstance();await p.setString('twelveDataApiKey',apiKey);setState(()=>message=apiKey.isEmpty?'API key dikosongkan.':'API key disimpan lokal. Tekan Ambil Data & Analisis.');}}
}
class CandlePainter extends CustomPainter{final List<Candle> data;CandlePainter(this.data);@override void paint(Canvas canvas,Size size){if(data.isEmpty)return;final minV=data.map((e)=>e.low).reduce((a,b)=>a<b?a:b),maxV=data.map((e)=>e.high).reduce((a,b)=>a>b?a:b),range=maxV-minV==0?1:maxV-minV,pad=12.0,usableH=size.height-pad*2,step=size.width/data.length;final grid=Paint()..color=line..strokeWidth=.6;for(var i=0;i<5;i++){final y=pad+i*usableH/4;canvas.drawLine(Offset(0,y),Offset(size.width,y),grid);}double y(double v)=>size.height-pad-(v-minV)/range*usableH;for(var i=0;i<data.length;i++){final c=data[i],up=c.close>=c.open,color=up?green:red,x=i*step+step/2,p=Paint()..color=color..strokeWidth=1.2;canvas.drawLine(Offset(x,y(c.high)),Offset(x,y(c.low)),p);final top=y(c.open>c.close?c.open:c.close),bottom=y(c.open<c.close?c.open:c.close);canvas.drawRect(Rect.fromLTRB(x-(step*.28).clamp(1,5).toDouble(),top,x+(step*.28).clamp(1,5).toDouble(),bottom<top+1?top+1:bottom),p);}}@override bool shouldRepaint(covariant CandlePainter old)=>old.data!=data;}
