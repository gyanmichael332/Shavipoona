import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

// ============================================================================
// MODELS
// ============================================================================

enum BookingStatus { pending, confirmed, completed, cancelled }

extension BookingStatusX on BookingStatus {
  String get label {
    switch (this) {
      case BookingStatus.pending:
        return 'Pending';
      case BookingStatus.confirmed:
        return 'Confirmed';
      case BookingStatus.completed:
        return 'Completed';
      case BookingStatus.cancelled:
        return 'Cancelled';
    }
  }

  Color get color {
    switch (this) {
      case BookingStatus.pending:
        return const Color(0xFFF59E0B); // amber
      case BookingStatus.confirmed:
        return const Color(0xFF3B82F6); // blue
      case BookingStatus.completed:
        return const Color(0xFF10B981); // green
      case BookingStatus.cancelled:
        return const Color(0xFFEF4444); // red
    }
  }

  IconData get icon {
    switch (this) {
      case BookingStatus.pending:
        return Icons.hourglass_top_rounded;
      case BookingStatus.confirmed:
        return Icons.check_circle_outline_rounded;
      case BookingStatus.completed:
        return Icons.task_alt_rounded;
      case BookingStatus.cancelled:
        return Icons.cancel_outlined;
    }
  }
}

/// Reads a Firestore `status` string back into a [BookingStatus], falling
/// back to `pending` for anything missing or unrecognized.
BookingStatus bookingStatusFromString(dynamic value) {
  return BookingStatus.values.firstWhere(
        (s) => s.name == value,
    orElse: () => BookingStatus.pending,
  );
}

enum BookingKind { seat, food }

extension BookingKindX on BookingKind {
  String get label => this == BookingKind.seat ? 'Seat Booking' : 'Food Order';
  IconData get icon =>
      this == BookingKind.seat ? Icons.event_seat_rounded : Icons.restaurant_menu_rounded;
}

/// Common interface both booking types share, so the admin UI can render
/// them side by side without caring which concrete type it's looking at.
abstract class BookingRecord {
  String get id;
  String get customerName;
  String get phone;
  DateTime get dateTime;
  BookingStatus status;
  BookingKind get kind;
  double get amount;
  String get title;
  String get subtitle;

  BookingRecord({required this.status});
}

class SeatBooking extends BookingRecord {
  final String email;
  final int partySize;
  final String tableLabel;
  final String notes;

  SeatBooking({
    required this.id_,
    required this.customerName_,
    required this.phone_,
    required this.email,
    required this.dateTime_,
    required this.partySize,
    required this.tableLabel,
    required this.notes,
    required BookingStatus status,
  }) : super(status: status);

  // Backing fields (kept explicit + underscored to avoid clashing with the
  // abstract getters they implement below).
  final String id_;
  final String customerName_;
  final String phone_;
  final DateTime dateTime_;

  /// Builds a [SeatBooking] from a `seat_bookings` Firestore document.
  factory SeatBooking.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? {};
    return SeatBooking(
      id_: doc.id,
      customerName_: (data['customerName'] as String?) ?? '',
      phone_: (data['phone'] as String?) ?? '',
      email: (data['email'] as String?) ?? '',
      dateTime_: (data['dateTime'] as Timestamp?)?.toDate() ?? DateTime.now(),
      partySize: (data['partySize'] as num?)?.toInt() ?? 1,
      tableLabel: (data['tableLabel'] as String?) ?? 'Unassigned',
      notes: (data['notes'] as String?) ?? '',
      status: bookingStatusFromString(data['status']),
    );
  }

  @override
  String get id => id_;
  @override
  String get customerName => customerName_;
  @override
  String get phone => phone_;
  @override
  DateTime get dateTime => dateTime_;
  @override
  BookingKind get kind => BookingKind.seat;
  @override
  double get amount => 0; // seat holds, no charge captured at booking time
  @override
  String get title => 'Table $tableLabel · Party of $partySize';
  @override
  String get subtitle => notes.isEmpty ? 'No special requests' : notes;
}

