import 'package:cloud_firestore/cloud_firestore.dart';

enum SubscriptionRole { vendor, planner }

class SubscriptionPlan {
  const SubscriptionPlan({
    required this.name,
    required this.price,
    required this.requestCount,
  });

  final String name;
  final int price;
  final int requestCount;
}

class SubscriptionStatus {
  const SubscriptionStatus({
    required this.role,
    required this.totalRequestsAllowed,
    required this.requestsUsed,
    required this.leadsRemaining,
    required this.isActive,
    required this.planName,
    required this.subscriptionId,
    required this.amountPaid,
    required this.fromWebsite,
    this.startDate,
    this.endDate,
  });

  final String role;
  final int totalRequestsAllowed;
  final int requestsUsed;
  final int leadsRemaining;
  final bool isActive;
  final String planName;
  final String subscriptionId;
  final double amountPaid;
  final bool fromWebsite;
  final DateTime? startDate;
  final DateTime? endDate;

  bool get isLimitReached => requestsUsed >= totalRequestsAllowed;
  bool get isExpired {
    final expiry = endDate;
    if (expiry == null) return false;
    return DateTime.now().isAfter(expiry);
  }

  bool get needsRenewal => !isActive || isLimitReached || isExpired;

  factory SubscriptionStatus.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? <String, dynamic>{};

    final totalAllowed = (data['totalRequestsAllowed'] as num?)?.toInt() ?? 3;
    final requestsUsed = (data['requestsUsed'] as num?)?.toInt() ?? 0;
    final remaining = (totalAllowed - requestsUsed).clamp(0, totalAllowed);

    return SubscriptionStatus(
      role: (data['role'] as String?) ?? 'Vendor',
      totalRequestsAllowed: totalAllowed,
      requestsUsed: requestsUsed,
      leadsRemaining: remaining,
      isActive: (data['isActive'] as bool?) ?? true,
      planName: (data['planName'] as String?) ?? 'FREE',
      subscriptionId: doc.id,
      amountPaid: (data['amountPaid'] as num?)?.toDouble() ?? 0,
      fromWebsite: false,
      startDate: (data['startDate'] as Timestamp?)?.toDate(),
      endDate: (data['endDate'] as Timestamp?)?.toDate(),
    );
  }

  factory SubscriptionStatus.fromWebsiteDoc(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data() ?? <String, dynamic>{};
    final planData = data['plan'] is Map<String, dynamic>
        ? data['plan'] as Map<String, dynamic>
        : <String, dynamic>{};

    final leadsFromPlan = (planData['leads'] as num?)?.toInt() ?? 0;
    final leadsUsed = (data['leads_used'] as num?)?.toInt() ?? 0;
    final leadsRemainingRaw = (data['leads_remaining'] as num?)?.toInt();
    final leadsRemaining = leadsRemainingRaw ??
        (leadsFromPlan > 0 ? (leadsFromPlan - leadsUsed).clamp(0, leadsFromPlan) : 0);
    final totalAllowed = leadsFromPlan > 0 ? leadsFromPlan : leadsUsed + leadsRemaining;

    final isActive = (data['is_active'] as bool?) ?? true;
    final planName = (planData['name'] as String?)?.trim().isNotEmpty == true
        ? (planData['name'] as String).trim()
        : 'Plan';

    return SubscriptionStatus(
      role: _normalizeRoleLabel(
        ((planData['user_type'] as String?) ?? (data['role'] as String?) ?? 'vendor')
            .trim(),
      ),
      totalRequestsAllowed: totalAllowed,
      requestsUsed: leadsUsed,
      leadsRemaining: leadsRemaining,
      isActive: isActive,
      planName: planName,
      subscriptionId: (data['id'] as String?)?.trim().isNotEmpty == true
          ? (data['id'] as String).trim()
          : doc.id,
      amountPaid: (data['amount_paid'] as num?)?.toDouble() ??
          (data['amount'] as num?)?.toDouble() ??
          (planData['price'] as num?)?.toDouble() ??
          0,
      fromWebsite: true,
      startDate: _asDateTime(data['created_at']),
      endDate: _asDateTime(data['end_date']),
    );
  }
}

DateTime? _asDateTime(dynamic value) {
  if (value == null) return null;
  if (value is Timestamp) return value.toDate();
  if (value is DateTime) return value;
  if (value is String) return DateTime.tryParse(value);
  return null;
}

String _normalizeRoleLabel(String raw) {
  final normalized = raw.trim().toLowerCase();
  if (normalized == 'planner' ||
      normalized == 'eventplanner' ||
      normalized == 'event planner') {
    return 'EventPlanner';
  }
  return 'Vendor';
}

const List<SubscriptionPlan> vendorPlans = <SubscriptionPlan>[
  SubscriptionPlan(name: 'Vendor ₹49', price: 49, requestCount: 5),
  SubscriptionPlan(name: 'Vendor ₹99', price: 99, requestCount: 12),
  SubscriptionPlan(name: 'Vendor ₹149', price: 149, requestCount: 20),
];

const List<SubscriptionPlan> plannerPlans = <SubscriptionPlan>[
  SubscriptionPlan(name: 'Planner ₹99', price: 99, requestCount: 5),
  SubscriptionPlan(name: 'Planner ₹199', price: 199, requestCount: 12),
  SubscriptionPlan(name: 'Planner ₹299', price: 299, requestCount: 25),
];

String roleLabel(SubscriptionRole role) {
  return role == SubscriptionRole.vendor ? 'Vendor' : 'EventPlanner';
}
