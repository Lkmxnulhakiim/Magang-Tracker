import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:supabase_flutter/supabase_flutter.dart' hide User;

class BackendService {
  BackendService._();

  static final auth = FirebaseAuth.instance;
  static final db = FirebaseFirestore.instance;
  static final supabase = Supabase.instance.client;

  static CollectionReference<Map<String, dynamic>> get users =>
      db.collection('users');

  static Future<void> createUserProfile({
    required User user,
    required String name,
    required String role,
  }) async {
    await users.doc(user.uid).set({
      'uid': user.uid,
      'name': name.trim(),
      'email': user.email,
      'role': role,
      'status': role == 'mahasiswa' ? 'active' : 'pending_verification',
      'emailVerified': user.emailVerified,
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  static Future<Map<String, dynamic>?> getUserProfile(String uid) async {
    final snapshot = await users.doc(uid).get();
    return snapshot.data();
  }

  static Future<String> uploadPrivateFile({
    required String path,
    required List<int> bytes,
    required String contentType,
  }) async {
    await supabase.storage.from('dokumen-magang').uploadBinary(
          path,
          Uint8List.fromList(bytes),
          fileOptions: FileOptions(
            contentType: contentType,
            upsert: false,
          ),
        );
    return path;
  }
}
