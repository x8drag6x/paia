import 'package:flutter/material.dart';
import '../models/app_user.dart';
import '../services/api_client.dart';
import 'student_screen.dart';
import 'teacher_screen.dart';

class LoginScreen extends StatefulWidget {
 const LoginScreen({super.key});
 @override State<LoginScreen> createState()=>_LoginScreenState();
}
class _LoginScreenState extends State<LoginScreen>{
 final username=TextEditingController(); final password=TextEditingController();
 bool loading=false,hide=true;
 @override void dispose(){username.dispose();password.dispose();super.dispose();}
 Future<void> login() async {
  if(username.text.trim().isEmpty||password.text.isEmpty){message('نام کاربری و رمز عبور را وارد کن.');return;}
  setState(()=>loading=true);
  try{
   final user=await ApiClient.instance.login(username.text,password.text);
   if(!mounted)return;
   Navigator.pushReplacement(context,MaterialPageRoute(builder:(_)=>TeacherScreen(user:user)));
  }catch(e){message(e.toString());}finally{if(mounted)setState(()=>loading=false);}
 }
 void message(String text)=>ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(text)));
 @override Widget build(BuildContext context)=>Scaffold(
  body:SafeArea(child:Center(child:SingleChildScrollView(padding:const EdgeInsets.all(24),child:ConstrainedBox(constraints:const BoxConstraints(maxWidth:430),child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
   const Icon(Icons.fact_check_rounded,size:64,color:Color(0xFF2457C5)),
   const SizedBox(height:18),Text('سامانه حضور و غیاب',textAlign:TextAlign.center,style:Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight:FontWeight.bold)),
   const SizedBox(height:8),const Text('ورود استاد یا ثبت حضور دانشجو',textAlign:TextAlign.center),
   const SizedBox(height:28),
   TextField(controller:username,decoration:const InputDecoration(labelText:'نام کاربری استاد',prefixIcon:Icon(Icons.person_outline))),
   const SizedBox(height:12),
   TextField(controller:password,obscureText:hide,onSubmitted:(_)=>login(),decoration:InputDecoration(labelText:'رمز عبور',prefixIcon:const Icon(Icons.lock_outline),suffixIcon:IconButton(onPressed:()=>setState(()=>hide=!hide),icon:Icon(hide?Icons.visibility:Icons.visibility_off)))),
   const SizedBox(height:16),ElevatedButton(onPressed:loading?null:login,child:loading?const CircularProgressIndicator():const Text('ورود استاد')),
   const SizedBox(height:18),const Divider(),const SizedBox(height:12),
   OutlinedButton.icon(onPressed:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>const StudentScreen())),icon:const Icon(Icons.qr_code_scanner),label:const Text('ورود دانشجو بدون حساب کاربری')),
   const SizedBox(height:12),const Text('دانشجو نیازی به ثبت‌نام یا ورود ندارد؛ برای ثبت حضور، اطلاعات و QR جلسه را وارد می‌کند.',textAlign:TextAlign.center,style:TextStyle(color:Colors.black54,fontSize:12))
  ]))))));
}
