import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const TownBaduApp());
}

class TownBaduApp extends StatelessWidget {
  const TownBaduApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Town Badu List',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorSchemeSeed: Colors.green,
        useMaterial3: true,
      ),
      home: const TownBaduPage(),
    );
  }
}

class BaduItem {
  final String id;
  String name;
  double qty;
  double price;
  bool bought;

  BaduItem({
    required this.id,
    required this.name,
    required this.qty,
    required this.price,
    this.bought = false,
  });

  double get lineTotal => qty * price;

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'qty': qty,
        'price': price,
        'bought': bought,
      };

  factory BaduItem.fromJson(Map<String, dynamic> json) => BaduItem(
        id: (json['id'] ?? '').toString(),
        name: (json['name'] ?? '').toString(),
        qty: (json['qty'] as num?)?.toDouble() ?? 1,
        price: (json['price'] as num?)?.toDouble() ?? 0,
        bought: json['bought'] == true,
      );
}

class TownBaduPage extends StatefulWidget {
  const TownBaduPage({super.key});

  @override
  State<TownBaduPage> createState() => _TownBaduPageState();
}

class _TownBaduPageState extends State<TownBaduPage> {
  static const _storageKey = 'town_badu_items_v1';
  static const _bgPathKey = 'town_badu_bg_path_v1';

  final List<BaduItem> _items = [];
  bool _loading = true;
  String? _bgImagePath;