class FoodOrderLine {
  final String name;
  final int quantity;
  final double price;

  const FoodOrderLine({required this.name, required this.quantity, required this.price});

  double get lineTotal => price * quantity;

  factory FoodOrderLine.fromMap(Map<String, dynamic> map) {
    return FoodOrderLine(
      name: (map['name'] as String?) ?? '',
      quantity: (map['quantity'] as num?)?.toInt() ?? 0,
      price: (map['price'] as num?)?.toDouble() ?? 0,
    );
  }
}

class FoodOrder extends BookingRecord {
  final String orderType; // Dine-in / Takeaway / Delivery
  final List<FoodOrderLine> items;
  final String allergies;
  final String notes;

  FoodOrder({
    required this.id_,
    required this.customerName_,
    required this.phone_,
    required this.orderType,
    required this.dateTime_,
    required this.items,
    required this.allergies,
    required this.notes,
    required BookingStatus status,
  }) : super(status: status);

  final String id_;
  final String customerName_;
  final String phone_;
  final DateTime dateTime_;

  /// Builds a [FoodOrder] from a `food_orders` Firestore document.
  factory FoodOrder.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? {};
    final rawItems = (data['items'] as List<dynamic>?) ?? const [];
    return FoodOrder(
      id_: doc.id,
      customerName_: (data['customerName'] as String?) ?? '',
      phone_: (data['phone'] as String?) ?? '',
      orderType: (data['orderType'] as String?) ?? 'Dine-in',
      dateTime_: (data['dateTime'] as Timestamp?)?.toDate() ?? DateTime.now(),
      items: rawItems
          .map((raw) => FoodOrderLine.fromMap(Map<String, dynamic>.from(raw as Map)))
          .toList(),
      allergies: (data['allergies'] as String?) ?? 'None reported',
      notes: (data['notes'] as String?) ?? '',
      status: bookingStatusFromString(data['status']),
    );
  }

  @override
  String get id => id_;
  @override
  String get customerName => customerName_;
  @override
  String get phone => phone_;
  @override
  DateTime get dateTime => dateTime_;
  @override
  BookingKind get kind => BookingKind.food;
  @override
  double get amount => items.fold(0, (sum, line) => sum + line.lineTotal);
  @override
  String get title => '$orderType · ${items.fold<int>(0, (s, l) => s + l.quantity)} items';
  @override
  String get subtitle => items.map((l) => '${l.quantity}× ${l.name}').join(', ');
}

// ============================================================================
// ADMIN DASHBOARD PAGE
// ============================================================================

class AdminDashboardPage extends StatefulWidget {
  const AdminDashboardPage({super.key});

  @override
  State<AdminDashboardPage> createState() => _AdminDashboardPageState();
}

