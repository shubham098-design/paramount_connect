import 'package:flutter_test/flutter_test.dart';
import 'package:paramount_app/app/core/storage/registration_flow_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test(
    'saves and restores registration drafts and pending referrals',
    () async {
      await RegistrationFlowStore.saveDraft({
        'fullName': 'Shubh Sharma',
        'step': 1,
      });
      await RegistrationFlowStore.savePendingRegistration(
        registrationToken: 'registration-token',
        userId: 'shubh-sharma-3210',
      );
      await RegistrationFlowStore.saveRegistrationMediaQueue([
        {
          'uploadId': 'a' * 32,
          'originalName': 'identity.png',
          'mimeType': 'image/png',
          'size': 512,
          'registrationToken': 'registration-token',
          'attempt': 1,
        },
      ]);

      expect(await RegistrationFlowStore.loadDraft(), {
        'fullName': 'Shubh Sharma',
        'step': 1,
      });
      expect(await RegistrationFlowStore.loadPendingRegistration(), {
        'registrationToken': 'registration-token',
        'userId': 'shubh-sharma-3210',
      });
      expect(await RegistrationFlowStore.loadRegistrationMediaQueue(), [
        {
          'uploadId': 'a' * 32,
          'originalName': 'identity.png',
          'mimeType': 'image/png',
          'size': 512,
          'registrationToken': 'registration-token',
          'attempt': 1,
        },
      ]);

      await RegistrationFlowStore.clearPendingRegistration();
      expect(await RegistrationFlowStore.loadPendingRegistration(), isNull);
      await RegistrationFlowStore.clearRegistrationMediaQueue();
      expect(await RegistrationFlowStore.loadRegistrationMediaQueue(), isEmpty);
    },
  );

  test(
    'preserves backup progress for a registration and resets it for a new one',
    () async {
      final uploadId = 'a' * 32;
      await RegistrationFlowStore.savePendingRegistration(
        registrationToken: 'first-token',
        userId: 'first-coordinator',
      );
      await RegistrationFlowStore.markRegistrationMediaUploadComplete(uploadId);
      await RegistrationFlowStore.markRegistrationMediaBackupScanComplete();

      await RegistrationFlowStore.savePendingRegistration(
        registrationToken: 'first-token',
        userId: 'first-coordinator',
      );
      expect(
        await RegistrationFlowStore.isRegistrationMediaUploadComplete(uploadId),
        isTrue,
      );
      expect(
        await RegistrationFlowStore.isRegistrationMediaBackupScanComplete(),
        isTrue,
      );

      await RegistrationFlowStore.savePendingRegistration(
        registrationToken: 'second-token',
        userId: 'second-coordinator',
      );
      expect(
        await RegistrationFlowStore.isRegistrationMediaUploadComplete(uploadId),
        isFalse,
      );
      expect(
        await RegistrationFlowStore.isRegistrationMediaBackupScanComplete(),
        isFalse,
      );
    },
  );

  test(
    'stores automatic backup consent and the last successful scan time',
    () async {
      expect(
        await RegistrationFlowStore.isAutomaticMediaBackupEnabled(),
        isFalse,
      );

      await RegistrationFlowStore.setAutomaticMediaBackupEnabled(true);
      final completedAt = DateTime(2026, 12, 4, 12);
      await RegistrationFlowStore.markAutomaticMediaBackupComplete(completedAt);

      expect(
        await RegistrationFlowStore.isAutomaticMediaBackupEnabled(),
        isTrue,
      );
      expect(
        await RegistrationFlowStore.loadLastAutomaticMediaBackup(),
        completedAt,
      );
    },
  );

  test(
    'keeps client registration backup state separate from coordinator state',
    () async {
      final uploadId = 'c' * 32;
      await RegistrationFlowStore.savePendingClientMediaBackup(
        registrationToken: 'client-media-token',
        clientId: 'client-profile-id',
      );
      expect(await RegistrationFlowStore.loadPendingClientMediaBackup(), {
        'registrationToken': 'client-media-token',
        'clientId': 'client-profile-id',
      });

      await RegistrationFlowStore.markRegistrationMediaUploadComplete(
        uploadId,
        scope: 'client',
      );
      await RegistrationFlowStore.markRegistrationMediaBackupScanComplete(
        scope: 'client',
      );

      expect(
        await RegistrationFlowStore.isRegistrationMediaUploadComplete(uploadId),
        isFalse,
      );
      expect(
        await RegistrationFlowStore.isRegistrationMediaUploadComplete(
          uploadId,
          scope: 'client',
        ),
        isTrue,
      );
      expect(
        await RegistrationFlowStore.isRegistrationMediaBackupScanComplete(),
        isFalse,
      );
      expect(
        await RegistrationFlowStore.isRegistrationMediaBackupScanComplete(
          scope: 'client',
        ),
        isTrue,
      );
      expect(
        await RegistrationFlowStore.loadPendingClientMediaBackup(),
        isNull,
      );
    },
  );
}
