import 'dart:typed_data';

import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final storageRepositoryProvider = Provider<StorageRepository>((ref) {
  return StorageRepository(FirebaseStorage.instance);
});

/// Firebase Storage에 이미지를 업로드하는 리포지토리.
class StorageRepository {
  StorageRepository(this._storage);

  final FirebaseStorage _storage;

  /// 프로필 사진을 `users/{uid}/profile.jpg`에 업로드하고 다운로드 URL을 반환한다.
  ///
  /// [bytes]는 선택한 이미지의 원본 바이트(`XFile.readAsBytes()`).
  /// 플랫폼에 상관없이 동작하도록 `putData`를 사용한다.
  Future<String> uploadProfileImage(String uid, Uint8List bytes) async {
    final ref = _storage.ref('users/$uid/profile.jpg');
    await ref.putData(
      bytes,
      SettableMetadata(contentType: 'image/jpeg'),
    );
    return ref.getDownloadURL();
  }
}