class _AdminDashboardPageState extends State<AdminDashboardPage>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;

  // Firestore document id -> parsed record, kept separately so each
  // collection's snapshot listener can update its half independently
  // without wiping out the other collection's data.
  final Map<String, SeatBooking> _seatById = {};
  final Map<String, FoodOrder> _foodById = {};

  List<BookingRecord> _bookings = [];
  bool _isLoading = true;
  String? _loadError;

  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _seatSub;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _foodSub;

  String _query = '';
  final Set<BookingStatus> _activeStatusFilters = {};

  static const _brandColor = Color(0xFF6C4EF2);

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _listenToBookings();
  }

  @override
  void dispose() {
    _tabController.dispose();
    _seatSub?.cancel();
    _foodSub?.cancel();
    super.dispose();
  }

  // ---- Firestore wiring --------------------------------------------------

  void _listenToBookings() {
    _seatSub = FirebaseFirestore.instance
        .collection('seat_bookings')
        .withConverter<Map<String, dynamic>>(
      fromFirestore: (doc, _) => doc.data() ?? {},
      toFirestore: (data, _) => data,
    )
        .snapshots()
        .listen((snapshot) {
      _seatById
        ..clear()
        ..addEntries(snapshot.docs.map(
              (doc) => MapEntry(doc.id, SeatBooking.fromDoc(doc)),
        ));
      _mergeAndRefresh();
    }, onError: (error) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _loadError = 'Could not load seat bookings: $error';
      });
    });

    _foodSub = FirebaseFirestore.instance
        .collection('food_orders')
        .withConverter<Map<String, dynamic>>(
      fromFirestore: (doc, _) => doc.data() ?? {},
      toFirestore: (data, _) => data,
    )
        .snapshots()
        .listen((snapshot) {
      _foodById
        ..clear()
        ..addEntries(snapshot.docs.map(
              (doc) => MapEntry(doc.id, FoodOrder.fromDoc(doc)),
        ));
      _mergeAndRefresh();
    }, onError: (error) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _loadError = 'Could not load food orders: $error';
      });
    });
  }

  void _mergeAndRefresh() {
    final merged = <BookingRecord>[..._seatById.values, ..._foodById.values]
      ..sort((a, b) => b.dateTime.compareTo(a.dateTime));
    if (!mounted) return;
    setState(() {
      _bookings = merged;
      _isLoading = false;
      _loadError = null;
    });
  }

  // ---- derived data --------------------------------------------------

  List<BookingRecord> get _filtered {
    return _bookings.where((b) {
      final matchesQuery = _query.isEmpty ||
          b.customerName.toLowerCase().contains(_query.toLowerCase()) ||
          b.id.toLowerCase().contains(_query.toLowerCase()) ||
          b.phone.contains(_query);
      final matchesStatus =
          _activeStatusFilters.isEmpty || _activeStatusFilters.contains(b.status);
      return matchesQuery && matchesStatus;
    }).toList();
  }

  List<BookingRecord> get _seatBookings =>
      _filtered.where((b) => b.kind == BookingKind.seat).toList();

  List<BookingRecord> get _foodOrders =>
      _filtered.where((b) => b.kind == BookingKind.food).toList();

  int get _pendingCount => _bookings.where((b) => b.status == BookingStatus.pending).length;

  int get _todayCount => _bookings
      .where((b) =>
  b.dateTime.year == DateTime.now().year &&
      b.dateTime.month == DateTime.now().month &&
      b.dateTime.day == DateTime.now().day)
      .length;

  double get _revenueToday => _bookings
      .where((b) =>
  b.kind == BookingKind.food &&
      b.status != BookingStatus.cancelled &&
      b.dateTime.year == DateTime.now().year &&
      b.dateTime.month == DateTime.now().month &&
      b.dateTime.day == DateTime.now().day)
      .fold(0.0, (sum, b) => sum + b.amount);

  // ---- actions ---------------------------------------------------------

  Future<void> _updateStatus(BookingRecord record, BookingStatus status) async {
    final collection = record.kind == BookingKind.seat ? 'seat_bookings' : 'food_orders';
    try {
      await FirebaseFirestore.instance
          .collection(collection)
          .doc(record.id)
          .update({'status': status.name});
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not update status: $e')),
      );
      return;
    }
    // The live snapshot listener will reconcile this shortly, but updating
    // the local object immediately keeps the UI feeling instant.
    if (!mounted) return;
    setState(() => record.status = status);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        content: Text('${record.id} marked as ${status.label}'),
        backgroundColor: status.color,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  void _showDetails(BookingRecord record) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => _BookingDetailsSheet(
        record: record,
        onStatusChange: (status) {
          Navigator.of(context).pop();
          _updateStatus(record, status);
        },
      ),
    );
  }

  // ---- build -------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F6FA),
      body: SafeArea(
        child: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : _loadError != null
            ? _buildErrorState()
            : Column(
          children: [
            _buildHeader(context),
            _buildStatRow(context),
            _buildSearchAndFilters(context),
            _buildTabBar(context),
            Expanded(
              child: TabBarView(
                controller: _tabController,
                children: [
                  _buildList(_filtered, emptyLabel: 'No bookings match your filters'),
                  _buildList(_seatBookings, emptyLabel: 'No seat bookings match your filters'),
                  _buildList(_foodOrders, emptyLabel: 'No food orders match your filters'),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildErrorState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.cloud_off_rounded, size: 44, color: Colors.grey[400]),
            const SizedBox(height: 12),
            Text(
              _loadError!,
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.grey[600]),
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: () {
                setState(() {
                  _isLoading = true;
                  _loadError = null;
                });
                _seatSub?.cancel();
                _foodSub?.cancel();
                _listenToBookings();
              },
              child: const Text('Retry'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 4),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [_brandColor, Color(0xFF9C7BFF)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(Icons.dashboard_rounded, color: Colors.white),
          ),
          const SizedBox(width: 12),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Admin Dashboard',
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                Text('All seat bookings & food orders',
                    style: TextStyle(fontSize: 12.5, color: Colors.black54)),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Bookings sync automatically',
            onPressed: () {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Bookings update automatically in real time.'),
                  duration: Duration(seconds: 2),
                ),
              );
            },
            icon: const Icon(Icons.cloud_done_outlined),
          ),
        ],
      ),
    );
  }

  Widget _buildStatRow(BuildContext context) {
    return SizedBox(
      height: 96,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        children: [
          _StatCard(
            label: 'Total Bookings',
            value: '${_bookings.length}',
            icon: Icons.receipt_long_rounded,
            color: _brandColor,
          ),
          _StatCard(
            label: 'Today',
            value: '$_todayCount',
            icon: Icons.today_rounded,
            color: const Color(0xFF3B82F6),
          ),
          _StatCard(
            label: 'Pending',
            value: '$_pendingCount',
            icon: Icons.hourglass_top_rounded,
            color: const Color(0xFFF59E0B),
          ),
          _StatCard(
            label: "Today's Revenue",
            value: '\$${_revenueToday.toStringAsFixed(2)}',
            icon: Icons.payments_rounded,
            color: const Color(0xFF10B981),
          ),
        ],
      ),
    );
  }

  Widget _buildSearchAndFilters(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
      child: Column(
        children: [
          TextField(
            onChanged: (value) => setState(() => _query = value),
            decoration: InputDecoration(
              hintText: 'Search by name, phone, or booking ID',
              prefixIcon: const Icon(Icons.search_rounded, size: 20),
              isDense: true,
              filled: true,
              fillColor: Colors.white,
              contentPadding: const EdgeInsets.symmetric(vertical: 12),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide.none,
              ),
            ),
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: 34,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: BookingStatus.values.map((status) {
                final selected = _activeStatusFilters.contains(status);
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: FilterChip(
                    label: Text(status.label, style: const TextStyle(fontSize: 12.5)),
                    avatar: Icon(status.icon, size: 15, color: selected ? Colors.white : status.color),
                    selected: selected,
                    showCheckmark: false,
                    selectedColor: status.color,
                    backgroundColor: Colors.white,
                    labelStyle: TextStyle(color: selected ? Colors.white : Colors.black87),
                    onSelected: (isSelected) {
                      setState(() {
                        if (isSelected) {
                          _activeStatusFilters.add(status);
                        } else {
                          _activeStatusFilters.remove(status);
                        }
                      });
                    },
                  ),
                );
              }).toList(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTabBar(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 4, 16, 4),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
      ),
      child: TabBar(
        controller: _tabController,
        indicator: BoxDecoration(
          color: _brandColor,
          borderRadius: BorderRadius.circular(10),
        ),
        indicatorSize: TabBarIndicatorSize.tab,
        indicatorPadding: const EdgeInsets.all(4),
        labelColor: Colors.white,
        unselectedLabelColor: Colors.black54,
        labelStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
        dividerColor: Colors.transparent,
        tabs: const [
          Tab(text: 'All'),
          Tab(text: 'Seat Bookings'),
          Tab(text: 'Food Orders'),
        ],
      ),
    );
  }

  Widget _buildList(List<BookingRecord> records, {required String emptyLabel}) {
    if (records.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.inbox_rounded, size: 42, color: Colors.grey[350]),
            const SizedBox(height: 10),
            Text(emptyLabel, style: TextStyle(color: Colors.grey[500])),
          ],
        ),
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
      itemCount: records.length,
      itemBuilder: (context, index) {
        final record = records[index];
        return _BookingCard(
          record: record,
          onTap: () => _showDetails(record),
          onStatusChange: (status) => _updateStatus(record, status),
        );
      },
    );
  }
}

