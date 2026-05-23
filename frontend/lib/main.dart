import 'package:flutter/material.dart';
import 'package:frontend/screens/chat_screen.dart';
import 'package:frontend/screens/home_screen.dart';
import 'package:frontend/screens/login_screen.dart';
import 'package:frontend/screens/register_screen.dart';
import 'package:frontend/screens/incoming_call_screen.dart';
import 'package:frontend/services/api_service.dart';
import 'package:frontend/services/notification_service.dart';
import 'package:frontend/models/user.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await ApiService.instance.loadToken();
  await NotificationService.instance.init();
  runApp(const RayChatApp());
}

class RayChatApp extends StatelessWidget {
  const RayChatApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'RayChat',
      theme: ThemeData(
        brightness: Brightness.light,
        primarySwatch: Colors.indigo,
        useMaterial3: true,
        inputDecorationTheme: const InputDecorationTheme(
          border: OutlineInputBorder(),
        ),
      ),
      darkTheme: ThemeData(
        brightness: Brightness.dark,
        primarySwatch: Colors.indigo,
        useMaterial3: true,
        inputDecorationTheme: const InputDecorationTheme(
          border: OutlineInputBorder(),
        ),
      ),
      themeMode: ThemeMode.system, // Sesuaikan dengan setting sistem HP
      initialRoute: ApiService.instance.isAuthenticated ? HomeScreen.routeName : LoginScreen.routeName,
      onGenerateRoute: (settings) {
        if (settings.name == IncomingCallScreen.routeName) {
          final args = settings.arguments as Map<String, dynamic>;
          return MaterialPageRoute(
            builder: (context) => IncomingCallScreen(
              caller: args['caller'] as User,
              isVideo: args['isVideo'] as bool,
            ),
          );
        }
        return null;
      },
      routes: {
        LoginScreen.routeName: (_) => const LoginScreen(),
        RegisterScreen.routeName: (_) => const RegisterScreen(),
        HomeScreen.routeName: (_) => const HomeScreen(),
        ChatScreen.routeName: (_) => const ChatScreen(),
      },
    );
  }
}
