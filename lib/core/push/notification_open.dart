import '../router/route_names/route_names.dart';

bool notificationOpensHistory(String? actionType) {
  return switch (actionType) {
    'bill_payment' || 'package_order' => true,
    _ => false,
  };
}

String notificationOpenRoute(String? actionType) {
  return notificationOpensHistory(actionType)
      ? RouteNames.history
      : RouteNames.inboxList;
}
