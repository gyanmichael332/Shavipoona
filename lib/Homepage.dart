import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'Admin.dart';
import 'foodbooking.dart';

/// Shared brand colors. Kept top-level (not private) so every widget in
/// this file — and any screen that imports it — draws from one palette.
const Color kPrimaryColor = Color(0xFFE40C51); // deep wine red
const Color kAccentColor = Color(0xFF1568BA); // warm gold

/// The password required to reach the admin dashboard from the homepage.
/// NOTE: this is a lightweight UI gate, not real authentication — anyone
/// who can read the app's source or decompile the APK can see this value.
/// For production, swap this for Firebase Auth (email/password or a
/// dedicated admin custom-claim) instead of a hard-coded string.
const String kAdminPassword = 'admin';

class UserHomepage extends StatefulWidget {
  const UserHomepage({super.key});

  @override
  State<UserHomepage> createState() => _UserHomepageState();
}

class FoodItem {
  final String name;
  final String description;
  final double price;
  final IconData icon;

  const FoodItem({
    required this.name,
    required this.description,
    required this.price,
    required this.icon,
  });
}

class MenuCategory {
  final String title;
  final List<FoodItem> items;

  const MenuCategory({required this.title, required this.items});
}

class _UserHomepageState extends State<UserHomepage> {
  final List<MenuCategory> _menu = const [
    MenuCategory(
      title: 'Starters',
      items: [
        FoodItem(
          name: 'Bruschetta',
          description: 'Toasted bread, tomato, basil & olive oil',
          price: 6.50,
          icon: Icons.local_dining,
        ),
        FoodItem(
          name: 'Calamari Fritti',
          description: 'Crispy fried squid with lemon aioli',
          price: 9.00,
          icon: Icons.local_dining,
        ),
      ],
    ),
    MenuCategory(
      title: 'Main Course',
      items: [
        FoodItem(
          name: 'Grilled Salmon',
          description: 'Served with seasonal vegetables',
          price: 18.50,
          icon: Icons.restaurant,
        ),
        FoodItem(
          name: 'Margherita Pizza',
          description: 'San Marzano tomato, mozzarella, basil',
          price: 13.00,
          icon: Icons.local_pizza,
        ),
        FoodItem(
          name: 'Beef Tagliata',
          description: 'Sliced sirloin, rocket & parmesan',
          price: 22.00,
          icon: Icons.restaurant,
        ),
      ],
    ),
    MenuCategory(
      title: 'Desserts',
      items: [
        FoodItem(
          name: 'Tiramisu',
          description: 'Classic Italian coffee-flavoured dessert',
          price: 7.00,
          icon: Icons.icecream,
        ),
      ],
    ),
    MenuCategory(
      title: 'Drinks',
      items: [
        FoodItem(
          name: 'Fresh Lemonade',
          description: 'House-made, lightly sparkling',
          price: 4.00,
          icon: Icons.local_bar,
        ),
        FoodItem(
          name: 'House Red Wine',
          description: 'Glass, 175ml',
          price: 6.00,
          icon: Icons.wine_bar,
        ),
      ],
    ),
  ];

  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  String _selectedCategory = 'All';

  List<String> get _categoryNames => [
    'All',
    ..._menu.map((category) => category.title),
  ];

