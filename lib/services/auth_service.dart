import 'package:flutter/foundation.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';

class AuthService {
  static const String _webClientId =
      '170411335258-0oa5v413oh9e7ta7h8qu2lsane6h44eh.apps.googleusercontent.com';

  static const String driveFileScope =
      'https://www.googleapis.com/auth/drive.file';

  final FirebaseAuth _auth = FirebaseAuth.instance;

  final GoogleSignIn _googleSignIn = GoogleSignIn(
    clientId: kIsWeb ? _webClientId : null,
    serverClientId: kIsWeb ? null : _webClientId,
    scopes: [
      'email',
    ],
  );

  User? get currentUser => _auth.currentUser;

  Stream<User?> get authStateChanges => _auth.authStateChanges();

  Future<UserCredential?> signInWithGoogle() async {
    try {
      final GoogleSignInAccount? googleUser = await _googleSignIn.signIn();
      if (googleUser == null) return null; // Usuário cancelou

      final GoogleSignInAuthentication googleAuth =
          await googleUser.authentication;

      final AuthCredential credential = GoogleAuthProvider.credential(
        accessToken: googleAuth.accessToken,
        idToken: googleAuth.idToken,
      );

      return await _auth.signInWithCredential(credential);
    } catch (e) {
      debugPrint('Erro ao fazer login com o Google: $e');
      rethrow;
    }
  }

  /// Solicita o escopo do Google Drive sob demanda (ex.: antes de salvar ou restaurar backup).
  Future<bool> requestDriveScope() async {
    try {
      GoogleSignInAccount? account =
          _googleSignIn.currentUser ?? await _googleSignIn.signInSilently();
      account ??= await _googleSignIn.signIn();
      if (account == null) return false;

      final granted = await _googleSignIn.requestScopes([driveFileScope]);
      return granted;
    } catch (e) {
      debugPrint('Erro ao solicitar escopo do Google Drive: $e');
      return false;
    }
  }

  /// Restaura a sessão básica do Google Sign-In silenciosamente ao abrir o app.
  Future<GoogleSignInAccount?> restoreGoogleSession() async {
    try {
      return await _googleSignIn.signInSilently();
    } catch (e) {
      debugPrint('Erro ao restaurar sessão silenciosa do Google: $e');
      return null;
    }
  }

  Future<void> signOut() async {
    await _googleSignIn.signOut();
    await _auth.signOut();
  }
}
