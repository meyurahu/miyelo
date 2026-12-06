import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/adoption_request_model.dart';
import '../models/cat_model.dart';
import '../models/followup_check_model.dart';

class FirestoreService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  // --- KEDİ İLANLARI (CATS) ---

  Stream<List<CatModel>> getAvailableCats({String? city}) {
    var query = _firestore
        .collection('cats')
        .where('status', isEqualTo: 'available')
        .orderBy('createdAt', descending: true);

    if (city != null && city.trim().isNotEmpty) {
      query = _firestore
          .collection('cats')
          .where('status', isEqualTo: 'available')
          .where('city', isEqualTo: city.trim())
          .orderBy('createdAt', descending: true);
    }

    return query.snapshots().map(
          (snapshot) =>
              snapshot.docs.map((doc) => CatModel.fromFirestore(doc)).toList(),
        );
  }

  Stream<List<CatModel>> getCatsByOwner(String ownerId) {
    return _firestore
        .collection('cats')
        .where('ownerId', isEqualTo: ownerId)
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map(
          (snapshot) =>
              snapshot.docs.map((doc) => CatModel.fromFirestore(doc)).toList(),
        );
  }

  Future<String> addCat(CatModel cat) async {
    final docRef = await _firestore.collection('cats').add(cat.toMap());
    return docRef.id;
  }

  Future<void> updateCatStatus(String catId, String status) {
    return _firestore.collection('cats').doc(catId).update({'status': status});
  }

  // --- SAHİPLENME BAŞVURULARI (ADOPTION REQUESTS) ---

  Future<String> submitAdoptionRequest(AdoptionRequestModel request) async {
    final batch = _firestore.batch();
    final requestRef = _firestore.collection('adoption_requests').doc();
    final catRef = _firestore.collection('cats').doc(request.catId);

    batch.set(requestRef, request.toMap());
    batch.update(catRef, {'status': 'pending'});

    await batch.commit();
    return requestRef.id;
  }

  Stream<List<AdoptionRequestModel>> getIncomingRequestsForOwner(
    String ownerId,
  ) {
    return _firestore
        .collection('adoption_requests')
        .where('ownerId', isEqualTo: ownerId)
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map(
          (snapshot) => snapshot.docs
              .map((doc) => AdoptionRequestModel.fromFirestore(doc))
              .toList(),
        );
  }

  Stream<List<AdoptionRequestModel>> getMyAdoptionRequests(String adopterId) {
    return _firestore
        .collection('adoption_requests')
        .where('adopterId', isEqualTo: adopterId)
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map(
          (snapshot) => snapshot.docs
              .map((doc) => AdoptionRequestModel.fromFirestore(doc))
              .toList(),
        );
  }

  /// Başvuru onaylandığında kedi durumunu 'adopted' yapar ve 7, 30, 90. gün takip kayıtlarını otomatik oluşturur.
  Future<void> approveAdoptionRequest(AdoptionRequestModel request) async {
    final batch = _firestore.batch();
    final now = DateTime.now();

    final requestRef =
        _firestore.collection('adoption_requests').doc(request.id);
    final catRef = _firestore.collection('cats').doc(request.catId);

    batch.update(requestRef, {
      'status': 'approved',
      'updatedAt': Timestamp.fromDate(now),
    });
    batch.update(catRef, {'status': 'adopted'});

    for (final days in [7, 30, 90]) {
      final followupRef = _firestore.collection('followup_checks').doc();
      final followup = FollowupCheckModel(
        id: followupRef.id,
        adoptionRequestId: request.id,
        catId: request.catId,
        adopterId: request.adopterId,
        ownerId: request.ownerId,
        dayMilestone: days,
        dueDate: now.add(Duration(days: days)),
      );
      batch.set(followupRef, followup.toMap());
    }

    await batch.commit();
  }

  Future<void> rejectAdoptionRequest(AdoptionRequestModel request) async {
    final batch = _firestore.batch();
    final requestRef =
        _firestore.collection('adoption_requests').doc(request.id);
    final catRef = _firestore.collection('cats').doc(request.catId);

    batch.update(requestRef, {
      'status': 'rejected',
      'updatedAt': Timestamp.fromDate(DateTime.now()),
    });
    batch.update(catRef, {'status': 'available'});

    await batch.commit();
  }

  // --- SAHİPLENME SONRASI TAKİP (FOLLOW-UP CHECKS) ---

  Stream<List<FollowupCheckModel>> getFollowupsForAdopter(String adopterId) {
    return _firestore
        .collection('followup_checks')
        .where('adopterId', isEqualTo: adopterId)
        .orderBy('dueDate', descending: false)
        .snapshots()
        .map(
          (snapshot) => snapshot.docs
              .map((doc) => FollowupCheckModel.fromFirestore(doc))
              .toList(),
        );
  }

  Future<void> submitFollowupReport({
    required String followupId,
    required String healthNote,
    String? photoUrl,
  }) {
    return _firestore.collection('followup_checks').doc(followupId).update({
      'status': 'submitted',
      'healthNote': healthNote.trim(),
      'photoUrl': photoUrl,
      'submittedAt': Timestamp.fromDate(DateTime.now()),
    });
  }
}