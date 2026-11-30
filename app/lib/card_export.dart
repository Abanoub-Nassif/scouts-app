import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'age.dart';
import 'data.dart';
import 'main.dart' show appToast;

const _channel=MethodChannel('com.marmina.scouts/files');
Future<void> exportCard(BuildContext context,Map<String,dynamic> m,AppData d,{required bool share}) async {
 final key=GlobalKey();bool busy=false;
 await showModalBottomSheet<void>(context:context,isScrollControlled:true,backgroundColor:const Color(0xFFFFFDF8),builder:(c)=>StatefulBuilder(builder:(c,set)=>SafeArea(child:SingleChildScrollView(child:Padding(padding:const EdgeInsets.all(18),child:Column(mainAxisSize:MainAxisSize.min,children:[
 RepaintBoundary(key:key,child:MembershipExportCard(member:m,data:d)),const SizedBox(height:16),
 FilledButton.icon(onPressed:busy?null:()async{set(()=>busy=true);try{await Future<void>.delayed(const Duration(milliseconds:40));final boundary=key.currentContext!.findRenderObject() as RenderRepaintBoundary;final image=await boundary.toImage(pixelRatio:2.5);final bytes=await image.toByteData(format:ui.ImageByteFormat.png);image.dispose();if(bytes==null)throw Exception('image');final result=await _channel.invokeMethod<String>(share?'shareImage':'saveImage',{'bytes':Uint8List.view(bytes.buffer),'name':'card-${m['code']??'scouts'}.png'});if(context.mounted&&result=='saved')appToast(context,'اتحفظ الكارت ✓');}catch(_){if(context.mounted)appToast(context,'مقدرتش أطلع الصورة، حاول تاني',true);}finally{if(c.mounted)set(()=>busy=false);}},icon:Icon(share?Icons.share_outlined:Icons.download_outlined),label:Text(busy?'بيجهّز الصورة…':share?'مشاركة الصورة':'احفظ الصورة على موبايلك')),
 TextButton(onPressed:()=>Navigator.pop(c),child:const Text('إغلاق')),
 ]))))));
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
