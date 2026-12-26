double _num(Object? v) => v is num ? v.toDouble() : 0;
String _str(Object? v) => v?.toString() ?? '';
int? _intOrNull(Object? v) => v is num ? v.toInt() : null;

class Tenant {
  Tenant.fromJson(Map<String, dynamic> j)
      : name = _str(j['name']), email = _str(j['email']), phone = _str(j['phone']),
        unit = _str(j['unit']), property = _str(j['property']), rent = _num(j['rent']),
        leaseStart = _str(j['leaseStart']), leaseEnd = _str(j['leaseEnd']);
  final String name, email, phone, unit, property, leaseStart, leaseEnd;
  final double rent;
}

class Arrear {
  Arrear.fromJson(Map<String, dynamic> j)
      : period = _str(j['period']), amount = _num(j['amount']),
        dueDate = _str(j['dueDate']), lateFee = _num(j['lateFee']);
  final String period, dueDate;
  final double amount, lateFee;
}

class RentSummary {
  RentSummary.fromJson(Map<String, dynamic> j)
      : period = _str(j['period']), confirmed = _num(j['confirmed']),
        pending = _num(j['pending']), remaining = _num(j['remaining']),
        arrears = [for (final a in (j['arrears'] as List? ?? const [])) Arrear.fromJson(a as Map<String, dynamic>)],
        arrearsTotal = _num(j['arrearsTotal']), lateFeesTotal = _num(j['lateFeesTotal']),
        rentDueDay = _intOrNull(j['rentDueDay']), graceDays = _intOrNull(j['graceDays']);
  final String period;
  final double confirmed, pending, remaining, arrearsTotal, lateFeesTotal;
  final int? rentDueDay, graceDays;
  final List<Arrear> arrears;
}

class Payment {
  Payment.fromJson(Map<String, dynamic> j)
      : id = _str(j['id']), amount = _num(j['amount']), method = _str(j['method']),
        reference = _str(j['ref']), status = _str(j['status']), date = _str(j['date']),
        period = _str(j['period']), rejectionReason = _str(j['rejection_reason']),
        proofUrl = _str(j['proofUrl']);
  final String id, method, reference, status, date, period, rejectionReason, proofUrl;
  final double amount;
  bool get confirmed => status == 'paid';
  String get statusLabel => confirmed ? 'Confirmed' : status == 'pending' ? 'Awaiting confirmation' : status == 'rejected' ? 'Rejected' : status;
}

class Issue {
  Issue.fromJson(Map<String, dynamic> j)
      : id = _str(j['id']), title = _str(j['title']), description = _str(j['description']),
        category = _str(j['category']), priority = _str(j['priority']), status = _str(j['status']),
        date = _str(j['date']), assignee = _str(j['assignee']), photoUrl = _str(j['photoUrl']);
  final String id, title, description, category, priority, status, date, assignee, photoUrl;
}

class TenantDocument {
  TenantDocument.fromJson(Map<String, dynamic> j)
      : id = _str(j['id']), title = _str(j['title']), type = _str(j['type']),
        createdAt = _str(j['createdAt']), url = _str(j['url']);
  final String id, title, type, createdAt, url;
}

class TenantNotification {
  TenantNotification.fromJson(Map<String, dynamic> j)
      : id = _str(j['id']), type = _str(j['type']), title = _str(j['title']),
        message = _str(j['message']), readAt = _str(j['read_at']),
        createdAt = _str(j['created_at']);
  final String id, type, title, message, readAt, createdAt;
  bool get isRead => readAt.isNotEmpty;
}

class Tenancy {
  Tenancy.fromJson(Map<String, dynamic> j)
      : readOnly = j['readOnly'] == true,
        tenant = Tenant.fromJson(j['tenant'] as Map<String, dynamic>),
        summary = j['summary'] == null ? null : RentSummary.fromJson(j['summary'] as Map<String, dynamic>),
        payments = [for (final p in j['payments'] as List) Payment.fromJson(p as Map<String, dynamic>)],
        issues = [for (final i in j['issues'] as List) Issue.fromJson(i as Map<String, dynamic>)],
        documents = [for (final d in (j['documents'] as List? ?? const [])) TenantDocument.fromJson(d as Map<String, dynamic>)];
  final bool readOnly;
  final Tenant tenant;
  final RentSummary? summary;
  final List<Payment> payments;
  final List<Issue> issues;
  final List<TenantDocument> documents;
}

class Connection {
  Connection.fromJson(Map<String, dynamic> j)
      : id = _str(j['id']), status = _str(j['status']), landlord = _str(j['landlord']),
        unit = _str(j['unit']), property = _str(j['property']);
  final String id, status, landlord, unit, property;
  bool get viewable => status == 'approved' || status == 'ended';
  String get title => unit.isEmpty ? landlord : '$unit · $property';
  String get statusLabel => switch (status) {
        'pending' => 'Waiting for landlord approval',
        'approved' => 'Connected',
        'rejected' => 'Not approved',
        'ended' => 'Past tenancy (read only)',
        _ => status,
      };
}

class Profile {
  Profile.fromJson(Map<String, dynamic> j)
      : name = _str((j['account'] as Map)['name']),
        email = _str((j['account'] as Map)['email']),
        phone = _str((j['account'] as Map)['phone']),
        links = [for (final l in j['links'] as List) Connection.fromJson(l as Map<String, dynamic>)];
  final String name, email, phone;
  final List<Connection> links;
}
