import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:hive_flutter/hive_flutter.dart';

class AuthService {
  static const String authBoxName = 'auth_box';
  FirebaseAuth get _auth => FirebaseAuth.instance;

  User? get currentUser {
    try {
      return _auth.currentUser;
    } catch (_) {
      return null;
    }
  }

  Box? get _boxSync {
    if (Hive.isBoxOpen(authBoxName)) {
      return Hive.box(authBoxName);
    }
    return null;
  }

  Future<Box> _getBox() async {
    if (Hive.isBoxOpen(authBoxName)) {
      return Hive.box(authBoxName);
    }
    return await Hive.openBox(authBoxName);
  }

  /// Returns true if either a Firebase session exists or a local persistent session is active.
  bool get isSessionActive {
    try {
      if (_auth.currentUser != null) return true;
    } catch (_) {
      // Headless tests or early startup
    }
    final box = _boxSync;
    if (box != null) {
      return box.get('is_logged_in', defaultValue: false) == true;
    }
    return false;
  }

  /// Returns true if the active session is a guest session.
  bool get isGuestSession {
    final box = _boxSync;
    if (box != null) {
      return box.get('is_guest', defaultValue: false) == true;
    }
    return false;
  }

  String? get savedUserName {
    try {
      if (_auth.currentUser?.displayName != null &&
          _auth.currentUser!.displayName!.isNotEmpty) {
        return _auth.currentUser!.displayName;
      }
    } catch (_) {}
    return _boxSync?.get('user_name') as String?;
  }

  String? get savedUserEmail {
    try {
      if (_auth.currentUser?.email != null &&
          _auth.currentUser!.email!.isNotEmpty) {
        return _auth.currentUser!.email;
      }
    } catch (_) {}
    return _boxSync?.get('user_email') as String?;
  }

  String? get savedProvider {
    return _boxSync?.get('login_provider') as String?;
  }

  /// Persists session metadata locally.
  Future<void> saveSession({
    required bool isGuest,
    required String provider,
    String? name,
    String? email,
    String? uid,
  }) async {
    final box = await _getBox();
    await box.put('is_logged_in', true);
    await box.put('is_guest', isGuest);
    await box.put('login_provider', provider);
    if (name != null) await box.put('user_name', name);
    if (email != null) await box.put('user_email', email);
    if (uid != null) await box.put('user_id', uid);
  }

  /// Signs in as guest and saves session state across app restarts.
  Future<void> signInAsGuest() async {
    try {
      // Attempt anonymous Firebase login if enabled in Firebase Console
      await _auth.signInAnonymously();
    } catch (e) {
      debugPrint("Anonymous Firebase auth unavailable or not enabled: $e");
    }

    await saveSession(
      isGuest: true,
      provider: 'guest',
      name: 'Guest User',
      email: 'guest@expensetrace.local',
    );
  }

  /// Signs in with Apple demo session and saves session state.
  Future<void> signInWithAppleDemo() async {
    await saveSession(
      isGuest: true,
      provider: 'apple',
      name: 'Apple User',
      email: 'user@icloud.com',
    );
  }

  /// Signs in with Google and saves session state across app restarts.
  Future<User?> signInWithGoogle() async {
    try {
      User? user;
      if (kIsWeb) {
        GoogleAuthProvider googleProvider = GoogleAuthProvider();
        final userCredential = await _auth.signInWithPopup(googleProvider);
        user = userCredential.user;
      } else {
        final GoogleSignInAccount? googleUser = await GoogleSignIn().signIn();
        if (googleUser == null) return null;

        final GoogleSignInAuthentication googleAuth =
            await googleUser.authentication;

        final credential = GoogleAuthProvider.credential(
          accessToken: googleAuth.accessToken,
          idToken: googleAuth.idToken,
        );

        final userCredential = await _auth.signInWithCredential(credential);
        user = userCredential.user;
      }

      if (user != null) {
        await saveSession(
          isGuest: false,
          provider: 'google',
          name: user.displayName,
          email: user.email,
          uid: user.uid,
        );
      }
      return user;
    } catch (e, stack) {
      debugPrint("G-SIGNIN-ERROR: $e");
      debugPrint("STACKTRACE: $stack");
      return null;
    }
  }

  /// Silently restores Google session if available on app boot.
  Future<User?> trySilentLogin() async {
    if (_auth.currentUser != null) {
      final user = _auth.currentUser!;
      await saveSession(
        isGuest: false,
        provider: 'google',
        name: user.displayName,
        email: user.email,
        uid: user.uid,
      );
      return user;
    }

    if (!kIsWeb) {
      try {
        final googleSignIn = GoogleSignIn();
        if (await googleSignIn.isSignedIn()) {
          final googleUser = await googleSignIn.signInSilently();
          if (googleUser != null) {
            final googleAuth = await googleUser.authentication;
            final credential = GoogleAuthProvider.credential(
              accessToken: googleAuth.accessToken,
              idToken: googleAuth.idToken,
            );
            final userCredential = await _auth.signInWithCredential(credential);
            final user = userCredential.user;
            if (user != null) {
              await saveSession(
                isGuest: false,
                provider: 'google',
                name: user.displayName,
                email: user.email,
                uid: user.uid,
              );
              return user;
            }
          }
        }
      } catch (e) {
        debugPrint("Silent sign-in check failed: $e");
      }
    }
    return null;
  }

  /// Fully clears session state from both persistent storage and Firebase.
  Future<void> signOut() async {
    try {
      final box = await _getBox();
      await box.clear();
    } catch (e) {
      debugPrint("Error clearing auth box: $e");
    }

    try {
      await _auth.signOut();
    } catch (e) {
      debugPrint("Error during Firebase signOut: $e");
    }

    if (!kIsWeb) {
      try {
        await GoogleSignIn().signOut();
      } catch (e) {
        debugPrint("Error during GoogleSignIn signOut: $e");
      }
    }
  }
}
