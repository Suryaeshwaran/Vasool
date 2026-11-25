import 'firebase_options.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:material_ui/material_ui.dart';
import 'data/repo.dart';
import 'screens/home_screen.dart';
import 'screens/login_screen.dart';
import 'strings.dart';


Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform); // uses android/app/google-services.json
  // Enable offline persistence so edits and payments survive brief disconnects.
  // New-record creation (which needs a server-side counter) will time out fast
  // and show an error rather than silently queue a write with a wrong ID.
  FirebaseFirestore.instance.settings = const Settings(
    persistenceEnabled: true,
    cacheSizeBytes: Settings.CACHE_SIZE_UNLIMITED,
  );
  runApp(const Vasool());
}

/// Shows the login screen until an allowed Google account is signed in.
class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: Repo.i.authChanges,
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return const Scaffold(
              body: Center(child: CircularProgressIndicator()));
        }
        return Repo.isAllowed(snap.data)
            ? const HomeScreen()
            : const LoginScreen();
      },
    );
  }
}

class Vasool extends StatelessWidget {
  const Vasool({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: S.appName,
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorSchemeSeed: const Color(0xFF0F6E13),
        appBarTheme: const AppBarTheme(
          backgroundColor: Color.fromARGB(255, 3, 82, 7),
          foregroundColor: Colors.white,
          iconTheme: IconThemeData(color: Colors.white),
        ),
      ),
      home: const AuthGate(),
    );
  }
}