import '../lib/core/services/face_recognition_service.dart';

void main() {
  int passed = 0;
  int failed = 0;

  void assertTest(String name, bool condition) {
    if (condition) {
      print('PASS: $name');
      passed++;
    } else {
      print('FAIL: $name');
      failed++;
    }
  }

  print('--- Running User-Linked Face Authentication & Anti-Proxy Tests ---');

  // 1. Threshold verification
  assertTest(
    'Face recognition threshold is 0.60 (60%)',
    FaceRecognitionService.matchThreshold == 0.60,
  );

  // 2. Generate simulated biometric vectors
  // User 1 base registered face
  final user1RegisteredFace = FaceRecognitionService.l2Normalize([
    0.8, 0.6, 0.4, 0.2, 0.1, 0.5, 0.7, 0.3
  ]);

  // User 1 scanned face (slight angle/lighting variation: cosine sim ~0.99)
  final user1ScannedFace = FaceRecognitionService.l2Normalize([
    0.82, 0.59, 0.38, 0.21, 0.11, 0.49, 0.71, 0.31
  ]);

  // User 2 face (different person: cosine sim ~0.2)
  final user2Face = FaceRecognitionService.l2Normalize([
    -0.2, 0.1, 0.8, 0.6, 0.7, -0.1, 0.2, 0.8
  ]);

  // 3. User 1 authentication on User 1 account
  final user1Result = FaceRecognitionService.compareEmbeddings(
    user1ScannedFace,
    user1RegisteredFace,
  );
  assertTest(
    'User 1 face passes authentication on User 1 account (match >= 60%)',
    user1Result.isMatch == true && user1Result.matchPercentage >= 60.0,
  );

  // 4. User 2 face presented on User 1 account (IMPERSONATION ATTEMPT)
  final proxyResult = FaceRecognitionService.compareEmbeddings(
    user2Face,
    user1RegisteredFace,
  );
  assertTest(
    'User 2 face is strictly REJECTED on User 1 account (match < 60%)',
    proxyResult.isMatch == false && proxyResult.matchPercentage < 60.0,
  );

  // 5. Anti-Proxy Cross-Account Uniqueness Test:
  // When User 2 tries to register User 1's face, system must detect duplicate
  final registeredUsersMap = <String, List<double>>{
    'user-1-uid': user1RegisteredFace,
    'user-2-uid': user2Face,
  };

  final duplicateMatch = FaceRecognitionService.findMatchingKey(
    user1ScannedFace,
    registeredUsersMap,
  );
  assertTest(
    'findMatchingKey identifies existing account when a duplicate face is registered',
    duplicateMatch == 'user-1-uid',
  );

  // 6. Completely unique face registration
  final user3UniqueFace = FaceRecognitionService.l2Normalize([
    0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 0.0
  ]);
  final uniqueMatch = FaceRecognitionService.findMatchingKey(
    user3UniqueFace,
    registeredUsersMap,
  );
  assertTest(
    'findMatchingKey returns null when face is unique across all user accounts',
    uniqueMatch == null,
  );

  // 7. Security: Empty embedding must fail
  final emptyResult = FaceRecognitionService.compareEmbeddings(
    user1ScannedFace,
    [],
  );
  assertTest(
    'Missing or empty embedding returns isMatch == false',
    emptyResult.isMatch == false && emptyResult.matchPercentage == 0.0,
  );

  print('------------------------------------------------------------------');
  print('Result: $passed passed, $failed failed');

  if (failed > 0) {
    throw Exception('$failed tests failed!');
  }
}
