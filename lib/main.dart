
import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:zego_uikit/zego_uikit.dart';
import 'package:zego_uikit_prebuilt_call/zego_uikit_prebuilt_call.dart';
import 'package:zego_uikit_signaling_plugin/zego_uikit_signaling_plugin.dart';

import 'firebase_options.dart';
import 'login_screen.dart';
import 'home_screen.dart';

const int zegoAppId = 504146282; // Replace with your AppID
const String zegoAppSign = '40f2aef98c2128be2662b72d867c90258b728aadebe586f0bcdfa0194848bc4f'; // Replace this

final GlobalKey<NavigatorState> navigatorKey =
    GlobalKey<NavigatorState>();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  ZegoUIKitPrebuiltCallInvitationService().setNavigatorKey(
    navigatorKey,
  );

  await ZegoUIKit().initLog();

  await ZegoUIKitPrebuiltCallInvitationService().useSystemCallingUI(
    [ZegoUIKitSignalingPlugin()],
  );

  runApp(const ChatConnectApp());
}

class ChatConnectApp extends StatelessWidget {
  const ChatConnectApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      navigatorKey: navigatorKey,
      debugShowCheckedModeBanner: false,
      title: 'ChatConnect',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF075E54),
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: Color(0xFF075E54),
          foregroundColor: Colors.white,
        ),
        useMaterial3: true,
      ),
      home: const AuthGate(),
    );
  }
}

class AuthGate extends StatefulWidget {
  const AuthGate({super.key});

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  String? initializedUid;

  Future<void> setupZego(User user) async {
    if (initializedUid == user.uid) return;

    final doc = await FirebaseAuth.instance.currentUser;
    if (doc == null) return;

    await ZegoUIKitPrebuiltCallInvitationService().init(
      appID: zegoAppId,
      appSign: zegoAppSign,
      userID: user.uid.replaceAll(RegExp(r'[^a-zA-Z0-9_]'), '_')
          .substring(0, user.uid.length > 32 ? 32 : user.uid.length),
      userName: user.displayName ?? 'ChatConnect User',
      plugins: [ZegoUIKitSignalingPlugin()],
    );

    initializedUid = user.uid;
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }

        final user = snapshot.data;
        if (user == null) {
          return const LoginScreen();
        }

        return FutureBuilder<void>(
          future: setupZego(user),
          builder: (context, zegoSnapshot) {
            if (zegoSnapshot.hasError) {
              return Scaffold(
                body: Center(
                  child: Text('Call service error: ${zegoSnapshot.error}'),
                ),
              );
            }
            if (zegoSnapshot.connectionState != ConnectionState.done) {
              return const Scaffold(
                body: Center(child: CircularProgressIndicator()),
              );
            }
            return const HomeScreen();
          },
        );
      },
    );
  }
}