  final _nameCtrl = TextEditingController();
  final _qtyCtrl = TextEditingController(text: '1');
  final _priceCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_storageKey);
    final bgPath = prefs.getString(_bgPathKey);

    if (raw != null && raw.isNotEmpty) {
      final decoded = jsonDecode(raw) as List<dynamic>;
      _items
        ..clear()
        ..addAll(
          decoded.map((e) => BaduItem.fromJson(e as Map<String, dynamic>)),
        );
    }

    if (bgPath != null && bgPath.isNotEmpty && File(bgPath).existsSync()) {
      _bgImagePath = bgPath;
    }

    if (!mounted) return;
    setState(() => _loading = false);
  }

  Future<void> _saveItems() async {
    final prefs = await SharedPreferences.getInstance();
    final encoded = jsonEncode(_items.map((e) => e.toJson()).toList());
    await prefs.setString(_storageKey, encoded);
  }

  Future<void> _pickBackgroundPhoto() async {
    final picker = ImagePicker();
    final picked = await picker.pickImage(source: ImageSource.gallery);
    if (picked == null) return;

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_bgPathKey, picked.path);

    if (!mounted) return;
    setState(() => _bgImagePath = picked.path);
  }

  Future<void> _clearBackgroundPhoto() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_bgPathKey);

    if (!mounted) return;
    setState(() => _bgImagePath = null);
  }

  double get remainingTotal => _items
      .where((e) => !e.bought)
      .fold(0.0, (sum, e) => sum + e.lineTotal);

  double get boughtTotal => _items
      .where((e) => e.bought)
      .fold(0.0, (sum, e) => sum + e.lineTotal);

  double get allTotal => _items.fold(0.0, (sum, e) => sum + e.lineTotal);

  Future<void> _addItem() async {
    final name = _nameCtrl.text.trim();
    final qty =
        double.tryParse(_qtyCtrl.text.trim().replaceAll(',', '.')) ?? 0;
    final price =
        double.tryParse(_priceCtrl.text.trim().replaceAll(',', '.')) ?? 0;

    if (name.isEmpty || qty <= 0 || price < 0) return;

    setState(() {
      _items.insert(
        0,
        BaduItem(
          id: DateTime.now().microsecondsSinceEpoch.toString(),
          name: name,
          qty: qty,
          price: price,
        ),
      );
    });

    _nameCtrl.clear();
    _qtyCtrl.text = '1';
    _priceCtrl.clear();
    await _saveItems();
  }

  Future<void> _editItem(BaduItem item) async {
    final nameCtrl = TextEditingController(text: item.name);
    final qtyCtrl = TextEditingController(text: item.qty.toString());
    final priceCtrl = TextEditingController(text: item.price.toString());

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Edit Badu'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              decoration: const InputDecoration(labelText: 'Badu Nama'),
            ),
            TextField(
              controller: qtyCtrl,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(labelText: 'Pramana'),
            ),
            TextField(
              controller: priceCtrl,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(labelText: 'Gana (Rs.)'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Save'),
          ),
        ],
      ),
    );

    if (saved != true) return;

    final name = nameCtrl.text.trim();
    final qty =
        double.tryParse(qtyCtrl.text.trim().replaceAll(',', '.')) ?? item.qty;
    final price =
        double.tryParse(priceCtrl.text.trim().replaceAll(',', '.')) ?? item.price;

    if (name.isEmpty || qty <= 0 || price < 0) return;

    setState(() {
      item.name = name;
      item.qty = qty;
      item.price = price;
    });
    await _saveItems();
  }

  Future<void> _removeItem(String id) async {
    setState(() {
      _items.removeWhere((e) => e.id == id);
    });
    await _saveItems();
  }

  Future<void> _toggleBought(BaduItem item, bool? val) async {
    setState(() {
      item.bought = val ?? false;
    });
    await _saveItems();
  }

  Future<void> _clearAll() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Clear All'),
        content: const Text('Okkomaa badu list eka makannada?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Clear'),
          ),
        ],
      ),
    );
    if (ok == true) {
      setState(() => _items.clear());
      await _saveItems();
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _qtyCtrl.dispose();
    _priceCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final hasBg = _bgImagePath != null;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Town Badu List'),
        actions: [
          IconButton(
            tooltip: 'Change Background',
            icon: const Icon(Icons.wallpaper),
            onPressed: _pickBackgroundPhoto,
          ),
          if (hasBg)
            IconButton(
              tooltip: 'Remove Background',
              icon: const Icon(Icons.hide_image_outlined),
              onPressed: _clearBackgroundPhoto,
            ),
          if (_items.isNotEmpty)
            IconButton(
              tooltip: 'Clear All',
              icon: const Icon(Icons.delete_sweep),
              onPressed: _clearAll,
            ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Stack(
              fit: StackFit.expand,
              children: [
                if (hasBg)
                  Image.file(
                    File(_bgImagePath!),
                    fit: BoxFit.cover,
                  ),
                if (hasBg)
                  Container(
                    color: Colors.black.withOpacity(0.35),
                  ),
                Column(
                  children: [
                    Card(
                      color: hasBg
                          ? Colors.white.withOpacity(0.88)
                          : null,
                      margin: const EdgeInsets.all(12),
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('Ithuru Badu Total (Remaining)'),
                            Text(
                              'Rs. ${remainingTotal.toStringAsFixed(2)}',
                              style: Theme.of(context)
                                  .textTheme
                                  .headlineMedium
                                  ?.copyWith(
                                    fontWeight: FontWeight.bold,
                                    color: Colors.green.shade700,
                                  ),
                            ),
                            const SizedBox(height: 6),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  'Gatta: Rs. ${boughtTotal.toStringAsFixed(2)}',
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                                Text(
                                  'All: Rs. ${allTotal.toStringAsFixed(2)}',
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                    Card(
                      color: hasBg
                          ? Colors.white.withOpacity(0.88)
                          : null,
                      margin: const EdgeInsets.symmetric(horizontal: 12),
                      child: Padding(
                        padding: const EdgeInsets.all(10),
                        child: Column(
                          children: [
                            TextField(
                              controller: _nameCtrl,
                              decoration: const InputDecoration(
                                labelText: 'Badu Nama (Seeni, Parippu...)',
                                border: OutlineInputBorder(),
                                isDense: true,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                Expanded(
                                  child: TextField(
                                    controller: _qtyCtrl,
                                    keyboardType:
                                        const TextInputType.numberWithOptions(
                                            decimal: true),
                                    decoration: const InputDecoration(
                                      labelText: 'Pramana',
                                      border: OutlineInputBorder(),
                                      isDense: true,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: TextField(
                                    controller: _priceCtrl,
                                    keyboardType:
                                        const TextInputType.numberWithOptions(
                                            decimal: true),
                                    decoration: const InputDecoration(
                                      labelText: 'Gana (Rs.)',
                                      border: OutlineInputBorder(),
                                      isDense: true,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                FilledButton(
                                  onPressed: _addItem,
                                  child: const Text('Add'),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Expanded(
                      child: _items.isEmpty
                          ? Center(
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 8,
                                ),
                                decoration: BoxDecoration(
                                  color: hasBg
                                      ? Colors.black.withOpacity(0.55)
                                      : Colors.transparent,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  'Badu ekathu karanna...',
                                  style: TextStyle(
                                    color: hasBg ? Colors.white : null,
                                  ),
                                ),
                              ),
                            )
                          : ListView.builder(
                              itemCount: _items.length,
                              itemBuilder: (ctx, i) {
                                final item = _items[i];
                                return Card(
                                  color: hasBg
                                      ? Colors.white.withOpacity(0.88)
                                      : null,
                                  margin: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 4,
                                  ),
                                  child: ListTile(
                                    leading: Checkbox(
                                      value: item.bought,
                                      onChanged: (v) => _toggleBought(item, v),
                                    ),
                                    title: Text(
                                      item.name,
                                      style: TextStyle(
                                        decoration: item.bought
                                            ? TextDecoration.lineThrough
                                            : null,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    subtitle: Text(
                                      '${item.qty} × Rs. ${item.price.toStringAsFixed(2)} = Rs. ${item.lineTotal.toStringAsFixed(2)}',
                                    ),
                                    trailing: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        IconButton(
                                          tooltip: 'Edit',
                                          icon: const Icon(Icons.edit_outlined),
                                          onPressed: () => _editItem(item),
                                        ),
                                        IconButton(
                                          tooltip: 'Delete',
                                          icon: const Icon(
                                            Icons.delete_outline,
                                            color: Colors.red,
                                          ),
                                          onPressed: () => _removeItem(item.id),
                                        ),
                                      ],
                                    ),
                                  ),
                                );
                              },
                            ),
                    ),
                  ],
                ),
              ],
            ),
    );
  }
}
