// Plain data classes for API responses. Parsing is forgiving: a missing
// field becomes null/empty rather than crashing the screen.

int _int(dynamic v) =>
    v is int ? v : (v is num ? v.toInt() : int.tryParse('$v') ?? 0);
int? _intN(dynamic v) => v == null ? null : _int(v);
double _dbl(dynamic v) => v is num ? v.toDouble() : double.tryParse('$v') ?? 0;
bool _bool(dynamic v) => v == true || v == 1 || v == '1' || v == 'true';
String? _str(dynamic v) => v?.toString();
DateTime? _date(dynamic v) =>
    v == null ? null : DateTime.tryParse('$v')?.toLocal();
Map<String, dynamic> _map(dynamic v) =>
    v is Map ? v.cast<String, dynamic>() : <String, dynamic>{};
List<Map<String, dynamic>> _list(dynamic v) => v is List
    ? v.whereType<Map>().map((e) => e.cast<String, dynamic>()).toList()
    : <Map<String, dynamic>>[];

class Option {
  Option(this.value, this.label);
  final String value;
  final String label;
  factory Option.fromJson(Map<String, dynamic> j) =>
      Option('${j['value'] ?? j['key']}', '${j['label']}');
}

class Meta {
  Meta(this.raw);
  final Map<String, dynamic> raw;

  bool get isTesting => raw['site_mode'] == 'testing';
  List<Option> get categories =>
      _list(raw['categories']).map(Option.fromJson).toList();
  List<Option> get amenities =>
      _list(raw['amenities']).map(Option.fromJson).toList();
  List<String> get cities =>
      (raw['cities'] as List? ?? []).map((e) => '$e').toList();
  int get minListingPhotos => _int(raw['min_listing_photos'] ?? 5);
  List<Option> get ticketCategories =>
      _list(raw['ticket_categories']).map(Option.fromJson).toList();
  List<Option> get disputeReasons =>
      _list(raw['dispute_reasons']).map(Option.fromJson).toList();
  List<Option> get notificationEmails =>
      _list(raw['notification_emails']).map(Option.fromJson).toList();
  Map<String, dynamic> get support => _map(raw['support']);
  List<Map<String, dynamic>> get pages => _list(raw['pages']);
  String get webUrl => '${raw['web_url'] ?? ''}';

  String categoryLabel(String value) => categories
      .firstWhere((c) => c.value == value,
          orElse: () => Option(value, value.replaceAll('_', ' ')))
      .label;
  String amenityLabel(String value) => amenities
      .firstWhere((c) => c.value == value,
          orElse: () => Option(value, value.replaceAll('_', ' ')))
      .label;
}

class HostSummary {
  HostSummary(this.status, this.displayName, this.rejectionReason,
      this.canReceivePayouts);
  final String status;
  final String? displayName;
  final String? rejectionReason;
  final bool canReceivePayouts;
  bool get isApproved => status == 'approved';
  bool get isPending => status == 'pending_review';
  bool get isRejected => status == 'rejected';
}

class Account {
  Account(this.raw);
  final Map<String, dynamic> raw;

  int get id => _int(raw['id']);
  String get name => '${raw['name'] ?? ''}';
  String get email => '${raw['email'] ?? ''}';
  bool get emailVerified => _bool(raw['email_verified']);
  bool get needsEmail => _bool(raw['needs_email']);
  bool get hasPassword => _bool(raw['has_password']);
  String? get phone => _str(raw['phone']);
  String? get avatarUrl => _str(raw['avatar_url']);
  String? get dateOfBirth => _str(raw['date_of_birth']);
  String? get country => _str(raw['country']);
  String? get emergencyName => _str(raw['emergency_contact_name']);
  String? get emergencyPhone => _str(raw['emergency_contact_phone']);
  String get role => '${raw['role'] ?? 'customer'}';
  bool get isHost => role == 'host';
  bool get isPartner => role == 'partner';
  int get unreadMessages => _int(raw['unread_messages']);
  int get unreadNotifications => _int(raw['unread_notifications']);
  Map<String, bool> get notificationEmails =>
      _map(raw['notification_emails']).map((k, v) => MapEntry(k, _bool(v)));

  HostSummary? get host {
    final h = raw['host'];
    if (h is! Map) return null;
    return HostSummary('${h['status']}', _str(h['display_name']),
        _str(h['rejection_reason']), _bool(h['can_receive_payouts']));
  }