  /// Applies both the category filter and the search query, dropping any
  /// category that ends up with no matching items.
  List<MenuCategory> get _filteredMenu {
    final query = _searchQuery.trim().toLowerCase();
    return _menu
        .where((category) =>
    _selectedCategory == 'All' || category.title == _selectedCategory)
        .map((category) {
      if (query.isEmpty) return category;
      final items = category.items.where((item) {
        return item.name.toLowerCase().contains(query) ||
            item.description.toLowerCase().contains(query);
      }).toList();
      return MenuCategory(title: category.title, items: items);
    })
        .where((category) => category.items.isNotEmpty)
        .toList();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final filteredMenu = _filteredMenu;

    return Scaffold(
      backgroundColor: const Color(0xFFF6F5F3),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            Expanded(
              child: CustomScrollView(
                slivers: [
                  _buildAppBar(context),
                  SliverToBoxAdapter(child: _buildSearchBar()),
                  SliverToBoxAdapter(child: _buildOrderOnlineCard(context)),
                  SliverToBoxAdapter(child: _buildCategoryChips()),
                  if (filteredMenu.isEmpty)
                    SliverFillRemaining(
                      hasScrollBody: false,
                      child: _buildEmptyState(),
                    )
                  else
                    for (final category in filteredMenu) ...[
                      SliverToBoxAdapter(
                        child: _buildCategoryHeader(category.title),
                      ),
                      SliverList(
                        delegate: SliverChildBuilderDelegate(
                              (context, index) => _FoodTile(
                            item: category.items[index],
                            onTap: () => _navigateToBooking(context),
                          ),
                          childCount: category.items.length,
                        ),
                      ),
                    ],
                  const SliverToBoxAdapter(child: SizedBox(height: 12)),
                ],
              ),
            ),
            _BottomActionBar(
              onBookTable: () => _showBookingSheet(context),
              onOrderFood: () => _navigateToBooking(context),
            ),
          ],
        ),
      ),
    );
  }

  SliverAppBar _buildAppBar(BuildContext context) {
    return SliverAppBar(
      pinned: true,
      expandedHeight: 190,
      backgroundColor: kPrimaryColor,
      elevation: 0,
      actions: [
        IconButton(
          tooltip: 'Admin',
          icon: const Icon(Icons.admin_panel_settings_outlined),
          onPressed: () => _showAdminLogin(context),
        ),
        IconButton(
          tooltip: 'Order food',
          icon: const Icon(Icons.receipt_long_outlined),
          onPressed: () => _navigateToBooking(context),
        ),
      ],
      flexibleSpace: FlexibleSpaceBar(
        titlePadding: const EdgeInsets.only(left: 16, bottom: 14, right: 40),
        title: const Text(
          'SHIVAPOONA',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        background: Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [kPrimaryColor, kPrimaryColor.withOpacity(0.85)],
            ),
          ),
          child: Stack(
            children: [
              Positioned(
                right: -30,
                top: -10,
                child: Icon(
                  Icons.restaurant_menu,
                  size: 170,
                  color: Colors.white.withOpacity(0.08),
                ),
              ),
              Positioned(
                left: 16,
                right: 16,
                bottom: 46,
                child: Row(
                  children: [
                    const Icon(Icons.circle, size: 8, color: Colors.greenAccent),
                    const SizedBox(width: 6),
                    Text(
                      'Open now · 11:00 AM – 10:00 PM',
                      style: TextStyle(
                        color: Colors.white.withOpacity(0.85),
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSearchBar() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      child: TextField(
        controller: _searchController,
        onChanged: (value) => setState(() => _searchQuery = value),
        decoration: InputDecoration(
          hintText: 'Search dishes...',
          prefixIcon: const Icon(Icons.search),
          suffixIcon: _searchQuery.isEmpty
              ? null
              : IconButton(
            icon: const Icon(Icons.clear),
            onPressed: () {
              _searchController.clear();
              setState(() => _searchQuery = '');
            },
          ),
          filled: true,
          fillColor: Colors.white,
          contentPadding: const EdgeInsets.symmetric(vertical: 0, horizontal: 16),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide.none,
          ),
        ),
      ),
    );
  }

  Widget _buildOrderOnlineCard(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => _navigateToBooking(context),
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [kAccentColor, kAccentColor.withOpacity(0.85)],
              ),
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                  color: kAccentColor.withOpacity(0.35),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.25),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.delivery_dining,
                      color: Colors.white, size: 26),
                ),
                const SizedBox(width: 14),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Order Food Online',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      SizedBox(height: 2),
                      Text(
                        'Pick your dishes, tell us about allergies, and book in seconds',
                        style: TextStyle(color: Colors.white, fontSize: 12),
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.arrow_forward_ios,
                    color: Colors.white, size: 16),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCategoryChips() {
    return SizedBox(
      height: 42,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: _categoryNames.length,
        separatorBuilder: (context, index) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final name = _categoryNames[index];
          final selected = _selectedCategory == name;
          return ChoiceChip(
            label: Text(name),
            selected: selected,
            onSelected: (_) => setState(() => _selectedCategory = name),
            selectedColor: kPrimaryColor,
            backgroundColor: Colors.white,
            labelStyle: TextStyle(
              color: selected ? Colors.white : Colors.black87,
              fontWeight: FontWeight.w600,
              fontSize: 13,
            ),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
              side: BorderSide(
                color: selected ? kPrimaryColor : Colors.grey[300]!,
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildCategoryHeader(String title) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 8),
      child: Row(
        children: [
          Container(
            width: 4,
            height: 18,
            decoration: BoxDecoration(
              color: kPrimaryColor,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            title,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.search_off, size: 48, color: Colors.grey[400]),
            const SizedBox(height: 12),
            Text(
              'No dishes found',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: Colors.grey[700],
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Try a different search term or category',
              style: TextStyle(fontSize: 13, color: Colors.grey[500]),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  void _navigateToBooking(BuildContext context) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const FoodBookingPage()),
    );
  }

  void _showBookingSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (context) => const _BookingSheet(),
    );
  }

  /// Prompts for the admin password and, on success, pushes the admin
  /// dashboard. The dialog stays open and shows an inline error on a
  /// wrong password instead of just closing.
  void _showAdminLogin(BuildContext context) {
    final passwordController = TextEditingController();
    bool obscure = true;
    String? errorText;

    showDialog(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (dialogContext, setDialogState) {
            void attemptLogin() {
              if (passwordController.text == kAdminPassword) {
                Navigator.of(dialogContext).pop();
                Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (context) => const AdminDashboardPage()),
                );
              } else {
                setDialogState(() => errorText = 'Incorrect password');
              }
            }

            return AlertDialog(
              shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              title: const Row(
                children: [
                  Icon(Icons.lock_outline, color: kPrimaryColor),
                  SizedBox(width: 8),
                  Text('Admin Access'),
                ],
              ),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Enter the admin password to continue.',
                    style: TextStyle(fontSize: 13, color: Colors.black54),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: passwordController,
                    autofocus: true,
                    obscureText: obscure,
                    onChanged: (_) {
                      if (errorText != null) {
                        setDialogState(() => errorText = null);
                      }
                    },
                    onSubmitted: (_) => attemptLogin(),
                    decoration: InputDecoration(
                      labelText: 'Password',
                      border: const OutlineInputBorder(),
                      isDense: true,
                      errorText: errorText,
                      suffixIcon: IconButton(
                        icon: Icon(
                            obscure ? Icons.visibility_off : Icons.visibility),
                        onPressed: () =>
                            setDialogState(() => obscure = !obscure),
                      ),
                    ),
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(),
                  child: const Text('Cancel'),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: kPrimaryColor,
                    foregroundColor: Colors.white,
                  ),
                  onPressed: attemptLogin,
                  child: const Text('Enter'),
                ),
              ],
            );
          },
        );
      },
    );
  }
}

