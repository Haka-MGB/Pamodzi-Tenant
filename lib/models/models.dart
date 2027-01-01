double _num(Object? v) => v is num ? v.toDouble() : 0;
String _str(Object? v) => v?.toString() ?? '';
int? _intOrNull(Object? v) => v is num ? v.toInt() : null;

class Tenant {
  Tenant.fromJson(Map<String, dynamic> j)
      : name = _str(j['name']),
        email = _str(j['email']),
        phone = _str(j['phone']),
        unit = _str(j['unit']),
        property = _str(j['property']),
        rent = _num(j['rent']),
        leaseStart = _str(j['leaseStart']),
        leaseEnd = _str(j['leaseEnd']);
  final String name, email, phone, unit, property, leaseStart, leaseEnd;
  final double rent;
}

/// The lease state on [today], worked out from its end date (YYYY-MM-DD).
/// Returns null when no usable end date is recorded.
({String label, bool expired, bool endsSoon})? leaseState(
    String leaseEnd, DateTime today) {
  final end = DateTime.tryParse(leaseEnd);
  if (end == null) return null;
  final days = DateTime.utc(end.year, end.month, end.day)
      .difference(DateTime.utc(today.year, today.month, today.day))
      .inDays;
  final date = leaseEnd.split('T').first;
  if (days < 0) {
    return (label: 'Expired on $date', expired: true, endsSoon: false);
  }
  if (days <= 60) {
    return (label: 'Ends soon · $date', expired: false, endsSoon: true);
  }
  return (label: 'Active · ends $date', expired: false, endsSoon: false);
}

class Arrear {
  Arrear.fromJson(Map<String, dynamic> j)
      : period = _str(j['period']),
        amount = _num(j['amount']),
        dueDate = _str(j['dueDate']),
        lateFee = _num(j['lateFee']);
  final String period, dueDate;
  final double amount, lateFee;
}

class RentSummary {
  RentSummary.fromJson(Map<String, dynamic> j)
      : period = _str(j['period']),
        confirmed = _num(j['confirmed']),
        pending = _num(j['pending']),
        remaining = _num(j['remaining']),
        // availableToSubmit is the amount the tenant can still submit right now:
        // server sends it when pending > 0, otherwise falls back to remaining.
        availableToSubmit = j['availableToSubmit'] != null
            ? _num(j['availableToSubmit'])
            : _num(j['remaining']),
        arrears = [
          for (final a in (j['arrears'] as List? ?? const []))
            Arrear.fromJson(a as Map<String, dynamic>),
        ],
        arrearsTotal = _num(j['arrearsTotal']),
        lateFeesTotal = _num(j['lateFeesTotal']),
        rentDueDay = _intOrNull(j['rentDueDay']),
        graceDays = _intOrNull(j['graceDays']);
  final String period;
  final double confirmed,
      pending,
      remaining,
      availableToSubmit,
      arrearsTotal,
      lateFeesTotal;
  final int? rentDueDay, graceDays;
  final List<Arrear> arrears;

  /// True when pending submissions already cover the full balance.
  bool get fullyPendingOrPaid => availableToSubmit <= 0;
}

class Payment {
  Payment.fromJson(Map<String, dynamic> j)
      : id = _str(j['id']),
        amount = _num(j['amount']),
        method = _str(j['method']),
        reference = _str(j['ref']),
        status = _str(j['status']),
        date = _str(j['date']),
        period = _str(j['period']),
        rejectionReason = _str(j['rejectionReason'] ?? j['rejection_reason']),
        proofUrl = _str(j['proofUrl']);
  final String id,
      method,
      reference,
      status,
      date,
      period,
      rejectionReason,
      proofUrl;
  final double amount;
  bool get confirmed => status == 'paid';
  String get statusLabel => confirmed
      ? 'Confirmed'
      : status == 'pending'
          ? 'Awaiting confirmation'
          : status == 'rejected'
              ? 'Rejected'
              : status;
}

/// A landlord-generated invoice for one period.
class Invoice {
  Invoice.fromJson(Map<String, dynamic> j)
      : id = _str(j['id']),
        period = _str(j['period']),
        status = _str(j['status']),
        issueDate = _str(j['issueDate']),
        dueDate = _str(j['dueDate']),
        totalAmount = _num(j['totalAmount']),
        confirmedAmount = _num(j['confirmedAmount']),
        pendingAmount = _num(j['pendingAmount']),
        remainingAmount = _num(j['remainingAmount']),
        notes = _str(j['notes']),
        items = [
          for (final i in (j['items'] as List? ?? const []))
            InvoiceItem.fromJson(i as Map<String, dynamic>),
        ];
  final String id, period, status, issueDate, dueDate, notes;
  final double totalAmount, confirmedAmount, pendingAmount, remainingAmount;
  final List<InvoiceItem> items;

