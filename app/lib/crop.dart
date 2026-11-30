import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';

Future<XFile?> cropPhoto(BuildContext context, XFile file) async {
 final raw=await file.readAsBytes();
 final decoded=img.decodeImage(raw);
 if(decoded==null)throw Exception('invalid image');
 final oriented=img.bakeOrientation(decoded);
 final png=Uint8List.fromList(img.encodePng(oriented));
 final codec=await ui.instantiateImageCodec(png);
 final frame=await codec.getNextFrame();codec.dispose();
 if(!context.mounted){frame.image.dispose();return null;}
 final out=await showModalBottomSheet<Uint8List>(context:context,isScrollControlled:true,backgroundColor:const Color(0xFFFFFDF8),shape:const RoundedRectangleBorder(borderRadius:BorderRadius.vertical(top:Radius.circular(28))),builder:(_)=>PhotoCrop(image:frame.image,source:oriented));
 frame.image.dispose();
 return out==null?null:XFile.fromData(out,mimeType:'image/jpeg',name:'photo.jpg');
}
class PhotoCrop extends StatefulWidget {
 final ui.Image image;final img.Image source;
 const PhotoCrop({super.key,required this.image,required this.source});
 @override State<PhotoCrop> createState()=>_PhotoCropState();
}
class _PhotoCropState extends State<PhotoCrop>{
 double zoom=1,startZoom=1;Offset offset=Offset.zero,startOffset=Offset.zero,focal=Offset.zero;
 double get base=>280/math.min(widget.image.width,widget.image.height);
 void clamp(){final w=widget.image.width*base*zoom,h=widget.image.height*base*zoom;offset=Offset(offset.dx.clamp(-(w-280)/2,(w-280)/2),offset.dy.clamp(-(h-280)/2,(h-280)/2));}
 void resize(double z){setState((){offset=offset*(z/zoom);zoom=z;clamp();});}
 void save(){final scale=base*zoom;final left=(widget.source.width*scale-280)/2-offset.dx,top=(widget.source.height*scale-280)/2-offset.dy;final crop=img.copyCrop(widget.source,x:(left/scale).round(),y:(top/scale).round(),width:(280/scale).round(),height:(280/scale).round());final out=img.copyResize(crop,width:256,height:256,interpolation:img.Interpolation.cubic);Navigator.pop(context,Uint8List.fromList(img.encodeJpg(out,quality:85)));}
 @override Widget build(BuildContext context)=>SafeArea(child:Padding(padding:const EdgeInsets.fromLTRB(20,18,20,20),child:Column(mainAxisSize:MainAxisSize.min,children:[
 Row(children:[const Expanded(child:Text('ظبّط الصورة',style:TextStyle(fontSize:19,fontWeight:FontWeight.w800,color:Color(0xFF2D2563)))),IconButton(onPressed:()=>Navigator.pop(context),icon:const Icon(Icons.close))]),
 const Text('حرّك الصورة وكبّرها لحد ما تبقى جوّه الدايرة',style:TextStyle(fontSize:13,color:Color(0xFF626B86))),const SizedBox(height:16),
 SizedBox(width:300,height:300,child:GestureDetector(onScaleStart:(d){startZoom=zoom;startOffset=offset;focal=d.localFocalPoint;},onScaleUpdate:(d){setState((){zoom=(startZoom*d.scale).clamp(1,4);final k=zoom/startZoom;offset=(startOffset+const Offset(150,150)-focal)*k+d.localFocalPoint-const Offset(150,150);clamp();});},child:CustomPaint(painter:_CropPainter(widget.image,base*zoom,offset)))),
 Slider(value:zoom,min:1,max:4,onChanged:resize,activeColor:const Color(0xFF2D2563)),
 Row(children:[Expanded(child:OutlinedButton(onPressed:()=>Navigator.pop(context),child:const Text('إلغاء'))),const SizedBox(width:12),Expanded(child:FilledButton(onPressed:save,style:FilledButton.styleFrom(backgroundColor:const Color(0xFF2D2563)),child:const Text('استخدم الصورة')))]),
 ])));
}
class _CropPainter extends CustomPainter{
 final ui.Image image;final double scale;final Offset offset;
 _CropPainter(this.image,this.scale,this.offset);
 @override void paint(Canvas c,Size size){c.save();c.clipRect(Offset.zero&size);c.drawColor(const Color(0xFF111111),BlendMode.src);final w=image.width*scale,h=image.height*scale;c.drawImageRect(image,Rect.fromLTWH(0,0,image.width.toDouble(),image.height.toDouble()),Rect.fromLTWH(150-w/2+offset.dx,150-h/2+offset.dy,w,h),Paint()..filterQuality=FilterQuality.high);final mask=Path()..addRect(Offset.zero&size)..addOval(Rect.fromCircle(center:const Offset(150,150),radius:140))..fillType=PathFillType.evenOdd;c.drawPath(mask,Paint()..color=const Color(0x88000000));c.drawCircle(const Offset(150,150),140,Paint()..color=Colors.white..style=PaintingStyle.stroke..strokeWidth=3);c.restore();}
 @override bool shouldRepaint(covariant _CropPainter old)=>true;
}