class _FoodTile extends StatelessWidget {
  final FoodItem item;
  final VoidCallback onTap;

  const _FoodTile({required this.item, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    color: kPrimaryColor.withOpacity(0.08),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(item.icon, color: kPrimaryColor),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.name,
                        style: const TextStyle(
                            fontSize: 16, fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        item.description,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 13, color: Colors.grey[600]),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      '\$${item.price.toStringAsFixed(2)}',
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                        color: kPrimaryColor,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Icon(Icons.chevron_right, size: 18, color: Colors.grey[400]),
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

class _BottomActionBar extends StatelessWidget {
  final VoidCallback onBookTable;
  final VoidCallback onOrderFood;

  const _BottomActionBar({
    required this.onBookTable,
    required this.onOrderFood,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: Colors.grey[300]!)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 8,
            offset: const Offset(0, -2),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: OutlinedButton.icon(
              onPressed: onBookTable,
              icon: const Icon(Icons.event_seat, size: 18),
              label: const Text('Reserve Table'),
              style: OutlinedButton.styleFrom(
                foregroundColor: kPrimaryColor,
                side: const BorderSide(color: kPrimaryColor),
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: ElevatedButton.icon(
              onPressed: onOrderFood,
              icon: const Icon(Icons.restaurant_menu, size: 18),
              label: const Text('Order Food'),
              style: ElevatedButton.styleFrom(
                backgroundColor: kPrimaryColor,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _BookingSheet extends StatefulWidget {
  const _BookingSheet();

  @override
  State<_BookingSheet> createState() => _BookingSheetState();
}

class _BookingSheetState extends State<_BookingSheet> {
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _phoneController = TextEditingController();
  DateTime _selectedDate = DateTime.now().add(const Duration(days: 1));
  TimeOfDay _selectedTime = const TimeOfDay(hour: 19, minute: 0);
  int _guests = 2;
  bool _isSubmitting = false;

  final CollectionReference _seatBookingsRef =
  FirebaseFirestore.instance.collection('seat_bookings');

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  String get _formattedDate {
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
    ];
    return '${months[_selectedDate.month - 1]} ${_selectedDate.day}, ${_selectedDate.year}';
  }

  String get _formattedTime => _selectedTime.format(context);

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 180)),
    );
    if (picked != null) setState(() => _selectedDate = picked);
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _selectedTime,
    );
    if (picked != null) setState(() => _selectedTime = picked);
  }

  Future<void> _confirmBooking() async {
    if (_nameController.text.trim().isEmpty) {
      _showAlert('Please enter your name.');
      return;
    }
    if (_phoneController.text.trim().isEmpty) {
      _showAlert('Please enter a phone number.');
      return;
    }

    final name = _nameController.text.trim();
    final phone = _phoneController.text.trim();
    final guests = _guests;
    final bookingDateTime = DateTime(
      _selectedDate.year,
      _selectedDate.month,
      _selectedDate.day,
      _selectedTime.hour,
      _selectedTime.minute,
    );
    final when = '$_formattedDate at $_formattedTime';

    setState(() => _isSubmitting = true);

    try {
      await _seatBookingsRef.add({
        'customerName': name,
        'phone': phone,
        'email': '',
        'dateTime': Timestamp.fromDate(bookingDateTime),
        'partySize': guests,
        'tableLabel': 'Unassigned',
        'notes': '',
        'status': 'pending',
        'createdAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _isSubmitting = false);
      _showAlert('Could not reserve your table: $e');
      return;
    }

    if (!mounted) return;
    Navigator.of(context).pop();
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        title: const Text('Table Reserved'),
        content:
        Text('Thanks, $name! Your table for $guests on $when is booked.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            style: TextButton.styleFrom(foregroundColor: kPrimaryColor),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  void _showAlert(String message) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        title: const Text('Missing Info'),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            style: TextButton.styleFrom(foregroundColor: kPrimaryColor),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding:
      EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: const [
                    Icon(Icons.event_seat, color: kPrimaryColor, size: 20),
                    SizedBox(width: 8),
                    Text(
                      'Reserve a Table',
                      style:
                      TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
                TextButton(
                  onPressed:
                  _isSubmitting ? null : () => Navigator.of(context).pop(),
                  child: const Text('Cancel'),
                ),
              ],
            ),
            const SizedBox(height: 8),
            _fieldLabel('Name'),
            TextField(
              controller: _nameController,
              enabled: !_isSubmitting,
              decoration: const InputDecoration(
                hintText: 'Your full name',
                border: OutlineInputBorder(),
                isDense: true,
              ),
            ),
            const SizedBox(height: 14),
            _fieldLabel('Phone'),
            TextField(
              controller: _phoneController,
              enabled: !_isSubmitting,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(
                hintText: 'Your phone number',
                border: OutlineInputBorder(),
                isDense: true,
              ),
            ),
            const SizedBox(height: 14),
            _fieldLabel('Guests'),
            Row(
              children: [
                IconButton(
                  onPressed: (_isSubmitting || _guests <= 1)
                      ? null
                      : () => setState(() => _guests--),
                  icon: const Icon(Icons.remove_circle_outline),
                  color: kPrimaryColor,
                ),
                SizedBox(
                  width: 32,
                  child: Text(
                    '$_guests',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                        fontSize: 16, fontWeight: FontWeight.w600),
                  ),
                ),
                IconButton(
                  onPressed: (_isSubmitting || _guests >= 12)
                      ? null
                      : () => setState(() => _guests++),
                  icon: const Icon(Icons.add_circle_outline),
                  color: kPrimaryColor,
                ),
              ],
            ),
            const SizedBox(height: 14),
            _fieldLabel('Date & Time'),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _isSubmitting ? null : _pickDate,
                    icon: const Icon(Icons.calendar_today, size: 18),
                    label: Text(_formattedDate),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: kPrimaryColor,
                      side: const BorderSide(color: kPrimaryColor),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _isSubmitting ? null : _pickTime,
                    icon: const Icon(Icons.access_time, size: 18),
                    label: Text(_formattedTime),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: kPrimaryColor,
                      side: const BorderSide(color: kPrimaryColor),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              height: 48,
              child: ElevatedButton(
                onPressed: _isSubmitting ? null : _confirmBooking,
                style: ElevatedButton.styleFrom(
                  backgroundColor: kPrimaryColor,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: _isSubmitting
                    ? const SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.4,
                    valueColor: AlwaysStoppedAnimation(Colors.white),
                  ),
                )
                    : const Text('Confirm Reservation'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _fieldLabel(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text(text,
          style:
          const TextStyle(fontSize: 13, fontWeight: FontWeight.w500)),
    );
  }
}