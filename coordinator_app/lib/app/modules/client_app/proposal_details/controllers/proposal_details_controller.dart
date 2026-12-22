import 'package:get/get.dart';
import '../../../../core/network/api_exception.dart';
import '../../../../core/network/api_helper.dart';
import '../../../../core/utils/helpers.dart';
import '../models/client_proposal_data.dart';

class ProposalDetailsController extends GetxController {
  final proposal = Rxn<ClientProposalData>();
  final isLoading = false.obs;
  final isRequestingCallSlot = false.obs;
  final errorMessage = ''.obs;

  @override
  void onInit() {
    super.onInit();
    loadProposal();
  }

  Future<void> loadProposal() async {
    if (isLoading.value) return;
    isLoading.value = true;
    errorMessage.value = '';
    try {
      final response = await ApiHelper.get('client/proposal');
      proposal.value = ClientProposalData.fromJson(response);
    } on ApiException catch (error) {
      errorMessage.value = error.message;
    } on FormatException {
      errorMessage.value = 'The server returned invalid proposal data';
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> requestCallSlot() async {
    final currentProposal = proposal.value;
    if (currentProposal == null ||
        currentProposal.callSlotRequestedAt != null ||
        isRequestingCallSlot.value) {
      return;
    }

    isRequestingCallSlot.value = true;
    try {
      final response = await ApiHelper.post(
        'client/call-slot-request',
        body: const {},
        retryOnUnauthorized: true,
      );
      final requestedAt = response['requestedAt'];
      if (requestedAt is! String) {
        throw const ApiException(
          'The server did not return the call request time',
        );
      }
      final date = DateTime.tryParse(requestedAt);
      if (date == null) {
        throw const ApiException(
          'The server returned an invalid call request time',
        );
      }
      proposal.value = currentProposal.withCallSlotRequestedAt(date);
      AppFeedback.success('Call slot request sent');
    } on ApiException catch (error) {
      AppFeedback.error(error.message);
    } finally {
      isRequestingCallSlot.value = false;
    }
  }
}
