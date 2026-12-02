import 'package:flutter/foundation.dart' show compute;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'age.dart';
import 'data.dart';
import 'main.dart' show appToast;
import 'site_sheet.dart';
import 'site_tokens.dart';

const _channel=MethodChannel('com.marmina.scouts/files');
Future<void> exportCard(BuildContext context,Map<String,dynamic> m,AppData d,{required bool share}) async {
 final key=GlobalKey();bool busy=false;
 await showSiteDialog<void>(context:context,builder:(c)=>StatefulBuilder(builder:(c,set)=>SiteSheet(title:'كارت العضوية',sub:share?'شارك صورة الكارت':'احفظ صورة الكارت على موبايلك',
  child:Center(child:RepaintBoundary(key:key,child:MembershipExportCard(member:m,data:d))),
  foot:[Expanded(child:DBtn(busy?'بيجهّز الصورة…':share?'مشاركة الصورة':'احفظ الصورة',busy?null:()async{set(()=>busy=true);try{await Future<void>.delayed(const Duration(milliseconds:40));final boundary=key.currentContext!.findRenderObject() as RenderRepaintBoundary;final image=await boundary.toImage(pixelRatio:2.5);final bytes=await image.toByteData(format:ui.ImageByteFormat.png);image.dispose();if(bytes==null)throw Exception('image');final result=await _channel.invokeMethod<String>(share?'shareImage':'saveImage',{'bytes':Uint8List.view(bytes.buffer),'name':'card-${m['code']??'scouts'}.png'});if(context.mounted&&(result??'').startsWith('saved'))appToast(context,'اتحفظ الكارت ✓');}catch(_){if(context.mounted)appToast(context,'مقدرتش أطلع الصورة، حاول تاني',true);}finally{if(c.mounted)set(()=>busy=false);}},icon:share?Icons.share_outlined:Icons.download_outlined))])));
}
class MembershipExportCard extends StatelessWidget{
 final Map<String,dynamic> member;final AppData data;
 const MembershipExportCard({super.key,required this.member,required this.data});
 @override Widget build(BuildContext context){final m=member;final tok='${m['tok']??''}';return Container(width:300,height:444,decoration:BoxDecoration(color:const Color(0xFFFFFAF0),border:Border.all(color:const Color(0xFF2D2563),width:2.4),borderRadius:BorderRadius.circular(14)),child:Column(children:[
 Container(width:double.infinity,height:78,decoration:const BoxDecoration(gradient:LinearGradient(colors:[Color(0xFF4A3D99),Color(0xFF2D2563)]),borderRadius:BorderRadius.vertical(top:Radius.circular(11))),alignment:Alignment.center,child:const Text('كشافة مارمينا وأبي سيفين',textAlign:TextAlign.center,style:TextStyle(fontFamily:'Kufi',fontSize:12,fontWeight:FontWeight.w700,color:Colors.white))),
 const SizedBox(height:6),Image.asset('assets/icons/logo-emblem-512.webp',width:54,height:54),const SizedBox(height:12),
 QrImageView(data:'https://abanoub-nassif.github.io/scouts-app/#q=$tok',size:172,padding:const EdgeInsets.all(8),backgroundColor:Colors.white,eyeStyle:const QrEyeStyle(eyeShape:QrEyeShape.square,color:Color(0xFF14274A)),dataModuleStyle:const QrDataModuleStyle(dataModuleShape:QrDataModuleShape.square,color:Color(0xFF14274A))),
 const SizedBox(height:12),Padding(padding:const EdgeInsets.symmetric(horizontal:8),child:Text(data.titledName(m),maxLines:1,overflow:TextOverflow.ellipsis,textAlign:TextAlign.center,style:const TextStyle(fontSize:16,fontWeight:FontWeight.w800,color:Color(0xFF2D2563)))),
 Text(data.roleLabel(m),style:const TextStyle(fontSize:11,fontWeight:FontWeight.w700,color:Color(0xFF7D5D14))),
 Text('السن: ${dAge('${m['bd']??''}')} سنة',style:const TextStyle(fontSize:10,color:Color(0xFF4B5470))),
 Text('${m['code']??''}',textDirection:TextDirection.ltr,style:const TextStyle(fontSize:10,color:Color(0xFF4B5470))),
 ]));}
}

