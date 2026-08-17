import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'Homepage.dart' show FoodItem, MenuCategory, kPrimaryColor, kAccentColor;

/// Sample menu used by default. Swap this out (or pass your own `menu`
/// into FoodBookingPage) once you're pulling items from a real data source.
const List<MenuCategory> sampleMenu = [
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

const List<String> _commonAllergens = [
  'Gluten',
  'Dairy',
  'Eggs',
  'Nuts',
  'Peanuts',
  'Shellfish',
  'Soy',
];

const List<String> _orderTypes = ['Dine-in', 'Takeaway', 'Delivery'];

class FoodBookingPage extends StatefulWidget {
  final List<MenuCategory> menu;

  const FoodBookingPage({super.key, this.menu = sampleMenu});

  @override
  State<FoodBookingPage> createState() => _FoodBookingPageState();
}

class _FoodBookingPageState extends State<FoodBookingPage>
    with SingleTickerProviderStateMixin {
  final _formKey = GlobalKey<FormState>();
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _phoneController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _otherAllergyController =
  TextEditingController();
  final TextEditingController _notesController = TextEditingController();

  // Keyed by "Category-ItemName" to keep quantities distinct per item.
  final Map<String, int> _quantities = {};
  final Set<String> _selectedAllergies = {};

  String _orderType = 'Dine-in';
  DateTime _selectedDate = DateTime.now();
  TimeOfDay _selectedTime = TimeOfDay.now();
  bool _isSubmitting = false;

  final CollectionReference _foodOrdersRef =
  FirebaseFirestore.instance.collection('food_orders');

  late final AnimationController _entranceController;

  @override
  void initState() {
    super.initState();
    _entranceController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..forward();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _emailController.dispose();
    _otherAllergyController.dispose();
    _notesController.dispose();
    _entranceController.dispose();
    super.dispose();
  }

  // ---- Menu / quantity helpers -------------------------------------------

  String _keyFor(String category, FoodItem item) => '$category-${item.name}';

  int _quantityFor(String category, FoodItem item) =>
      _quantities[_keyFor(category, item)] ?? 0;

  void _setQuantity(String category, FoodItem item, int value) {
    HapticFeedback.selectionClick();
    setState(() {
      _quantities[_keyFor(category, item)] = value.clamp(0, 20);
    });
  }

  double get _totalPrice {
    double total = 0;
    for (final category in widget.menu) {
      for (final item in category.items) {
        total += item.price * _quantityFor(category.title, item);
      }
    }
    return total;
  }

  int get _totalItemCount => _quantities.values.fold(0, (a, b) => a + b);

  List<_SelectedLine> get _selectedLines {
    final lines = <_SelectedLine>[];
    for (final category in widget.menu) {
      for (final item in category.items) {
        final qty = _quantityFor(category.title, item);
        if (qty > 0) {
          lines.add(
            _SelectedLine(category: category.title, item: item, quantity: qty),
          );
        }
      }
    }
    return lines;
  }

  /// A rough kitchen-time estimate so customers know what to expect —
  /// scales with basket size and adds a buffer for takeaway/delivery.
  String get _estimatedReadyText {
    if (_totalItemCount == 0) return '';
    int minutes = 12 + (_totalItemCount * 2);
    if (_orderType == 'Delivery') minutes += 20;
    if (_orderType == 'Takeaway') minutes += 5;
    return 'Ready in about $minutes minutes';
  }

  // ---- Date / time helpers -------------------------------------------

  String get _formattedDate {
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
    ];
    return '${months[_selectedDate.month - 1]} ${_selectedDate.day}, ${_selectedDate.year}';
  }

  String get _formattedTime => _selectedTime.format(context);

  DateTime get _selectedDateTime => DateTime(
    _selectedDate.year,
    _selectedDate.month,
    _selectedDate.day,
    _selectedTime.hour,
    _selectedTime.minute,
  );

  bool get _isSelectedDateTimeTooSoon =>
      _selectedDateTime.isBefore(DateTime.now().add(const Duration(minutes: 10)));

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

  // ---- Validation -------------------------------------------------------

  String? _validateName(String? value) =>
      (value == null || value.trim().isEmpty) ? 'Please enter your name' : null;

  String? _validatePhone(String? value) {
    final v = value?.trim() ?? '';
    if (v.isEmpty) return 'Please enter a phone number';
    if (!RegExp(r'^[0-9+\-\s()]{7,}$').hasMatch(v)) {
      return 'Enter a valid phone number';
    }
    return null;
  }

  String? _validateEmail(String? value) {
    final v = value?.trim() ?? '';
    if (v.isEmpty) return null; // optional field
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(v)) {
      return 'Enter a valid email address';
    }
    return null;
  }

  // ---- Actions ------------------------------------------------------

  Future<void> _confirmReset() async {
    if (_totalItemCount == 0 &&
        _nameController.text.isEmpty &&
        _phoneController.text.isEmpty) {
      return;
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        title: const Text('Clear this order?'),
        content: const Text(
            'This removes every selected item and resets the form.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('Clear'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      setState(() {
        _quantities.clear();
        _selectedAllergies.clear();
        _nameController.clear();
        _phoneController.clear();
        _emailController.clear();
        _otherAllergyController.clear();
        _notesController.clear();
        _orderType = 'Dine-in';
        _selectedDate = DateTime.now();
        _selectedTime = TimeOfDay.now();
      });
    }
  }

  void _showSnack(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
    );
  }

  Future<void> _submitOrder() async {
    if (!_formKey.currentState!.validate()) return;

    if (_totalItemCount == 0) {
      _showSnack('Please select at least one item.');
      return;
    }

    if (_isSelectedDateTimeTooSoon) {
      _showSnack('Please choose a time at least 10 minutes from now.');
      return;
    }

    final selectedItems = <String>[];
    final orderItems = <Map<String, dynamic>>[];
    for (final line in _selectedLines) {
      selectedItems.add('${line.quantity} × ${line.item.name}');
      orderItems.add({
        'name': line.item.name,
        'quantity': line.quantity,
        'price': line.item.price,
      });
    }

    final allergyText = [
      ..._selectedAllergies,
      if (_otherAllergyController.text.trim().isNotEmpty)
        _otherAllergyController.text.trim(),
    ].join(', ');

    setState(() => _isSubmitting = true);
    HapticFeedback.mediumImpact();

    try {
      await _foodOrdersRef.add({
        'customerName': _nameController.text.trim(),
        'phone': _phoneController.text.trim(),
        'email': _emailController.text.trim(),
        'orderType': _orderType,
        'dateTime': Timestamp.fromDate(_selectedDateTime),
        'items': orderItems,
        'total': _totalPrice,
        'allergies': allergyText.isEmpty ? 'None reported' : allergyText,
        'notes': _notesController.text.trim(),
        'status': 'pending',
        'createdAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _isSubmitting = false);
      _showSnack('Could not place your order: $e');
      return;
    }

    if (!mounted) return;
    setState(() => _isSubmitting = false);
    HapticFeedback.lightImpact();
    _showSuccessDialog(selectedItems: selectedItems, allergyText: allergyText);
  }

  void _showSuccessDialog({
    required List<String> selectedItems,
    required String allergyText,
  }) {
    showGeneralDialog(
      context: context,
      barrierDismissible: false,
      barrierColor: Colors.black54,
      barrierLabel: 'Order confirmed',
      transitionDuration: const Duration(milliseconds: 350),
      pageBuilder: (context, animation, secondaryAnimation) {
        return _OrderSuccessDialog(
          name: _nameController.text.trim(),
          orderType: _orderType,
          when: '$_formattedDate at $_formattedTime',
          items: selectedItems,
          allergyText: allergyText,
          notes: _notesController.text.trim(),
          total: _totalPrice,
          onClose: () {
            Navigator.of(context).pop(); // close dialog
            Navigator.of(context).pop(); // leave the booking page
          },
        );
      },
      transitionBuilder: (context, animation, secondaryAnimation, child) {
        final scale = Curves.easeOutBack.transform(animation.value);
        return Opacity(
          opacity: animation.value.clamp(0.0, 1.0),
          child: Transform.scale(scale: scale, child: child),
        );
      },
    );
  }

  // ---- Animated entrance helper -------------------------------------

  Widget _animatedSection(int index, Widget child) {
    final start = (index * 0.12).clamp(0.0, 1.0);
    final end = (start + 0.5).clamp(0.0, 1.0);
    final curved = CurvedAnimation(
      parent: _entranceController,
      curve: Interval(start, end, curve: Curves.easeOutCubic),
    );
    return FadeTransition(
      opacity: curved,
      child: SlideTransition(
        position:
        Tween<Offset>(begin: const Offset(0, 0.08), end: Offset.zero)
            .animate(curved),
        child: child,
      ),
    );
  }

  // ---- Build --------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_isSubmitting,
      child: Scaffold(
        backgroundColor: Colors.grey[100],
        appBar: AppBar(
          backgroundColor: kPrimaryColor,
          foregroundColor: Colors.white,
          elevation: 0,
          title: const Text('Book Your Order'),
          actions: [
            IconButton(
              tooltip: 'Clear order',
              icon: const Icon(Icons.refresh),
              onPressed: _isSubmitting ? null : _confirmReset,
            ),
          ],
        ),
        body: Stack(
          children: [
            SafeArea(
              child: Form(
                key: _formKey,
                autovalidateMode: AutovalidateMode.onUserInteraction,
                child: Column(
                  children: [
                    Expanded(
                      child: ListView(
                        padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                        children: [
                          _animatedSection(
                            0,
                            _SectionCard(
                              title: 'Your Details',
                              child: Column(
                                children: [
                                  TextFormField(
                                    controller: _nameController,
                                    enabled: !_isSubmitting,
                                    decoration: const InputDecoration(
                                      labelText: 'Full name',
                                      border: OutlineInputBorder(),
                                      isDense: true,
                                    ),
                                    validator: _validateName,
                                  ),
                                  const SizedBox(height: 12),
                                  TextFormField(
                                    controller: _phoneController,
                                    enabled: !_isSubmitting,
                                    keyboardType: TextInputType.phone,
                                    decoration: const InputDecoration(
                                      labelText: 'Phone number',
                                      border: OutlineInputBorder(),
                                      isDense: true,
                                    ),
                                    validator: _validatePhone,
                                  ),
                                  const SizedBox(height: 12),
                                  TextFormField(
                                    controller: _emailController,
                                    enabled: !_isSubmitting,
                                    keyboardType: TextInputType.emailAddress,
                                    decoration: const InputDecoration(
                                      labelText: 'Email (optional)',
                                      border: OutlineInputBorder(),
                                      isDense: true,
                                    ),
                                    validator: _validateEmail,
                                  ),
                                ],
                              ),
                            ),
                          ),
                          _animatedSection(
                            1,
                            _SectionCard(
                              title: 'Order Type & Timing',
                              child: Column(
                                children: [
                                  Wrap(
                                    spacing: 8,
                                    children: _orderTypes
                                        .map((type) => ChoiceChip(
                                      label: Text(type),
                                      selected: _orderType == type,
                                      selectedColor: kPrimaryColor,
                                      labelStyle: TextStyle(
                                        color: _orderType == type
                                            ? Colors.white
                                            : Colors.black87,
                                        fontWeight: FontWeight.w600,
                                      ),
                                      onSelected: _isSubmitting
                                          ? null
                                          : (_) => setState(
                                              () => _orderType = type),
                                    ))
                                        .toList(),
                                  ),
                                  const SizedBox(height: 12),
                                  Row(
                                    children: [
                                      Expanded(
                                        child: OutlinedButton.icon(
                                          onPressed:
                                          _isSubmitting ? null : _pickDate,
                                          icon: const Icon(Icons.calendar_today,
                                              size: 18),
                                          label: Text(_formattedDate),
                                          style: OutlinedButton.styleFrom(
                                            foregroundColor: kPrimaryColor,
                                            side: const BorderSide(
                                                color: kPrimaryColor),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: OutlinedButton.icon(
                                          onPressed:
                                          _isSubmitting ? null : _pickTime,
                                          icon: const Icon(Icons.access_time,
                                              size: 18),
                                          label: Text(_formattedTime),
                                          style: OutlinedButton.styleFrom(
                                            foregroundColor: kPrimaryColor,
                                            side: const BorderSide(
                                                color: kPrimaryColor),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  AnimatedSize(
                                    duration: const Duration(milliseconds: 200),
                                    child: _isSelectedDateTimeTooSoon
                                        ? Padding(
                                      padding:
                                      const EdgeInsets.only(top: 8),
                                      child: Row(
                                        children: [
                                          Icon(Icons.error_outline,
                                              size: 14,
                                              color: Colors.orange[800]),
                                          const SizedBox(width: 4),
                                          Expanded(
                                            child: Text(
                                              'Please choose a time at least 10 minutes from now.',
                                              style: TextStyle(
                                                fontSize: 11.5,
                                                color: Colors.orange[800],
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    )
                                        : const SizedBox.shrink(),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          _animatedSection(
                            2,
                            _SectionCard(
                              title: 'Your Order',
                              child: AnimatedSize(
                                duration: const Duration(milliseconds: 250),
                                curve: Curves.easeInOut,
                                alignment: Alignment.topCenter,
                                child: _selectedLines.isEmpty
                                    ? Padding(
                                  padding: const EdgeInsets.symmetric(
                                      vertical: 6),
                                  child: Text(
                                    'No items yet — tap the + next to a dish below to add it.',
                                    style: TextStyle(
                                        fontSize: 13,
                                        color: Colors.grey[500]),
                                  ),
                                )
                                    : Column(
                                  children: [
                                    for (final line in _selectedLines)
                                      Padding(
                                        padding: const EdgeInsets
                                            .symmetric(vertical: 4),
                                        child: Row(
                                          children: [
                                            Expanded(
                                              child: Text(
                                                '${line.quantity} × ${line.item.name}',
                                                style: const TextStyle(
                                                    fontSize: 13),
                                              ),
                                            ),
                                            Text(
                                              '\$${(line.item.price * line.quantity).toStringAsFixed(2)}',
                                              style: const TextStyle(
                                                  fontSize: 13,
                                                  fontWeight:
                                                  FontWeight.w600),
                                            ),
                                            IconButton(
                                              icon: const Icon(
                                                  Icons.close,
                                                  size: 16),
                                              color: Colors.grey,
                                              visualDensity:
                                              VisualDensity.compact,
                                              onPressed: _isSubmitting
                                                  ? null
                                                  : () => _setQuantity(
                                                  line.category,
                                                  line.item,
                                                  0),
                                            ),
                                          ],
                                        ),
                                      ),
                                    if (_estimatedReadyText
                                        .isNotEmpty) ...[
                                      const Divider(height: 18),
                                      Row(
                                        children: [
                                          const Icon(
                                              Icons.timer_outlined,
                                              size: 15,
                                              color: kPrimaryColor),
                                          const SizedBox(width: 6),
                                          Text(
                                            _estimatedReadyText,
                                            style: const TextStyle(
                                              fontSize: 12.5,
                                              color: kPrimaryColor,
                                              fontWeight:
                                              FontWeight.w600,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ),
                          ),
                          _animatedSection(
                            3,
                            _SectionCard(
                              title: 'Choose Your Food',
                              child: Column(
                                children: [
                                  for (final category in widget.menu) ...[
                                    Align(
                                      alignment: Alignment.centerLeft,
                                      child: Padding(
                                        padding: const EdgeInsets.only(
                                            bottom: 4, top: 4),
                                        child: Text(
                                          category.title,
                                          style: const TextStyle(
                                              fontSize: 15,
                                              fontWeight: FontWeight.bold),
                                        ),
                                      ),
                                    ),
                                    for (final item in category.items)
                                      _MenuItemRow(
                                        item: item,
                                        quantity:
                                        _quantityFor(category.title, item),
                                        onChanged: _isSubmitting
                                            ? (_) {}
                                            : (value) => _setQuantity(
                                            category.title, item, value),
                                      ),
                                    const SizedBox(height: 8),
                                  ],
                                ],
                              ),
                            ),
                          ),
                          _animatedSection(
                            4,
                            _SectionCard(
                              title: 'Allergies & Dietary Restrictions',
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'Let us know about any allergies so the kitchen can take care.',
                                    style: TextStyle(
                                        fontSize: 13, color: Colors.black54),
                                  ),
                                  const SizedBox(height: 10),
                                  Wrap(
                                    spacing: 8,
                                    runSpacing: 8,
                                    children: _commonAllergens
                                        .map((allergen) => FilterChip(
                                      label: Text(allergen),
                                      selected: _selectedAllergies
                                          .contains(allergen),
                                      selectedColor:
                                      kAccentColor.withOpacity(0.3),
                                      checkmarkColor: kPrimaryColor,
                                      onSelected: _isSubmitting
                                          ? null
                                          : (selected) {
                                        setState(() {
                                          if (selected) {
                                            _selectedAllergies
                                                .add(allergen);
                                          } else {
                                            _selectedAllergies
                                                .remove(
                                                allergen);
                                          }
                                        });
                                      },
                                    ))
                                        .toList(),
                                  ),
                                  const SizedBox(height: 12),
                                  TextFormField(
                                    controller: _otherAllergyController,
                                    enabled: !_isSubmitting,
                                    decoration: const InputDecoration(
                                      labelText:
                                      'Other allergies or dietary notes',
                                      hintText: 'e.g. sesame, halal, vegan',
                                      border: OutlineInputBorder(),
                                      isDense: true,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          _animatedSection(
                            5,
                            _SectionCard(
                              title: 'Additional Information',
                              child: TextFormField(
                                controller: _notesController,
                                enabled: !_isSubmitting,
                                maxLines: 3,
                                decoration: const InputDecoration(
                                  hintText:
                                  'Special occasion, seating preference, spice level, etc.',
                                  border: OutlineInputBorder(),
                                  isDense: true,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    _SummaryBar(
                      itemCount: _totalItemCount,
                      total: _totalPrice,
                      isSubmitting: _isSubmitting,
                      onSubmit: _submitOrder,
                    ),
                  ],
                ),
              ),
            ),
            if (_isSubmitting)
              Positioned.fill(
                child: Container(
                  color: Colors.black26,
                  child: Center(
                    child: Card(
                      elevation: 6,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14)),
                      child: const Padding(
                        padding: EdgeInsets.all(24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            CircularProgressIndicator(color: kPrimaryColor),
                            SizedBox(height: 14),
                            Text('Placing your order...'),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _SelectedLine {
  final String category;
  final FoodItem item;
  final int quantity;

  _SelectedLine({
    required this.category,
    required this.item,
    required this.quantity,
  });
}

class _SectionCard extends StatelessWidget {
  final String title;
  final Widget child;

  const _SectionCard({required this.title, required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 10),
          child,
        ],
      ),
    );
  }
}

class _MenuItemRow extends StatelessWidget {
  final FoodItem item;
  final int quantity;
  final ValueChanged<int> onChanged;

  const _MenuItemRow({
    required this.item,
    required this.quantity,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final selected = quantity > 0;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      margin: const EdgeInsets.symmetric(vertical: 3),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(
        color: selected ? kPrimaryColor.withOpacity(0.06) : Colors.transparent,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: selected ? kPrimaryColor.withOpacity(0.3) : Colors.transparent,
        ),
      ),
      child: Row(
        children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 220),
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: selected
                  ? kPrimaryColor.withOpacity(0.15)
                  : Colors.grey[200],
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(item.icon,
                color: selected ? kPrimaryColor : Colors.grey[600], size: 20),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(item.name,
                    style: const TextStyle(fontWeight: FontWeight.w600)),
                Text(
                  '\$${item.price.toStringAsFixed(2)}',
                  style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                ),
              ],
            ),
          ),
          IconButton(
            onPressed: quantity > 0 ? () => onChanged(quantity - 1) : null,
            icon: const Icon(Icons.remove_circle_outline),
            visualDensity: VisualDensity.compact,
            color: kPrimaryColor,
          ),
          SizedBox(
            width: 24,
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 180),
              transitionBuilder: (child, animation) =>
                  ScaleTransition(scale: animation, child: child),
              child: Text(
                '$quantity',
                key: ValueKey<int>(quantity),
                textAlign: TextAlign.center,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
          ),
          IconButton(
            onPressed: () => onChanged(quantity + 1),
            icon: const Icon(Icons.add_circle_outline),
            visualDensity: VisualDensity.compact,
            color: kPrimaryColor,
          ),
        ],
      ),
    );
  }
}

class _SummaryBar extends StatelessWidget {
  final int itemCount;
  final double total;
  final bool isSubmitting;
  final VoidCallback onSubmit;

  const _SummaryBar({
    required this.itemCount,
    required this.total,
    required this.onSubmit,
    this.isSubmitting = false,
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
            color: Colors.black.withOpacity(0.05),
            blurRadius: 8,
            offset: const Offset(0, -2),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 180),
                  child: Text(
                    '$itemCount item${itemCount == 1 ? '' : 's'} selected',
                    key: ValueKey<int>(itemCount),
                    style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                  ),
                ),
                TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0, end: total),
                  duration: const Duration(milliseconds: 300),
                  builder: (context, value, child) => Text(
                    '\$${value.toStringAsFixed(2)}',
                    style: const TextStyle(
                        fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
          ),
          ElevatedButton(
            onPressed: isSubmitting ? null : onSubmit,
            style: ElevatedButton.styleFrom(
              backgroundColor: kPrimaryColor,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 180),
              child: isSubmitting
                  ? const SizedBox(
                key: ValueKey('loading'),
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                    strokeWidth: 2.4, color: Colors.white),
              )
                  : const Row(
                key: ValueKey('label'),
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.shopping_bag_outlined, size: 18),
                  SizedBox(width: 6),
                  Text('Place Order'),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _OrderSuccessDialog extends StatefulWidget {
  final String name;
  final String orderType;
  final String when;
  final List<String> items;
  final String allergyText;
  final String notes;
  final double total;
  final VoidCallback onClose;

  const _OrderSuccessDialog({
    required this.name,
    required this.orderType,
    required this.when,
    required this.items,
    required this.allergyText,
    required this.notes,
    required this.total,
    required this.onClose,
  });

  @override
  State<_OrderSuccessDialog> createState() => _OrderSuccessDialogState();
}

class _OrderSuccessDialogState extends State<_OrderSuccessDialog>
    with SingleTickerProviderStateMixin {
  late final AnimationController _checkController;

  @override
  void initState() {
    super.initState();
    _checkController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 500),
    );
    Future.delayed(const Duration(milliseconds: 150), () {
      if (mounted) _checkController.forward();
    });
  }

  @override
  void dispose() {
    _checkController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      insetPadding: const EdgeInsets.symmetric(horizontal: 24),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ScaleTransition(
                scale: CurvedAnimation(
                  parent: _checkController,
                  curve: Curves.elasticOut,
                ),
                child: Container(
                  width: 64,
                  height: 64,
                  decoration: BoxDecoration(
                    color: Colors.green.withOpacity(0.12),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.check_rounded,
                      color: Colors.green, size: 36),
                ),
              ),
              const SizedBox(height: 14),
              const Text('Order Confirmed!',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              const SizedBox(height: 4),
              Text(
                'Thanks, ${widget.name}! We\'ve got your order.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13, color: Colors.grey[600]),
              ),
              const SizedBox(height: 16),
              Align(
                alignment: Alignment.centerLeft,
                child: Text('Order type: ${widget.orderType}',
                    style: const TextStyle(fontSize: 13)),
              ),
              Align(
                alignment: Alignment.centerLeft,
                child: Text('When: ${widget.when}',
                    style: const TextStyle(fontSize: 13)),
              ),
              const SizedBox(height: 10),
              const Align(
                alignment: Alignment.centerLeft,
                child: Text('Items',
                    style:
                    TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
              ),
              ...widget.items.map(
                    (line) => Align(
                  alignment: Alignment.centerLeft,
                  child: Text(line, style: const TextStyle(fontSize: 13)),
                ),
              ),
              const SizedBox(height: 10),
              Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'Allergies / dietary notes: '
                      '${widget.allergyText.isEmpty ? 'None reported' : widget.allergyText}',
                  style: const TextStyle(fontSize: 12.5),
                ),
              ),
              if (widget.notes.trim().isNotEmpty) ...[
                const SizedBox(height: 6),
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text('Note: ${widget.notes}',
                      style: const TextStyle(
                          fontSize: 12.5, fontStyle: FontStyle.italic)),
                ),
              ],
              const SizedBox(height: 14),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 10),
                decoration: BoxDecoration(
                  color: kPrimaryColor.withOpacity(0.06),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Text('Total: ',
                        style: TextStyle(fontWeight: FontWeight.bold)),
                    Text(
                      '\$${widget.total.toStringAsFixed(2)}',
                      style: const TextStyle(
                          fontWeight: FontWeight.bold, color: kPrimaryColor),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: widget.onClose,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: kPrimaryColor,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10)),
                  ),
                  child: const Text('Done'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}