// ============================================================================
// WIDGETS
// ============================================================================

class _StatCard extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final Color color;

  const _StatCard({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 138,
      margin: const EdgeInsets.only(right: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        boxShadow: [
          BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 8, offset: const Offset(0, 3)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: color.withOpacity(0.12),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(icon, size: 16, color: color),
          ),
          const Spacer(),
          Text(value,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          Text(label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 11, color: Colors.grey[600])),
        ],
      ),
    );
  }
}

class _StatusBadge extends StatelessWidget {
  final BookingStatus status;
  const _StatusBadge({required this.status});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: status.color.withOpacity(0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(status.icon, size: 12, color: status.color),
          const SizedBox(width: 4),
          Text(status.label,
              style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: status.color)),
        ],
      ),
    );
  }
}

class _BookingCard extends StatelessWidget {
  final BookingRecord record;
  final VoidCallback onTap;
  final ValueChanged<BookingStatus> onStatusChange;

  const _BookingCard({
    required this.record,
    required this.onTap,
    required this.onStatusChange,
  });

  String _formatDateTime(DateTime dt) {
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
    ];
    final hour12 = dt.hour % 12 == 0 ? 12 : dt.hour % 12;
    final minute = dt.minute.toString().padLeft(2, '0');
    final period = dt.hour >= 12 ? 'PM' : 'AM';
    return '${months[dt.month - 1]} ${dt.day}, $hour12:$minute $period';
  }

  @override
  Widget build(BuildContext context) {
    final isFood = record.kind == BookingKind.food;
    final accentColor = isFood ? const Color(0xFFEA580C) : const Color(0xFF6C4EF2);

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        boxShadow: [
          BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 8, offset: const Offset(0, 3)),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: accentColor.withOpacity(0.12),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(record.kind.icon, size: 18, color: accentColor),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(record.customerName,
                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14.5)),
                          Text('${record.id} · ${record.kind.label}',
                              style: TextStyle(fontSize: 11.5, color: Colors.grey[500])),
                        ],
                      ),
                    ),
                    _StatusBadge(status: record.status),
                  ],
                ),
                const SizedBox(height: 10),
                Text(record.title, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                const SizedBox(height: 2),
                Text(
                  record.subtitle,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 12.5, color: Colors.grey[600]),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Icon(Icons.schedule_rounded, size: 14, color: Colors.grey[500]),
                    const SizedBox(width: 4),
                    Text(_formatDateTime(record.dateTime),
                        style: TextStyle(fontSize: 12, color: Colors.grey[600])),
                    const Spacer(),
                    if (isFood)
                      Text('\$${record.amount.toStringAsFixed(2)}',
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5)),
                    const SizedBox(width: 6),
                    PopupMenuButton<BookingStatus>(
                      tooltip: 'Update status',
                      icon: Icon(Icons.more_vert_rounded, size: 18, color: Colors.grey[500]),
                      onSelected: onStatusChange,
                      itemBuilder: (context) => BookingStatus.values
                          .map((s) => PopupMenuItem(
                        value: s,
                        child: Row(
                          children: [
                            Icon(s.icon, size: 16, color: s.color),
                            const SizedBox(width: 8),
                            Text(s.label),
                          ],
                        ),
                      ))
                          .toList(),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _BookingDetailsSheet extends StatelessWidget {
  final BookingRecord record;
  final ValueChanged<BookingStatus> onStatusChange;

  const _BookingDetailsSheet({required this.record, required this.onStatusChange});

  @override
  Widget build(BuildContext context) {
    final isFood = record is FoodOrder;

    return DraggableScrollableSheet(
      initialChildSize: 0.6,
      minChildSize: 0.4,
      maxChildSize: 0.9,
      expand: false,
      builder: (context, scrollController) {
        return Container(
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
          ),
          child: ListView(
            controller: scrollController,
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.grey[300],
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: Text(record.customerName,
                        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                  ),
                  _StatusBadge(status: record.status),
                ],
              ),
              Text('${record.id} · ${record.kind.label}',
                  style: TextStyle(fontSize: 12.5, color: Colors.grey[500])),
              const Divider(height: 28),
              _DetailRow(icon: Icons.phone_rounded, label: 'Phone', value: record.phone),
              if (record is SeatBooking) ...[
                _DetailRow(icon: Icons.email_rounded, label: 'Email', value: (record as SeatBooking).email),
                _DetailRow(
                    icon: Icons.event_seat_rounded,
                    label: 'Table',
                    value: (record as SeatBooking).tableLabel),
                _DetailRow(
                    icon: Icons.groups_rounded,
                    label: 'Party size',
                    value: '${(record as SeatBooking).partySize}'),
                _DetailRow(
                    icon: Icons.notes_rounded,
                    label: 'Notes',
                    value: (record as SeatBooking).notes.isEmpty
                        ? 'None'
                        : (record as SeatBooking).notes),
              ],
              if (isFood) ...[
                _DetailRow(
                    icon: Icons.storefront_rounded,
                    label: 'Order type',
                    value: (record as FoodOrder).orderType),
                _DetailRow(
                    icon: Icons.warning_amber_rounded,
                    label: 'Allergies',
                    value: (record as FoodOrder).allergies),
                const SizedBox(height: 6),
                const Text('Items', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5)),
                const SizedBox(height: 6),
                ...(record as FoodOrder).items.map(
                      (line) => Padding(
                    padding: const EdgeInsets.symmetric(vertical: 3),
                    child: Row(
                      children: [
                        Text('${line.quantity}×', style: TextStyle(color: Colors.grey[600])),
                        const SizedBox(width: 6),
                        Expanded(child: Text(line.name)),
                        Text('\$${line.lineTotal.toStringAsFixed(2)}'),
                      ],
                    ),
                  ),
                ),
                const Divider(height: 20),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('Total', style: TextStyle(fontWeight: FontWeight.bold)),
                    Text('\$${record.amount.toStringAsFixed(2)}',
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                  ],
                ),
                if ((record as FoodOrder).notes.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  _DetailRow(
                      icon: Icons.notes_rounded, label: 'Notes', value: (record as FoodOrder).notes),
                ],
              ],
              const SizedBox(height: 20),
              const Text('Update status', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5)),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: BookingStatus.values.map((status) {
                  final selected = record.status == status;
                  return ChoiceChip(
                    label: Text(status.label),
                    avatar: Icon(status.icon, size: 15, color: selected ? Colors.white : status.color),
                    selected: selected,
                    selectedColor: status.color,
                    labelStyle: TextStyle(color: selected ? Colors.white : Colors.black87),
                    onSelected: (_) => onStatusChange(status),
                  );
                }).toList(),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _DetailRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  const _DetailRow({required this.icon, required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 16, color: Colors.grey[500]),
          const SizedBox(width: 10),
          SizedBox(
            width: 90,
            child: Text(label, style: TextStyle(fontSize: 12.5, color: Colors.grey[600])),
          ),
          Expanded(
            child: Text(value, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500)),
          ),
        ],
      ),
    );
  }
}