  String get initials {
    final parts =
        name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return '?';
    return (parts.first[0] + (parts.length > 1 ? parts.last[0] : ''))
        .toUpperCase();
  }
}

class Photo {
  Photo(this.id, this.url, this.caption);
  final int? id;
  final String url;
  final String? caption;
  factory Photo.fromJson(Map<String, dynamic> j) =>
      Photo(_intN(j['id']), '${j['url']}', _str(j['caption']));
}

class Listing {
  Listing(this.raw);
  final Map<String, dynamic> raw;

  String get id => '${raw['id']}';
  String get title => '${raw['title'] ?? ''}';
  String get description => '${raw['description'] ?? ''}';
  String get category => '${raw['category'] ?? ''}';
  String? get locality => _str(raw['locality']);
  String get city => '${raw['city'] ?? ''}';
  String? get state => _str(raw['state']);
  String get area =>
      [locality, city].where((e) => e != null && e.isNotEmpty).join(', ');
  double get latitude => _dbl(raw['latitude']);
  double get longitude => _dbl(raw['longitude']);
  int get maxGuests => _int(raw['max_guests']);
  int get bedrooms => _int(raw['bedrooms']);
  int get beds => _int(raw['beds']);
  double get bathrooms => _dbl(raw['bathrooms']);
  List<String> get amenities =>
      (raw['amenities'] as List? ?? []).map((e) => '$e').toList();
  int get nightlyPriceMinor => _int(raw['nightly_price_minor']);
  int get cleaningFeeMinor => _int(raw['cleaning_fee_minor']);
  bool get instantBook => _bool(raw['instant_book']);
  double get ratingAvg => _dbl(raw['rating_avg']);
  int get ratingCount => _int(raw['rating_count']);
  String? get checkInTime => _str(raw['check_in_time']);
  String? get checkOutTime => _str(raw['check_out_time']);
  int get minNights => _int(raw['min_nights'] ?? 1);
  int? get maxNights => _intN(raw['max_nights']);
  String? get status => _str(raw['status']);
  String? get rejectionReason => _str(raw['rejection_reason']);
  String? get cancellationSummary => _str(_map(raw['cancellation_policy'])['summary']);
  List<Photo> get photos => _list(raw['photos']).map(Photo.fromJson).toList();
  String? get coverUrl => photos.isEmpty ? null : photos.first.url;
  Map<String, dynamic> get host => _map(raw['host']);
  String get hostName => '${host['name'] ?? 'Host'}';
  bool get hostVerified => _bool(host['is_identity_verified']);

  /// Bookable rooms. Empty when the whole place is booked as one.
  List<ListingUnit> get units => _list(raw['units']).map(ListingUnit.new).toList();
}

class ListingUnit {
  ListingUnit(this.raw);
  final Map<String, dynamic> raw;
  int get id => _int(raw['id']);
  String get name => '${raw['name'] ?? 'Room'}';
  int get maxGuests => _int(raw['max_guests']);
  int get nightlyPriceMinor => _int(raw['nightly_price_minor']);
}

class Escrow {
  Escrow(this.raw);
  final Map<String, dynamic> raw;
  String get status => '${raw['status'] ?? ''}';
  DateTime? get releaseEligibleAt => _date(raw['release_eligible_at']);
  DateTime? get releasedAt => _date(raw['released_at']);
  int? get hostPayoutMinor => _intN(raw['host_payout_minor']);
  int? get commissionMinor => _intN(raw['platform_commission_minor']);
}

class Booking {
  Booking(this.raw);
  final Map<String, dynamic> raw;

  String get reference => '${raw['reference']}';
  String get status => '${raw['status'] ?? ''}';

