import 'package:get/get.dart';
import '../modules/role_select/bindings/role_select_binding.dart';
import '../modules/role_select/views/role_select_view.dart';
import '../modules/auth/login/bindings/login_binding.dart';
import '../modules/auth/login/views/login_view.dart';
import '../modules/auth/password_reset/bindings/password_reset_binding.dart';
import '../modules/auth/password_reset/views/password_reset_view.dart';
import '../modules/auth/registration/bindings/registration_binding.dart';
import '../modules/auth/registration/views/registration_view.dart';
import '../modules/auth/referral_verify/bindings/referral_verify_binding.dart';
import '../modules/auth/referral_verify/views/referral_verify_view.dart';
import '../modules/coordinator_dashboard/bindings/coordinator_dashboard_binding.dart';
import '../modules/coordinator_dashboard/views/coordinator_dashboard_view.dart';
import '../modules/coordinator_dashboard/views/coordinator_profile_edit_view.dart';
import '../data/models/coordinator_model.dart';
import '../modules/coordinator_clients/bindings/coordinator_clients_binding.dart';
import '../modules/coordinator_clients/views/coordinator_clients_view.dart';
import '../modules/coordinator_clients/views/client_details_view.dart';
import '../modules/coordinator_home/id_card/bindings/id_card_binding.dart';
import '../modules/coordinator_home/id_card/views/id_card_page_view.dart';
import '../modules/client_form/bindings/client_form_binding.dart';
import '../modules/client_form/views/client_form_view.dart';
import '../modules/coordinator_home/bindings/coordinator_home_binding.dart';
import '../modules/coordinator_home/views/coordinator_home_view.dart';
import '../modules/client_app/client_login/bindings/client_login_binding.dart';
import '../modules/client_app/client_login/views/client_login_view.dart';
import '../modules/client_app/client_registration/bindings/client_registration_binding.dart';
import '../modules/client_app/client_registration/views/client_registration_view.dart';
import '../modules/client_app/client_home/bindings/client_home_binding.dart';
import '../modules/client_app/client_home/views/client_home_view.dart';
import '../modules/client_app/client_profile/bindings/client_profile_binding.dart';
import '../modules/client_app/client_profile/views/client_profile_view.dart';
import '../modules/client_app/client_profile/views/client_profile_edit_view.dart';
import '../modules/client_app/client_referral/bindings/client_referral_binding.dart';
import '../modules/client_app/client_referral/views/client_referral_view.dart';
import '../modules/client_app/proposal_details/bindings/proposal_details_binding.dart';
import '../modules/client_app/proposal_details/views/proposal_details_view.dart';
import '../modules/client_app/shared_documents/bindings/shared_documents_binding.dart';
import '../modules/client_app/shared_documents/views/shared_documents_view.dart';
import 'app_routes.dart';

class AppPages {
  static final pages = <GetPage>[
    GetPage(
      name: AppRoutes.roleSelect,
      page: () => const RoleSelectView(),
      binding: RoleSelectBinding(),
    ),
    GetPage(
      name: AppRoutes.login,
      page: () => const LoginView(),
      binding: LoginBinding(),
    ),
    GetPage(
      name: AppRoutes.passwordReset,
      page: () => const PasswordResetView(),
      binding: PasswordResetBinding(),
    ),
    GetPage(
      name: AppRoutes.registration,
      page: () => const RegistrationView(),
      binding: RegistrationBinding(),
    ),
    GetPage(
      name: AppRoutes.referralVerify,
      page: () => const ReferralVerifyView(),
      binding: ReferralVerifyBinding(),
    ),
    GetPage(
      name: AppRoutes.coordinatorDashboard,
      page: () => const CoordinatorDashboardView(),
      binding: CoordinatorDashboardBinding(),
    ),
    GetPage(
      name: AppRoutes.coordinatorProfileEdit,
      page: () => CoordinatorProfileEditView(
        coordinator: Get.arguments as CoordinatorModel,
      ),
    ),
    GetPage(
      name: AppRoutes.coordinatorClients,
      page: () => const CoordinatorClientsView(),
      binding: CoordinatorClientsBinding(),
    ),
    GetPage(
      name: AppRoutes.coordinatorIdCard,
      page: () => const IdCardPageView(),
      binding: IdCardBinding(),
    ),
    GetPage(
      name: AppRoutes.clientForm,
      page: () => const ClientFormView(),
      binding: ClientFormBinding(),
    ),
    GetPage(
      name: AppRoutes.clientDetails,
      page: () => const ClientDetailsView(),
    ),
    GetPage(
      name: AppRoutes.coordinatorHome,
      page: () => const CoordinatorHomeView(),
      binding: CoordinatorHomeBinding(),
    ),
    GetPage(
      name: AppRoutes.clientLogin,
      page: () => const ClientLoginView(),
      binding: ClientLoginBinding(),
    ),
    GetPage(
      name: AppRoutes.clientRegistration,
      page: () => const ClientRegistrationView(),
      binding: ClientRegistrationBinding(),
    ),
    GetPage(
      name: AppRoutes.clientHome,
      page: () => const ClientHomeView(),
      binding: ClientHomeBinding(),
    ),
    GetPage(
      name: AppRoutes.clientProfile,
      page: () => const ClientProfileView(),
      binding: ClientProfileBinding(),
    ),
    GetPage(
      name: AppRoutes.clientProfileEdit,
      page: () => const ClientProfileEditView(),
    ),
    GetPage(
      name: AppRoutes.clientReferralVerify,
      page: () => const ClientReferralView(),
      binding: ClientReferralBinding(),
    ),
    GetPage(
      name: AppRoutes.proposalDetails,
      page: () => const ProposalDetailsView(),
      binding: ProposalDetailsBinding(),
    ),
    GetPage(
      name: AppRoutes.sharedDocuments,
      page: () => const SharedDocumentsView(),
      binding: SharedDocumentsBinding(),
    ),
  ];
}
