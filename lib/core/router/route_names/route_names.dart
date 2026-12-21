class RouteNames {
  RouteNames._();

  static const splash = 'splash';
  static const onboarding = 'onboarding';
  static const login = 'login';
  static const loginQa = 'loginQa';
  static const terms = 'terms';
  static const privacy = 'privacy';
  static const otpVerification = 'otpVerification';
  static const otpSuccess = 'otpSuccess';
  static const setUsernamePassword = 'setUsernamePassword';
  static const passwordLogin = 'passwordLogin';
  static const skipTimerImage = 'skipTimerImage';
  static const advertisement = 'advertisement';

  static const home = 'home';
  static const bindBroadband = 'bindBroadband';
  static const topUp = 'topUp';
  static const topUpSuccess = 'topUpSuccess';
  static const history = 'history';
  static const activityDetail = 'activityDetail';
  static const servicePlaceholder = 'servicePlaceholder';
  static const packageList = 'packageList';
  static const packageDetail = 'packageDetail';
  static const subscriptionDetail = 'subscriptionDetail';
  static const packageBuySuccess = 'packageBuySuccess';
  static const packageBuyFailure = 'packageBuyFailure';
  static const packageBuyProcessing = 'packageBuyProcessing';
  static const packageBuyReview = 'packageBuyReview';
  static const payBillSuccess = 'payBillSuccess';
  static const payBillFailure = 'payBillFailure';
  static const payBillProcessing = 'payBillProcessing';
  static const payBillReview = 'payBillReview';
  static const walletLedgerDetail = 'walletLedgerDetail';
  static const inboxList = 'inboxList';
  static const inboxDetail = 'inboxDetail';
  static const supportConversations = 'supportConversations';
  static const supportNewChat = 'supportNewChat';
  static const supportChat = 'supportChat';

  static const profile = 'profile';
  static const accountSettings = 'accountSettings';
  static const editProfile = 'editProfile';
  static const deactivateAccount = 'deactivateAccount';
  static const deleteAccount = 'deleteAccount';
  static const accountActionOtp = 'accountActionOtp';
  static const changePassword = 'changePassword';
  static const verifyChangePasswordOtp = 'verifyChangePasswordOtp';
  static const notificationPreferences = 'notificationPreferences';
  static const aboutApp = 'aboutApp';

  static const forceUpdate = 'forceUpdate';
  static const notFound = 'notFound';
}

class RoutePaths {
  RoutePaths._();

  static const splash = '/splash';
  static const onboarding = '/onboarding';
  static const login = '/login';
  static const loginQa = '/login/qa';
  static const terms = '/terms';
  static const privacy = '/privacy';
  static const otpVerification = '/otp-verification';
  static const otpSuccess = '/otp-success';
  static const setUsernamePassword = '/set-username-password';
  static const passwordLogin = '/password-login';
  static const skipTimerImage = '/launch/skip-timer';
  static const advertisement = '/launch/advertisement';

  static const home = '/home';
  static const bindBroadband = '/bind-broadband';
  static const topUp = '/top-up';
  static const topUpSuccess = '/top-up/success';
  static const history = '/history';
  static const activityDetail = '/activity-detail';
  static const servicePlaceholder = '/service/:id';
  static const packageList = '/package';
  static const packageDetail = '/package-detail/:id';
  static const subscriptionDetail = '/subscription';
  static const packageBuySuccess = '/package/buy/success';
  static const packageBuyFailure = '/package/buy/failure';
  static const packageBuyProcessing = '/package/buy/processing';
  static const packageBuyReview = '/package/buy/review';
  static const payBillSuccess = '/pay-bill/success';
  static const payBillFailure = '/pay-bill/failure';
  static const payBillProcessing = '/pay-bill/processing';
  static const payBillReview = '/pay-bill/review';
  static const walletLedgerDetail = '/history/wallet-ledger';
  static const inboxList = '/inbox';
  static const inboxDetail = '/inbox/:id';
  static const supportConversations = '/support';
  static const supportNewChat = '/support/chat';
  static const supportChat = '/support/chat/:conversationId';

  static const profile = '/profile';
  static const accountSettings = '/profile/account-settings';
  static const editProfile = '/profile/edit';
  static const deactivateAccount = '/profile/deactivate-account';
  static const deleteAccount = '/profile/delete-account';
  static const accountActionOtp = '/profile/account-action-otp';
  static const changePassword = '/profile/change-password';
  static const verifyChangePasswordOtp = '/profile/change-password/verify-otp';
  static const notificationPreferences = '/profile/notifications';
  static const aboutApp = '/profile/about';

  static const forceUpdate = '/error/force-update';
  static const notFound = '/404';
}
