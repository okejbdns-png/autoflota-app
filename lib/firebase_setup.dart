import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';

import 'app_config.dart';

const FirebaseOptions firebaseOptions = FirebaseOptions(
  apiKey: kFbApiKey,
  appId: kFbAppId,
  messagingSenderId: kFbSenderId,
  projectId: kFbProjectId,
  storageBucket: kFbStorageBucket,
);

Future<void> ensureFirebase() async {
  if (Firebase.apps.isEmpty) {
    await Firebase.initializeApp(options: firebaseOptions);
  }
}

/// Klucz rodziny wpisany na tym telefonie (null = telefon niepołączony).
String? familyKey;

bool validFamilyKey(String k) => RegExp(r'^[A-Za-z0-9_-]{16,100}$').hasMatch(k);

/// Kolekcja danych rodziny: families/{klucz}/{name}
CollectionReference<Map<String, dynamic>> familyCol(String name) =>
    FirebaseFirestore.instance
        .collection('families')
        .doc(familyKey!)
        .collection(name);
