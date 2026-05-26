import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:tradebuddy/data/repositories/user_repository.dart';

final authServiceProvider = Provider<AuthService>((_) => AuthService());

class AuthService {
  final _auth = FirebaseAuth.instance;

  Future<void> signUp({required String email, required String password}) async {
    final cred = await _auth.createUserWithEmailAndPassword(
        email: email, password: password);
    final repo = UserRepository(uid: cred.user!.uid);
    await repo.createUser(email: email);
  }

  Future<void> signIn({required String email, required String password}) async {
    await _auth.signInWithEmailAndPassword(email: email, password: password);
  }

  Future<void> signOut() async {
    await _auth.signOut();
  }

  Future<void> sendPasswordReset(String email) async {
    await _auth.sendPasswordResetEmail(email: email);
  }
}
