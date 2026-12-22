import 'package:flutter_test/flutter_test.dart';
import 'package:paramount_app/app/data/models/company_credential_model.dart';
import 'package:paramount_app/app/data/models/client_company_credential_model.dart';
import 'package:paramount_app/app/data/models/coordinator_document_model.dart';
import 'package:paramount_app/app/data/models/shared_document_model.dart';
import 'package:paramount_app/app/data/models/share_request_model.dart';
import 'package:paramount_app/app/modules/client_app/client_home/models/client_dashboard_data.dart';
import 'package:paramount_app/app/modules/client_app/proposal_details/models/client_proposal_data.dart';

void main() {
  test('company credentials map shareability and file availability', () {
    final credential = CompanyCredentialModel.fromJson({
      'key': 'gst',
      'label': 'DEMO Company GST',
      'value': 'DE**',
      'coordinatorCanRequest': true,
      'hasFile': true,
    });

    expect(credential.label, 'DEMO Company GST');
    expect(credential.value, 'DE**');
    expect(credential.coordinatorCanRequest, isTrue);
    expect(credential.hasFile, isTrue);
  });

  test('share requests show item names, client, and decision status', () {
    final request = ShareRequestModel.fromJson({
      'items': ['gst', 'pan'],
      'client': {'name': 'Anuj Kumar'},
      'status': 'approved',
    });

    expect(request.document, 'GST, PAN');
    expect(request.client, 'Anuj Kumar');
    expect(request.status, 'Approved');
  });

  test('only available shared documents are approved and actionable', () {
    final pending = SharedDocumentModel.fromJson({
      'key': 'gst',
      'label': 'DEMO Company GST',
      'status': 'awaiting_admin',
      'fileAvailable': false,
    });
    final approved = SharedDocumentModel.fromJson({
      'key': 'pan',
      'label': 'DEMO Company PAN',
      'status': 'available',
      'fileAvailable': true,
      'fileName': 'demo.pdf',
      'mimeType': 'application/pdf',
    });

    expect(pending.isApproved, isFalse);
    expect(pending.fileAvailable, isFalse);
    expect(approved.isApproved, isTrue);
    expect(approved.fileAvailable, isTrue);
    expect(approved.fileName, 'demo.pdf');
    expect(approved.mimeType, 'application/pdf');
  });

  test(
    'independent client responses support direct account and request states',
    () {
      final dashboard = ClientDashboardData.fromJson({
        'client': {'name': 'Northwind Traders'},
        'coordinator': null,
        'proposal': {'proposalStatus': 'under_review'},
        'timeline': [
          {'key': 'registered', 'state': 'done'},
        ],
      });
      final proposal = ClientProposalData.fromJson({
        'client': 'Northwind Traders',
        'addedBy': null,
        'call': {'status': 'pending'},
      });
      final credential = ClientCompanyCredentialModel.fromJson({
        'key': 'gst',
        'label': 'Company GST',
        'status': 'rejected',
      });

      expect(dashboard.hasCoordinator, isFalse);
      expect(dashboard.coordinatorName, 'Independent account');
      expect(proposal.coordinatorName, 'Independent registration');
      expect(credential.canRequest, isTrue);
      expect(
        ClientCompanyCredentialModel.fromJson({
          'key': 'pan',
          'label': 'Company PAN',
          'status': 'pending',
        }).canRequest,
        isFalse,
      );
    },
  );

  test('coordinator documents display labels and preserve review state', () {
    final rejected = CoordinatorDocumentModel.fromJson({
      'type': 'educational_certificate',
      'status': 'rejected',
      'fileName': 'certificate.pdf',
      'reviewNote': 'Upload a clearer copy',
    });
    final verified = CoordinatorDocumentModel.fromJson({
      'type': 'signed_agreement',
      'status': 'verified',
    });

    expect(rejected.label, 'Educational Certificate');
    expect(rejected.displayStatus, 'Rejected');
    expect(rejected.fileName, 'certificate.pdf');
    expect(rejected.reviewNote, 'Upload a clearer copy');
    expect(rejected.canUpload, isTrue);
    expect(verified.displayStatus, 'Verified');
    expect(verified.canUpload, isFalse);
  });
}
