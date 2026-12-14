class ApiConstants {
  const ApiConstants._();

  /// Same `--dart-define-from-file=env/local.json` pattern as the buyer app.
  /// A physical Android device can't reach this PC's `localhost` directly —
  /// `adb reverse tcp:3000 tcp:3000` over USB is what makes `localhost:3000`
  /// on the phone actually hit this machine. Switch to the PC's LAN IP if
  /// running over Wi-Fi instead of USB.
  static String get baseUrl {
    const String envUrl = String.fromEnvironment('API_BASE_URL');
    return envUrl.isNotEmpty ? envUrl : 'http://localhost:3000/api';
  }

  // ---- auth (same phone-OTP flow every buyer uses — there is no separate
  // admin login) ----
  static const String otpRequest = '/auth/otp/request';
  static const String otpVerify = '/auth/otp/verify';
  static const String refresh = '/auth/refresh';

  // ---- admin catalog ----
  static const String adminCategories = '/admin/categories';
  static const String adminBrands = '/admin/brands';
  static const String adminProducts = '/admin/products';
  static String adminProduct(String id) => '/admin/products/$id';
  static String adminProductVariants(String productId) => '/admin/products/$productId/variants';
  static String adminProductMedia(String productId) => '/admin/products/$productId/media';
  static const String adminVariants = '/admin/variants';
  static String adminVariant(String id) => '/admin/variants/$id';
  static const String adminSizeEnquiries = '/admin/size-enquiries';
  static String adminSizeEnquiry(String id) => '/admin/size-enquiries/$id';

  // ---- admin orders ----
  static const String adminOrders = '/admin/orders';
  static String adminOrder(String id) => '/admin/orders/$id';
  static String adminOrderConfirm(String id) => '/admin/orders/$id/confirm';
  static String adminOrderShip(String id) => '/admin/orders/$id/ship';
  static String adminOrderCancel(String id) => '/admin/orders/$id/cancel';
  static String adminOrderDeliver(String id) => '/admin/orders/$id/deliver';

  // ---- returns ----
  static const String adminReturns = '/admin/returns';
  static String adminReturn(String id) => '/admin/returns/$id';
}
