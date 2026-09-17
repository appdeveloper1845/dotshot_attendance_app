import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';

class EodService {
  static String getDocId(String uid, String date) => '${uid}_$date';

  static Future<Map<String, dynamic>?> fetchUserEodByDate({
    required String uid,
    required String date,
  }) async {
    if (Firebase.apps.isEmpty) return null;
    final docId = getDocId(uid, date);
    final doc = await FirebaseFirestore.instance
        .collection('eod_reports')
        .doc(docId)
        .get();
    if (doc.exists && doc.data() != null) {
      final data = Map<String, dynamic>.from(doc.data()!);
      data['docId'] = doc.id;
      return data;
    }
    return null;
  }

  static Stream<DocumentSnapshot<Map<String, dynamic>>>? streamUserEodByDate({
    required String uid,
    required String date,
  }) {
    if (Firebase.apps.isEmpty) return null;
    final docId = getDocId(uid, date);
    return FirebaseFirestore.instance
        .collection('eod_reports')
        .doc(docId)
        .snapshots();
  }

  static Stream<QuerySnapshot<Map<String, dynamic>>>? streamUserEodReports(
    String uid,
  ) {
    if (Firebase.apps.isEmpty) return null;
    return FirebaseFirestore.instance
        .collection('eod_reports')
        .where('userId', isEqualTo: uid)
        .snapshots();
  }
}