Future<void> exportQrPdf(BuildContext context,List<Map<String,dynamic>> members,AppData data) async {
 if(members.isEmpty){appToast(context,'مفيش حد في الاختيار ده',true);return;}
 final bw=await showSiteDialog<bool>(context:context,builder:(c)=>AlertDialog(title:const Text('نسخة الطباعة'),actions:[TextButton(onPressed:()=>Navigator.pop(c,false),child:const Text('ملون')),TextButton(onPressed:()=>Navigator.pop(c,true),child:const Text('أبيض وأسود'))]));
 if(bw==null||!context.mounted)return;
 try{
  final nav=Navigator.of(context,rootNavigator:true);
  showDialog<void>(context:context,barrierDismissible:false,builder:(_)=>PopScope(canPop:false,child:Directionality(textDirection:TextDirection.rtl,child:AlertDialog(content:Row(children:[const SizedBox(width:26,height:26,child:CircularProgressIndicator(strokeWidth:3)),const SizedBox(width:16),Expanded(child:Text('بيجهّز ملف الـPDF لـ${members.length} كارت…\nاستنى شوية',style:const TextStyle(height:1.6)))])))));
  String r;
  try{
   await Future<void>.delayed(const Duration(milliseconds:120));
   final bytes=await qrPdfBytes(members,data,bw:bw);
   r=await _channel.invokeMethod<String>('savePdf',{'bytes':bytes,'name':'scouts-qr-cards.pdf'})??'';
  }finally{nav.pop();}
  if(!context.mounted)return;
  if(!r.startsWith('saved')){if(r=='cancelled')return;appToast(context,'مقدرتش أحفظ الـPDF',true);return;}
  final parts=r.split('|');final uri=parts.length>1?parts[1]:'';final where=parts.length>2?parts[2]:'';
  await qrSavedDialog(context,uri,where);
 }catch(e){if(context.mounted)await showSiteDialog<void>(context:context,builder:(c)=>AlertDialog(title:const Text('الـPDF ماتحفظش'),content:Text('حصلت مشكلة وإحنا بنحفظ الملف، جرّب تاني.\n${'$e'.replaceAll(RegExp(r'https?://\S+'),'').trim().substring(0,('$e').length>140?140:('$e').trim().length)}',style:const TextStyle(height:1.6)),actions:[TextButton(onPressed:()=>Navigator.pop(c),child:const Text('تمام'))]));}
}

/// shown after the PDF is saved (also used by the harness)
Future<void> qrSavedDialog(BuildContext context,String uri,String where)=>showSiteDialog<void>(context:context,builder:(c)=>AlertDialog(
   title:const Text('ملف الـPDF جاهز'),
   content:Text(where.isNotEmpty?'اتحفظ في:\n$where\n(في تطبيق الملفات > Download > Scouts-QR-Cards)':'اتحفظ في المكان اللي اخترته.',style:const TextStyle(height:1.7)),
   actions:[
    TextButton(onPressed:uri.isEmpty?null:()async{try{await _channel.invokeMethod<String>('openPdf',{'uri':uri});}catch(_){if(context.mounted)appToast(context,'مفيش تطبيق يفتح الـPDF',true);}},child:const Text('افتح')),
    TextButton(onPressed:uri.isEmpty?null:()async{try{await _channel.invokeMethod<String>('sharePdf',{'uri':uri});}catch(_){if(context.mounted)appToast(context,'مقدرتش أفتح المشاركة',true);}},child:const Text('شارك/اطبع')),
    TextButton(onPressed:()=>Navigator.pop(c),child:const Text('تمام')),
   ]));

/// everything the PDF needs as plain data, so the page building can run off the UI thread
Future<Uint8List> qrPdfBytes(List<Map<String,dynamic>> members,AppData data,{bool bw=false}) async {
 final rows=members.map((m)=><String,String>{'tok':'${m['tok']??''}','name':data.titledName(m),'role':data.roleLabel(m),'age':'${dAge('${m['bd']??''}')}','code':'${m['code']??''}'}).toList();
 final f1=(await rootBundle.load('assets/fonts/Kufi-400.ttf')).buffer.asUint8List();
 final f2=(await rootBundle.load('assets/fonts/Kufi-700.ttf')).buffer.asUint8List();
 final lg=(await rootBundle.load('assets/icons/logo-emblem-512.webp')).buffer.asUint8List();
 return compute(_buildQrPdf,<String,Object>{'rows':rows,'f1':f1,'f2':f2,'logo':lg,'bw':bw});
}

Future<Uint8List> _buildQrPdf(Map<String,Object> a) async {
 final members=(a['rows'] as List).cast<Map<String,String>>();final bw=a['bw'] as bool;
 final font=pw.Font.ttf((a['f1'] as Uint8List).buffer.asByteData());
 final bold=pw.Font.ttf((a['f2'] as Uint8List).buffer.asByteData());
 final logo=pw.MemoryImage(a['logo'] as Uint8List);
 final doc=pw.Document();
 for(var i=0;i<members.length;i+=4){final batch=members.skip(i).take(4).toList();doc.addPage(pw.Page(pageFormat:PdfPageFormat.a4,margin:const pw.EdgeInsets.all(28),theme:pw.ThemeData.withFont(base:font,bold:bold),build:(_)=>pw.Wrap(spacing:18,runSpacing:18,children:batch.map((m)=>pw.Container(width:260,height:380,padding:const pw.EdgeInsets.all(12),decoration:pw.BoxDecoration(color:bw?PdfColors.white:PdfColor.fromHex('#FFFAF0'),border:pw.Border.all(color:PdfColor.fromHex('#2D2563'),width:2),borderRadius:pw.BorderRadius.circular(12)),child:pw.Column(children:[
 pw.Directionality(textDirection:pw.TextDirection.rtl,child:pw.Text('كشافة مارمينا وأبي سيفين',style:pw.TextStyle(fontSize:11,fontWeight:pw.FontWeight.bold))),pw.SizedBox(height:10),pw.Image(logo,width:46,height:46),pw.SizedBox(height:12),pw.BarcodeWidget(barcode:pw.Barcode.qrCode(),data:'https://abanoub-nassif.github.io/scouts-app/#q=${m['tok']}',width:170,height:170),pw.SizedBox(height:14),pw.Directionality(textDirection:pw.TextDirection.rtl,child:pw.Text(m['name']!,textAlign:pw.TextAlign.center,style:pw.TextStyle(fontSize:14,fontWeight:pw.FontWeight.bold))),pw.Directionality(textDirection:pw.TextDirection.rtl,child:pw.Text(m['role']!,style:const pw.TextStyle(fontSize:10))),pw.Directionality(textDirection:pw.TextDirection.rtl,child:pw.Text('السن: ${m['age']} سنة',style:const pw.TextStyle(fontSize:10))),pw.Text('${m['code']??''}',style:const pw.TextStyle(fontSize:10))
 ]))).toList())));}
 return doc.save();
}
