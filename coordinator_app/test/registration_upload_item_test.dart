import 'package:flutter_test/flutter_test.dart';
import 'package:paramount_app/app/core/models/registration_upload_item.dart';
import 'package:paramount_app/app/core/services/coordinator_media_upload_service.dart';

void main() {
  test('restores a queued upload and derives its stable task identity', () {
    final item = RegistrationUploadItem.fromJson({
      'uploadId': 'a' * 32,
      'originalName': 'passport.pdf',
      'mimeType': 'application/pdf',
      'size': 1024,
      'registrationToken': 'registration-token',
      'attempt': 2,
    });

    expect(item.stagedFileName, '${'a' * 32}.pdf');
    expect(item.taskId, 'registration-media-${'a' * 32}-2');
    expect(item.copyWith(attempt: 3).registrationToken, 'registration-token');
  });

  test(
    'restores client-scoped media uploads without changing the owner scope',
    () {
      final item = RegistrationUploadItem.fromJson({
        'uploadId': 'b' * 32,
        'originalName': 'client-photo.jpg',
        'mimeType': 'image/jpeg',
        'size': 1024,
        'registrationToken': 'client-media-token',
        'uploadScope': 'client',
      });

      expect(item.uploadScope, 'client');
      expect(item.copyWith(attempt: 1).uploadScope, 'client');
      expect(item.toJson()['uploadScope'], 'client');
    },
  );

  test('rejects invalid IDs and unsupported file types', () {
    expect(
      () => RegistrationUploadItem.fromJson({
        'uploadId': '../unsafe',
        'originalName': 'photo.png',
        'mimeType': 'image/png',
        'size': 12,
      }),
      throwsFormatException,
    );
    expect(
      () => RegistrationUploadItem(
        uploadId: 'a' * 32,
        originalName: 'photo.heic',
        mimeType: 'image/heic',
        size: 12,
      ).extension,
      throwsStateError,
    );
  });

  test('does not retry permanent HTTP or Cloudinary access errors', () {
    expect(
      CoordinatorMediaUploadService.shouldRetryFailure(
        502,
        '{"success":false,"code":"STORAGE_ACCESS_DENIED"}',
      ),
      isFalse,
    );
    expect(
      CoordinatorMediaUploadService.shouldRetryFailure(403, null),
      isFalse,
    );
    expect(CoordinatorMediaUploadService.shouldRetryFailure(502, null), isTrue);
    expect(
      CoordinatorMediaUploadService.shouldRetryFailure(null, null),
      isTrue,
    );
  });
}