  bool get isPaid => status == 'paid';
  bool get isOverdue => status == 'overdue';
  bool get isCancelled => status == 'cancelled';

  String get statusLabel => switch (status) {
        'paid' => 'Paid',
        'partial' => 'Partially paid',
        'pending' => 'Awaiting payment',
        'overdue' => 'Overdue',
        'cancelled' => 'Cancelled',
        _ => status,
      };
}

class InvoiceItem {
  InvoiceItem.fromJson(Map<String, dynamic> j)
      : description = _str(j['description']),
        amount = _num(j['amount']);
  final String description;
  final double amount;
}

/// Where the tenant should send money for a given payment method.
class PaymentDestination {
  PaymentDestination.fromJson(Map<String, dynamic> j)
      : type = _str(j['type']),
        provider = _str(j['provider']),
        accountNumber = _str(j['accountNumber']),
        accountName = _str(j['accountName']),
        instructions = _str(j['instructions']);
  final String type, provider, accountNumber, accountName, instructions;

  /// Whether this destination is a manual "pay first, record here" method
  /// (as opposed to automated/platform collection).
  bool get isManual => type == 'manual' || type == '';
}

class Issue {
  Issue.fromJson(Map<String, dynamic> j)
      : id = _str(j['id']),
        title = _str(j['title']),
        description = _str(j['description']),
        category = _str(j['category']),
        priority = _str(j['priority']),
        status = _str(j['status']),
        date = _str(j['date']),
        assignee = _str(j['assignee']),
        photoUrl = _str(j['photoUrl']);
  final String id,
      title,
      description,
      category,
      priority,
      status,
      date,
      assignee,
      photoUrl;
}

class TenantDocument {
  TenantDocument.fromJson(Map<String, dynamic> j)
      : id = _str(j['id']),
        title = _str(j['title']),
        type = _str(j['type']),
        createdAt = _str(j['createdAt']),
        url = _str(j['url']);
  final String id, title, type, createdAt, url;
}

class TenantNotification {
  TenantNotification.fromJson(Map<String, dynamic> j)
      : id = _str(j['id']),
        type = _str(j['type']),
        title = _str(j['title']),
        message = _str(j['message']),
        readAt = _str(j['read_at']),
        createdAt = _str(j['created_at']);
  final String id, type, title, message, readAt, createdAt;
  bool get isRead => readAt.isNotEmpty;
}

class Tenancy {
  Tenancy.fromJson(Map<String, dynamic> j)
      : readOnly = j['readOnly'] == true,
        tenant = Tenant.fromJson(j['tenant'] as Map<String, dynamic>),
        summary = j['summary'] == null
            ? null
            : RentSummary.fromJson(j['summary'] as Map<String, dynamic>),
        payments = [
          for (final p in (j['payments'] as List? ?? const []))
            Payment.fromJson(p as Map<String, dynamic>),
        ],
        // Guard against null — the backend currently returns empty lists but
        // an older or partial response may omit these fields entirely.
        issues = [
          for (final i in (j['issues'] as List? ?? const []))
            Issue.fromJson(i as Map<String, dynamic>),
        ],
        documents = [
          for (final d in (j['documents'] as List? ?? const []))
            TenantDocument.fromJson(d as Map<String, dynamic>),
        ],
        invoices = [
          for (final iv in (j['invoices'] as List? ?? const []))
            Invoice.fromJson(iv as Map<String, dynamic>),
        ],
        paymentDestinations = [
          for (final dest in (j['paymentDestinations'] as List? ?? const []))
            PaymentDestination.fromJson(dest as Map<String, dynamic>),
        ];
  final bool readOnly;
  final Tenant tenant;
  final RentSummary? summary;
  final List<Payment> payments;
  final List<Issue> issues;
  final List<TenantDocument> documents;
  final List<Invoice> invoices;
  final List<PaymentDestination> paymentDestinations;
}

class Connection {
  Connection.fromJson(Map<String, dynamic> j)
      : id = _str(j['id']),
        status = _str(j['status']),
        landlord = _str(j['landlord']),
        unit = _str(j['unit']),
        property = _str(j['property']);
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
        links = [
          for (final l in j['links'] as List)
            Connection.fromJson(l as Map<String, dynamic>),
        ];
  final String name, email, phone;
  final List<Connection> links;
}