  /// From the server: unpaid, authorised, not_charged, paid, partially_refunded, refunded.
  String get paymentStatus => '${raw['payment_status'] ?? ''}';
  String get paymentStatusLabel => '${raw['payment_status_label'] ?? ''}';
  bool get isPaid => const ['authorised', 'paid', 'partially_refunded'].contains(paymentStatus);
  DateTime get checkIn => DateTime.parse('${raw['check_in']}');
  DateTime get checkOut => DateTime.parse('${raw['check_out']}');
  int get nights => _int(raw['nights']);
  int get guests => _int(raw['guests']);
  int? get unitId => _intN(raw['unit_id']);
  int get nightlyRateMinor => _int(raw['nightly_rate_minor']);
  int get subtotalMinor => _int(raw['subtotal_minor']);
  int get cleaningFeeMinor => _int(raw['cleaning_fee_minor']);
  int get serviceFeeMinor => _int(raw['service_fee_minor']);
  int get totalMinor => _int(raw['total_minor']);
  int get extraGuestFeeMinor => _int(raw['extra_guest_fee_minor']);
  int get securityDepositMinor => _int(raw['security_deposit_minor']);
  /// GST added on top (0 unless UrbanBnB has switched GST-on-top on).
  int get feeGstMinor => _int(raw['fee_gst_minor']);
  int get roomGstMinor => _int(raw['room_gst_minor']);
  int get roomGstRateBps => _int(raw['room_gst_rate_bps']);
  DateTime? get hostResponseDueAt => _date(raw['host_response_due_at']);
  DateTime? get checkedInAt => _date(raw['checked_in_at']);
  DateTime? get checkedOutAt => _date(raw['checked_out_at']);
  /// Check-in room check and check-out inspection records.
  List<Map<String, dynamic>> get inspections =>
      raw['inspections'] is List ? (raw['inspections'] as List).whereType<Map>().map(_map).toList() : const [];
  /// Host view only: approved | pending | rejected | missing.
  String? get guestKyc => _str(raw['guest_kyc']);
  String? get cancellationReason => _str(raw['cancellation_reason']);
  /// What the guest gets back if they cancel now.
  String? get cancelNote => _str(raw['cancel_note']);
  Listing? get listing =>
      raw['listing'] is Map ? Listing(_map(raw['listing'])) : null;
  Escrow? get escrow =>
      raw['escrow'] is Map ? Escrow(_map(raw['escrow'])) : null;
  Map<String, dynamic>? get guest =>
      raw['guest'] is Map ? _map(raw['guest']) : null;
  String? get guestName => _str(guest?['name']);
  bool get guestVerified => _bool(guest?['is_identity_verified']);
  String? get hostName => _str(raw['host_name']);
  String? get address => _str(_map(raw['address'])['full']);
  String? get directionsUrl => _str(_map(raw['address'])['directions_url']);
  bool get canReview => _bool(raw['can_review']);
  bool get hasReview => _bool(raw['has_review']);

  bool get isUpcoming =>
      ['pending_payment', 'requested', 'confirmed'].contains(status);
  bool get isActive =>
      ['requested', 'confirmed', 'checked_in'].contains(status);
  bool get isCancelled => ['cancelled', 'declined', 'expired'].contains(status);
}

class Quote {
  Quote(this.raw);
  final Map<String, dynamic> raw;
  bool get available => _bool(raw['available']);
  int get nights => _int(raw['nights']);
  int get totalMinor => _int(raw['total_minor'] ?? raw['total']);
  int get subtotalMinor => _int(raw['subtotal_minor']);
  int get cleaningFeeMinor => _int(raw['cleaning_fee_minor']);
  int get serviceFeeMinor =>
      _int(raw['guest_service_fee_minor'] ?? raw['service_fee_minor']);
  int get extraGuestFeeMinor => _int(raw['extra_guest_fee_minor']);
  int get securityDepositMinor => _int(raw['security_deposit_minor']);
  /// GST added on top (0 unless UrbanBnB has switched GST-on-top on).
  int get feeGstMinor => _int(raw['fee_gst_minor']);
  int get roomGstMinor => _int(raw['room_gst_minor']);
  int get roomGstRateBps => _int(raw['room_gst_rate_bps']);
  int get nightlyRateMinor => _int(raw['nightly_rate_minor']);
}

class Review {
  Review(this.raw);
  final Map<String, dynamic> raw;
  int get id => _int(raw['id']);
  int get rating => _int(raw['rating']);
  String get comment => '${raw['comment'] ?? ''}';
  String get author => '${raw['author'] ?? 'Guest'}';
  String? get authorAvatar => _str(raw['author_avatar']);
  String? get hostReply => _str(raw['host_reply']);
  DateTime? get createdAt => _date(raw['created_at']);
  String? get privateFeedback => _str(raw['private_feedback']);
  String? get listingTitle => _str(raw['listing_title']);
  Map<String, int> get scores =>
      _map(raw['scores']).map((k, v) => MapEntry(k, _int(v)));
}

