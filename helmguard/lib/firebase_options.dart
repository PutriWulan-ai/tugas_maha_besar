// PLACEHOLDER (opsional) - hanya untuk PUSH NOTIFICATION via FCM.
// Data & login memakai Supabase; Firebase dipakai hanya untuk mengirim notifikasi ke HP.
// Untuk mengaktifkan push: dart pub global activate flutterfire_cli && flutterfire configure
// (perintah itu MENIMPA file ini). Selama masih placeholder, push nonaktif & aplikasi tetap berjalan.
import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;

class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform => throw UnsupportedError(
        'firebase_options.dart belum dibuat (push FCM nonaktif). '
        'Jalankan `flutterfire configure` untuk mengaktifkannya.',
      );
}
