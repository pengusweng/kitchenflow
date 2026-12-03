/// User roles matching the backend Prisma UserRole enum.
enum UserRole {
  superadmin('SUPERADMIN'),
  recipeManager('RECIPE_MANAGER'),
  supervisor('SUPERVISOR'),
  kitchenHead('KITCHEN_HEAD'),
  inventoryStaff('INVENTORY_STAFF'),
  kitchenStaff('KITCHEN_STAFF'),
  cashierStaff('CASHIER_STAFF');

  const UserRole(this.apiValue);
  final String apiValue;

  /// Parses a role string from the API (case-insensitive, trimmed).
  static UserRole? fromApiValue(String? value) {
    if (value == null) return null;
    final normalized = value.trim().toUpperCase();
    for (final role in UserRole.values) {
      if (role.apiValue == normalized) return role;
    }
    return null;
  }

  /// User-friendly display label (e.g. 'Cashier Staff', 'Supervisor').
  String get displayName => switch (this) {
    UserRole.superadmin => 'Superadmin',
    UserRole.recipeManager => 'Recipe Manager',
    UserRole.supervisor => 'Supervisor',
    UserRole.kitchenHead => 'Kitchen Head',
    UserRole.inventoryStaff => 'Inventory Staff',
    UserRole.kitchenStaff => 'Kitchen Staff',
    UserRole.cashierStaff => 'Cashier Staff',
  };

  /// Whether this role is an authorized kitchen workspace role.
  bool get isKitchen =>
      this == UserRole.kitchenHead ||
      this == UserRole.kitchenStaff ||
      this == UserRole.supervisor;

  /// Whether this role is authorized to pass QC checks on the kitchen board.
  bool get canPassQc =>
      this == UserRole.superadmin ||
      this == UserRole.supervisor ||
      this == UserRole.kitchenHead;

  /// Whether this role may switch between the POS (menu/orders) workspace and
  /// the kitchen display (KDS) workspace.
  bool get canSwitchWorkspace =>
      this == UserRole.superadmin || this == UserRole.supervisor;

  /// Whether this role is allowed to sign in and use the POS mobile app.
  /// Recipe managers work exclusively on the web dashboard and have no POS permissions.
  bool get canAccessApp => this != UserRole.recipeManager;

  /// Whether this role is allowed to open the kitchen board page.
  bool get canAccessKitchenBoard =>
      canAccessApp && (isKitchen || this == UserRole.superadmin);

  /// Whether this role is allowed to open the availability screen.
  /// Cashier staff and roles without POS app access cannot access availability management.
  bool get canAccessAvailability =>
      canAccessApp && this != UserRole.cashierStaff;

  /// Whether this role is allowed to open POS pages (menu, orders, etc.).
  bool get canAccessPos =>
      canAccessApp && (!isKitchen || this == UserRole.supervisor);

  /// Whether this role is authorized to cancel tickets.
  /// Only supervisors and superadmins may cancel. KITCHEN_HEAD and KITCHEN_STAFF cannot.
  bool get canCancelTicket =>
      this == UserRole.superadmin || this == UserRole.supervisor;

  /// Whether this role is authorized to cancel orders.
  /// Only supervisors and superadmins may cancel; cashiers receive a 403.
  bool get canCancelOrder =>
      this == UserRole.superadmin || this == UserRole.supervisor;

  /// Whether this role is authorized to void unpaid non-platform orders.
  /// Matches `OrderFlowController` roles: CASHIER_STAFF, SUPERVISOR, SUPERADMIN.
  bool get canVoidOrder =>
      this == UserRole.superadmin ||
      this == UserRole.supervisor ||
      this == UserRole.cashierStaff;

  /// Whether this role is authorized to refund a paid order's payment.
  /// Only supervisors and superadmins may refund; cashiers receive a 403.
  bool get canRefundOrder =>
      this == UserRole.superadmin || this == UserRole.supervisor;

  /// Whether this role operates in read-only mode on the kitchen board,
  /// with the exception of quality control (QC) checks and handover.
  ///
  /// Matches backend `KitchenFulfillmentController` and `KitchenTicketController`,
  /// where SUPERVISOR, KITCHEN_HEAD, KITCHEN_STAFF, and SUPERADMIN can all
  /// perform ticket preparation, QC (except KITCHEN_STAFF), and handover.
  bool get isKitchenReadOnlyExceptQc => false;

  /// Whether this role is authorized to hand over tickets on the kitchen board.
  bool get canHandover =>
      this == UserRole.superadmin ||
      this == UserRole.supervisor ||
      this == UserRole.kitchenHead ||
      this == UserRole.kitchenStaff;

  /// Whether this role can change or advance ticket status on the kitchen board.
  ///
  /// Matches backend `KitchenFulfillmentController`:
  /// - SUPERADMIN, SUPERVISOR, KITCHEN_HEAD: all lanes (prep, QC, handover).
  /// - KITCHEN_STAFF: prep and handover lanes, but cannot perform QC checks.
  bool canChangeTicketStatus({
    required bool isQcCheck,
    bool isHandover = false,
  }) {
    if (isQcCheck) {
      return canPassQc;
    }
    return true;
  }
}