class ThreadSummary {
  ThreadSummary(this.raw);
  final Map<String, dynamic> raw;
  int get id => _int(raw['id']);
  String get as => '${raw['as']}';
  bool get isClosed => _bool(raw['is_closed']);
  int get unread => _int(raw['unread']);
  DateTime? get lastMessageAt => _date(raw['last_message_at']);
  String? get lastMessage => _str(raw['last_message']);
  String get otherName => '${_map(raw['other'])['name'] ?? ''}';
  String? get otherAvatar => _str(_map(raw['other'])['avatar_url']);
  String? get listingTitle => _str(_map(raw['listing'])['title']);
  String? get listingPhoto => _str(_map(raw['listing'])['photo']);
  String? get bookingReference => _str(_map(raw['booking'])['reference']);
  String? get bookingStatus => _str(_map(raw['booking'])['status']);
  String? get bookingDates {
    final b = _map(raw['booking']);
    if (b['check_in'] == null) return null;
    return '${b['check_in']} → ${b['check_out']}';
  }

  List<ChatMessage> get messages =>
      _list(raw['messages']).map(ChatMessage.new).toList();
}

class ChatMessage {
  ChatMessage(this.raw);
  final Map<String, dynamic> raw;
  int get id => _int(raw['id']);
  String get body => '${raw['body'] ?? ''}';
  bool get mine => _bool(raw['mine']);
  bool get isSystem => _bool(raw['is_system']);
  bool get flagged => _bool(raw['flagged']);
  String get sender => '${raw['sender'] ?? ''}';
  DateTime? get createdAt => _date(raw['created_at']);

  /// A live photo (with where it was taken) or a short video, or null.
  Map<String, dynamic>? get attachment =>
      raw['attachment'] is Map ? (raw['attachment'] as Map).cast<String, dynamic>() : null;
  String? get attachmentKind => attachment?['kind'] as String?;
  String? get attachmentUrl => attachment?['url'] as String?;
  double? get latitude => (attachment?['latitude'] as num?)?.toDouble();
  double? get longitude => (attachment?['longitude'] as num?)?.toDouble();
  int? get accuracyM => (attachment?['accuracy_m'] as num?)?.toInt();
  DateTime? get capturedAt => _date(attachment?['captured_at']);
}

class Ticket {
  Ticket(this.raw);
  final Map<String, dynamic> raw;
  int get id => _int(raw['id']);
  String get reference => '${raw['reference']}';
  String get subject => '${raw['subject'] ?? ''}';
  String get status => '${raw['status'] ?? ''}';
  String get statusLabel => '${raw['status_label'] ?? status}';
  String get categoryLabel => '${raw['category_label'] ?? ''}';
  String? get bookingReference => _str(raw['booking_reference']);
  DateTime? get lastReplyAt => _date(raw['last_reply_at']);
  List<TicketMessage> get messages =>
      _list(raw['messages']).map(TicketMessage.new).toList();
}

class TicketMessage {
  TicketMessage(this.raw);
  final Map<String, dynamic> raw;
  String get body => '${raw['body'] ?? ''}';
  bool get isStaff => _bool(raw['is_staff']);
  String get sender => '${raw['sender'] ?? ''}';
  DateTime? get createdAt => _date(raw['created_at']);
  List<Map<String, dynamic>> get attachments => _list(raw['attachments']);
}

class AppNotification {
  AppNotification(this.raw);
  final Map<String, dynamic> raw;
  String get id => '${raw['id']}';
  String get type => '${raw['type'] ?? ''}';
  Map<String, dynamic> get data => _map(raw['data']);
  bool get read => raw['read_at'] != null;
  DateTime? get createdAt => _date(raw['created_at']);

  /// Best-effort readable line from whatever the notification stored.
  String get title {
    final d = data;
    for (final k in ['title', 'headline', 'message', 'summary', 'subject']) {
      if (d[k] is String && (d[k] as String).isNotEmpty) return d[k] as String;
    }
    return type.replaceAllMapped(RegExp(r'(?<!^)([A-Z])'), (m) => ' ${m[1]}');
  }

  String? get bookingReference =>
      _str(data['booking_reference'] ?? data['reference']);

  /// The conversation a "new message" notification belongs to.
  int? get threadId => data['thread'] == null ? null : _int(data['thread']);
}
