import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';
import 'site_sheet.dart';
import 'site_tokens.dart';

Future<XFile?> cropPhoto(BuildContext context, XFile file) async {
 final raw=await file.readAsBytes();
 final decoded=img.decodeImage(raw);
 if(decoded==null)throw Exception('invalid image');
 final oriented=img.bakeOrientation(decoded);
 final png=Uint8List.fromList(img.encodePng(oriented));
 final codec=await ui.instantiateImageCodec(png);
 final frame=await codec.getNextFrame();codec.dispose();
 if(!context.mounted){frame.image.dispose();return null;}
 final out=await showSiteDialog<Uint8List>(context:context,builder:(_)=>PhotoCrop(image:frame.image,source:oriented));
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
 @override Widget build(BuildContext context){final t=Site.of(context);return SiteSheet(title:'الصورة الشخصية',sub:'اسحب الصورة وكبّر لحد ما تظبط',
  child:Column(children:[const SizedBox(height:6),
   Center(child:FittedBox(fit:BoxFit.scaleDown,child:ClipRRect(borderRadius:BorderRadius.circular(22),child:Container(color:t.dark?Colors.black:const Color(0xFF111111),child:SizedBox(width:300,height:300,child:GestureDetector(onScaleStart:(d){startZoom=zoom;startOffset=offset;focal=d.localFocalPoint;},onScaleUpdate:(d){setState((){zoom=(startZoom*d.scale).clamp(1,4);final k=zoom/startZoom;offset=(startOffset+const Offset(150,150)-focal)*k+d.localFocalPoint-const Offset(150,150);clamp();});},child:CustomPaint(painter:_CropPainter(widget.image,base*zoom,offset)))))))
   ),const SizedBox(height:14),
   SliderTheme(data:SliderTheme.of(context).copyWith(activeTrackColor:t.navy2,thumbColor:t.navy2,inactiveTrackColor:t.line),child:Slider(value:zoom,min:1,max:4,onChanged:resize)),
  ]),
  foot:[Expanded(child:DBtn('حفظ الصورة',save)),const SizedBox(width:9),Expanded(flex:0,child:SizedBox(width:110,child:DBtn('إلغاء',()=>Navigator.pop(context),ghost:true)))]);}
}
class _CropPainter extends CustomPainter{
 final ui.Image image;final double scale;final Offset offset;
 _CropPainter(this.image,this.scale,this.offset);
 @override void paint(Canvas c,Size size){c.save();c.clipRect(Offset.zero&size);c.drawColor(const Color(0xFF111111),BlendMode.src);final w=image.width*scale,h=image.height*scale;c.drawImageRect(image,Rect.fromLTWH(0,0,image.width.toDouble(),image.height.toDouble()),Rect.fromLTWH(150-w/2+offset.dx,150-h/2+offset.dy,w,h),Paint()..filterQuality=FilterQuality.high);final mask=Path()..addRect(Offset.zero&size)..addOval(Rect.fromCircle(center:const Offset(150,150),radius:140))..fillType=PathFillType.evenOdd;c.drawPath(mask,Paint()..color=const Color(0x8C000000));c.restore();}
 @override bool shouldRepaint(covariant _CropPainter old)=>true;
}

/// harness only (?demo=...&sheet=crop): opens the crop sheet on a generated picture
Future<void> demoCrop(BuildContext context) async {
 final src=img.Image(width:600,height:800,numChannels:4);
 for(var y=0;y<800;y++){for(var x=0;x<600;x++){src.setPixelRgba(x,y,(x*255~/600),(y*255~/800),180,255);}}
 final rec=ui.PictureRecorder();final cv=Canvas(rec);
 cv.drawRect(const Rect.fromLTWH(0,0,600,800),Paint()..shader=ui.Gradient.linear(Offset.zero,const Offset(600,800),const [Color(0xFFE9A23B),Color(0xFF3B6FE9)]));
 cv.drawCircle(const Offset(300,320),150,Paint()..color=const Color(0xFFFFE0C2));
 final uiImg=await rec.endRecording().toImage(600,800);
 if(!context.mounted)return;
 await showSiteDialog<Uint8List>(context:context,builder:(_)=>PhotoCrop(image:uiImg,source:src));
}
