import 'dart:async';
import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../models/app_user.dart';
import '../models/session_credential.dart';
import '../services/api_client.dart';
import '../services/ble_advertiser.dart';
import 'login_screen.dart';

class TeacherScreen extends StatefulWidget { const TeacherScreen({super.key,required this.user}); final AppUser user; @override State<TeacherScreen> createState()=>_TeacherScreenState(); }
class _TeacherScreenState extends State<TeacherScreen>{
 List<Map<String,dynamic>> courses=[]; List<Map<String,dynamic>> sessions=[]; List<Map<String,dynamic>> records=[];
 Map<String,dynamic>? selectedCourse,selectedSession; SessionCredential? credential; Timer? timer;
 bool busy=false,advertising=false; String info='';
 @override void initState(){super.initState();loadCourses();}
 @override void dispose(){timer?.cancel();BleAdvertiser.instance.stop();super.dispose();}
 Future<void> loadCourses() async {try{final v=await ApiClient.instance.getCourses();if(mounted)setState(()=>courses=v);}catch(e){message(e.toString());}}
 void message(String s)=>ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(s)));
 Future<void> createCourse() async {
  final title=TextEditingController(),day=TextEditingController(),start=TextEditingController(text:'08:00'),end=TextEditingController(text:'10:00');
  await showDialog(context:context,builder:(_)=>AlertDialog(title:const Text('تعریف کلاس'),content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
   TextField(controller:title,decoration:const InputDecoration(labelText:'نام درس / کلاس')),
   TextField(controller:day,decoration:const InputDecoration(labelText:'روز هفته')),
   TextField(controller:start,decoration:const InputDecoration(labelText:'ساعت شروع (مثلاً 08:00)')),
   TextField(controller:end,decoration:const InputDecoration(labelText:'ساعت پایان (مثلاً 10:00)')),
  ])),actions:[TextButton(onPressed:()=>Navigator.pop(context),child:const Text('انصراف')),FilledButton(onPressed:()async{try{await ApiClient.instance.createCourse(title:title.text,day:day.text,startTime:start.text,endTime:end.text);if(context.mounted)Navigator.pop(context);await loadCourses();}catch(e){message(e.toString());}},child:const Text('ذخیره'))]}));
 }
 Future<void> openCourse(Map<String,dynamic> course) async {setState(()=>selectedCourse=course);await loadSessions();}
 Future<void> loadSessions() async {final c=selectedCourse;if(c==null)return;try{final v=await ApiClient.instance.getSessions(c['id'] as int);if(mounted)setState(()=>sessions=v);}catch(e){message(e.toString());}}
 Future<void> startSession() async {
  final title=TextEditingController(text:'جلسه جدید');
  final ok=await showDialog<bool>(context:context,builder:(_)=>AlertDialog(title:const Text('جلسه جدید'),content:TextField(controller:title,decoration:const InputDecoration(labelText:'عنوان جلسه')),actions:[TextButton(onPressed:()=>Navigator.pop(context,false),child:const Text('انصراف')),FilledButton(onPressed:()=>Navigator.pop(context,true),child:const Text('شروع'))]));
  if(ok!=true)return;
  try{final id=await ApiClient.instance.startSession(selectedCourse!['id'] as int,title.text);await openSession({'sessionId':id,'title':title.text,'status':'active'});await loadSessions();}catch(e){message(e.toString());}
 }
 Future<void> openSession(Map<String,dynamic> s) async {timer?.cancel();if(s['status']!='active'){await BleAdvertiser.instance.stop();advertising=false;credential=null;}setState(()=>selectedSession=s);await refreshCredential();await loadRecords();if(s['status']=='active'){timer=Timer.periodic(const Duration(seconds:5),(_)=>refreshCredential());}}
 Future<void> refreshCredential() async {final s=selectedSession;if(s==null||s['status']!='active')return;try{final c=await ApiClient.instance.getCredential(s['sessionId'] as String);if(credential?.beaconCode!=c.beaconCode){await BleAdvertiser.instance.stop();await BleAdvertiser.instance.start(c.beaconCode);advertising=true;}if(mounted)setState(()=>credential=c);}catch(e){if(mounted)setState(()=>info=e.toString());}}
 Future<void> loadRecords() async {final s=selectedSession;if(s==null)return;try{final v=await ApiClient.instance.getAttendance(s['sessionId'] as String);if(mounted)setState(()=>records=v);}catch(e){message(e.toString());}}
 Future<void> stopSession() async {final s=selectedSession;if(s==null)return;try{timer?.cancel();await BleAdvertiser.instance.stop();advertising=false;await ApiClient.instance.stopSession(s['sessionId'] as String);setState(()=>selectedSession={...s,'status':'stopped'});await loadSessions();}catch(e){message(e.toString());}}
 Future<void> removeRecord(Map<String,dynamic> r) async {final s=selectedSession;if(s==null)return;try{await ApiClient.instance.deleteAttendance(s['sessionId'] as String,r['attendanceId'] as int);await loadRecords();}catch(e){message(e.toString());}}
 Future<void> removeSession(Map<String,dynamic> s) async {final yes=await confirm('حذف جلسه','تمام رکوردهای حضور این جلسه هم حذف می‌شوند. ادامه می‌دهی؟');if(!yes)return;try{await ApiClient.instance.deleteSession(s['sessionId'] as String);if(selectedSession?['sessionId']==s['sessionId']){timer?.cancel();await BleAdvertiser.instance.stop();setState((){selectedSession=null;credential=null;records=[];});}await loadSessions();}catch(e){message(e.toString());}}
 Future<bool> confirm(String title,String body) async => await showDialog<bool>(context:context,builder:(_)=>AlertDialog(title:Text(title),content:Text(body),actions:[TextButton(onPressed:()=>Navigator.pop(context,false),child:const Text('انصراف')),FilledButton(onPressed:()=>Navigator.pop(context,true),child:const Text('حذف'))]))??false;
 Future<void> logout() async {timer?.cancel();await BleAdvertiser.instance.stop();ApiClient.instance.logout();if(mounted)Navigator.pushAndRemoveUntil(context,MaterialPageRoute(builder:(_)=>const LoginScreen()),(_)=>false);}
 @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('پنل استاد'),actions:[IconButton(onPressed:logout,icon:const Icon(Icons.logout))]),body:ListView(padding:const EdgeInsets.all(16),children:[
  Text('سلام ${widget.user.displayName}',style:Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight:FontWeight.bold)),
  const SizedBox(height:12),
  if(selectedCourse==null)...[
   Row(children:[const Expanded(child:Text('کلاس‌های من',style:TextStyle(fontWeight:FontWeight.bold,fontSize:18))),FilledButton.icon(onPressed:createCourse,icon:const Icon(Icons.add),label:const Text('کلاس جدید'))]),
   const SizedBox(height:10),
   if(courses.isEmpty)const Card(child:Padding(padding:EdgeInsets.all(20),child:Text('هنوز کلاسی تعریف نکرده‌ای.'))),
   ...courses.map((c)=>Card(child:ListTile(leading:const CircleAvatar(child:Icon(Icons.menu_book)),title:Text(c['title']),subtitle:Text('${c['day']} • ${c['startTime']} تا ${c['endTime']}'),onTap:()=>openCourse(c),trailing:IconButton(icon:const Icon(Icons.delete_outline),onPressed:()async{if(await confirm('حذف کلاس','جلسه‌ها و حضورهای این کلاس نیز حذف می‌شوند.')){await ApiClient.instance.deleteCourse(c['id'] as int);await loadCourses();}}))))
  ] else ...[
   Row(children:[IconButton(onPressed:()async{timer?.cancel();await BleAdvertiser.instance.stop();if(mounted){setState((){selectedCourse=null;selectedSession=null;credential=null;records=[];advertising=false;});}},icon:const Icon(Icons.arrow_back)),Expanded(child:Text(selectedCourse!['title'],style:const TextStyle(fontWeight:FontWeight.bold,fontSize:18))),FilledButton.icon(onPressed:startSession,icon:const Icon(Icons.add),label:const Text('جلسه جدید'))]),
   Text('${selectedCourse!['day']} • ${selectedCourse!['startTime']} تا ${selectedCourse!['endTime']}'),
   const SizedBox(height:12),
   if(sessions.isEmpty)const Card(child:Padding(padding:EdgeInsets.all(16),child:Text('هنوز جلسه‌ای ثبت نشده است.'))),
   ...sessions.map((s)=>Card(child:ListTile(title:Text(s['title']??'جلسه'),subtitle:Text('${s['status']=='active'?'فعال':'پایان‌یافته'} • ${s['attendanceCount']??0} نفر'),onTap:()=>openSession(s),trailing:IconButton(icon:const Icon(Icons.delete_outline),onPressed:()=>removeSession(s))))),
   if(selectedSession!=null)...[
    const Divider(height:28),
    Text(selectedSession!['title']??'جلسه انتخاب‌شده',style:const TextStyle(fontSize:18,fontWeight:FontWeight.bold)),
    if(selectedSession!['status']=='active')...[
     const SizedBox(height:12),
     if(credential!=null)Center(child:Container(color:Colors.white,padding:const EdgeInsets.all(12),child:QrImageView(data:credential!.qrPayload,size:220))),
     const Center(child:Text('QR را دانشجو اسکن کند؛ کد BLE جداگانه پخش می‌شود.')),
     Text('وضعیت بلوتوث: ${advertising?'در حال پخش':'در انتظار پخش'}',textAlign:TextAlign.center),
     OutlinedButton.icon(onPressed:stopSession,icon:const Icon(Icons.stop),label:const Text('پایان جلسه'))
    ],
    Row(children:[Expanded(child:Text('حاضران: ${records.length}',style:const TextStyle(fontWeight:FontWeight.bold))),IconButton(onPressed:loadRecords,icon:const Icon(Icons.refresh))]),
    ...records.map((r)=>ListTile(leading:const Icon(Icons.check_circle,color:Colors.green),title:Text(r['studentName']??''),subtitle:Text('${r['studentNumber']??''} • ${r['registeredAt']??''}'),trailing:IconButton(icon:const Icon(Icons.delete_outline),onPressed:()=>removeRecord(r))))
   ]
  ],
  if(info.isNotEmpty)Text(info,style:const TextStyle(color:Colors.red))
 ]));
}
