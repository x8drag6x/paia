import 'dart:math';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/session_credential.dart';
import '../services/api_client.dart';
import '../services/ble_scanner.dart';
import 'qr_scanner_screen.dart';

class StudentScreen extends StatefulWidget { const StudentScreen({super.key}); @override State<StudentScreen> createState()=>_StudentScreenState(); }
class _StudentScreenState extends State<StudentScreen>{
 final name=TextEditingController(),number=TextEditingController();
 bool busy=false; String status='اطلاعات خود را وارد کن و QR کلاس را اسکن کن.';
 @override void dispose(){name.dispose();number.dispose();super.dispose();}
 Future<String> deviceId() async {
  final prefs=await SharedPreferences.getInstance(); var id=prefs.getString('attendance_device_id');
  if(id==null){final random=Random.secure();id=List.generate(32,(_)=>random.nextInt(16).toRadixString(16)).join();await prefs.setString('attendance_device_id',id);}
  return id;
 }
 Future<void> submit() async {
  if(name.text.trim().isEmpty||number.text.trim().isEmpty){setState(()=>status='نام و شماره دانشجویی را وارد کن.');return;}
  setState(()=>busy=true);
  try{
   setState(()=>status='دوربین را برای اسکن QR آماده می‌کنیم...');
   final raw=await Navigator.push<String>(context,MaterialPageRoute(builder:(_)=>const QrScannerScreen()));
   if(raw==null){setState(()=>status='اسکن لغو شد.');return;}
   final session=ScannedSession.fromRawQr(raw);
   setState(()=>status='QR دریافت شد؛ در حال جست‌وجوی بلوتوث استاد...');
   final beacons=await BleScanner.instance.findBeacons(timeout:const Duration(seconds:8));
   setState(()=>status='${beacons.length} سیگنال احتمالی دریافت شد؛ در حال تطبیق با جلسه...');
   var accepted=false;
   for(final beacon in beacons){
    try{
     await ApiClient.instance.submitGuestAttendance(session:session,beaconCode:beacon.beaconCode,name:name.text.trim(),studentNumber:number.text.trim(),deviceId:await deviceId());
     accepted=true;
     break;
    }on ApiException catch(error){
     if(error.statusCode!=409)rethrow;
    }
   }
   if(!accepted)throw const ApiException('سیگنال متعلق به این جلسه پیدا نشد. نزدیک استاد بمان و QR جدید را اسکن کن.');
   if(mounted)setState(()=>status='حضور شما با موفقیت ثبت شد. برای این جلسه امکان ثبت مجدد وجود ندارد.');
  }catch(e){if(mounted)setState(()=>status=e.toString());}
  finally{if(mounted)setState(()=>busy=false);}
 }
 @override Widget build(BuildContext context)=>Scaffold(
  appBar:AppBar(title:const Text('ثبت حضور دانشجو')),
  body:ListView(padding:const EdgeInsets.all(20),children:[
   Card(child:Padding(padding:const EdgeInsets.all(18),child:Column(children:[
    const Icon(Icons.school_outlined,size:48,color:Color(0xFF2457C5)),const SizedBox(height:10),
    const Text('ثبت حضور در کلاس',style:TextStyle(fontSize:20,fontWeight:FontWeight.bold)),
    const SizedBox(height:8),const Text('حساب کاربری لازم نیست. اطلاعات شما فقط برای همین جلسه ثبت می‌شود.',textAlign:TextAlign.center,style:TextStyle(color:Colors.black54)),
    const SizedBox(height:18),
    TextField(controller:name,decoration:const InputDecoration(labelText:'نام و نام خانوادگی',prefixIcon:Icon(Icons.person_outline))),
    const SizedBox(height:12),
    TextField(controller:number,keyboardType:TextInputType.number,decoration:const InputDecoration(labelText:'شماره دانشجویی',prefixIcon:Icon(Icons.badge_outlined))),
    const SizedBox(height:18),
    ElevatedButton.icon(onPressed:busy?null:submit,icon:const Icon(Icons.qr_code_scanner),label:const Text('اسکن QR و ثبت حضور')),
    if(busy)const Padding(padding:EdgeInsets.only(top:14),child:LinearProgressIndicator())
   ]))),
   const SizedBox(height:14),Card(child:Padding(padding:const EdgeInsets.all(16),child:Text(status,textAlign:TextAlign.center)))
  ]));
}
