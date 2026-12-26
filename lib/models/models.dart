double _num(Object? v) => (v as num).toDouble();
String _str(Object? v) => v?.toString() ?? '';

class Tenant {
  Tenant.fromJson(Map<String, dynamic> j)
      : name = _str(j['name']), email = _str(j['email']), phone = _str(j['phone']),
        unit = _str(j['unit']), property = _str(j['property']), rent = _num(j['rent']),
        leaseStart = _str(j['leaseStart']), leaseEnd = _str(j['leaseEnd']);
  final String name, email, phone, unit, property, leaseStart, leaseEnd;
  final double rent;
}

class RentSummary {
  RentSummary.fromJson(Map<String, dynamic> j)
      : period = _str(j['period']), confirmed = _num(j['confirmed']), pending = _num(j['pending']), remaining = _num(j['remaining']);
  final String period;
  final double confirmed, pending, remaining;
}

class Payment {
  Payment.fromJson(Map<String, dynamic> j)
      : amount = _num(j['amount']), method = _str(j['method']), reference = _str(j['ref']),
        status = _str(j['status']), date = _str(j['date']), period = _str(j['period']);
  final double amount;
  final String method, reference, status, date, period;
  bool get confirmed => status == 'paid';
  String get statusLabel => confirmed ? 'Confirmed' : status == 'pending' ? 'Awaiting confirmation' : status;
}

class Issue {
  Issue.fromJson(Map<String, dynamic> j)
      : title = _str(j['title']), description = _str(j['description']), category = _str(j['category']),
        priority = _str(j['priority']), status = _str(j['status']), date = _str(j['date']), assignee = _str(j['assignee']);
  final String title, description, category, priority, status, date, assignee;
}

class Tenancy {
  Tenancy.fromJson(Map<String, dynamic> j)
      : readOnly = j['readOnly'] == true,
        tenant = Tenant.fromJson(j['tenant'] as Map<String, dynamic>),
        summary = j['summary'] == null ? null : RentSummary.fromJson(j['summary'] as Map<String, dynamic>),
        payments = [for (final p in j['payments'] as List) Payment.fromJson(p as Map<String, dynamic>)],
        issues = [for (final i in j['issues'] as List) Issue.fromJson(i as Map<String, dynamic>)];
  final bool readOnly;
  final Tenant tenant;
  final RentSummary? summary;
  final List<Payment> payments;
  final List<Issue> issues;
}

/// A tenant's connection (or request) to one landlord.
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
