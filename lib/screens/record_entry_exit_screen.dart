import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import '../models.dart';
import '../objectbox_setup.dart';
import '../objectbox.g.dart';



class RecordEntryExitScreen extends StatefulWidget {
  const RecordEntryExitScreen({super.key, this.preselectedProduct});
  final Product? preselectedProduct;

  @override
  State<RecordEntryExitScreen> createState() => _RecordEntryExitScreenState();
}


class _RecordEntryExitScreenState extends State<RecordEntryExitScreen> {
  final _formKey = GlobalKey<FormState>();
  final nameController = TextEditingController();
  final skuController = TextEditingController();
  final quantityController = TextEditingController();

  int selectedShelf = 1;
  int selectedRow = 1;
  int selectedLevel = 1;
  bool isAddAction = true;
  final MobileScannerController scannerController = MobileScannerController();

  @override
  void initState() {
    super.initState();
    final p = widget.preselectedProduct;
    if (p != null) {
      nameController.text = p.name;
      skuController.text = p.sku;
      quantityController.text = p.quantity.toString();
      final parts = p.locationShelves.split('-');
      if (parts.length == 3) {
        selectedShelf = int.tryParse(parts[0]) ?? 1;
        selectedRow = int.tryParse(parts[1]) ?? 1;
        selectedLevel = int.tryParse(parts[2]) ?? 1;
      }
    }
  }

  @override
  void dispose() {
    nameController.dispose();
    skuController.dispose();
    quantityController.dispose();
    scannerController.dispose();
    super.dispose();
  }

  List<Product> _searchProducts(String query) {
    if (query.isEmpty) return [];
    final q = query.toLowerCase();
    return productBox.getAll().where((p) => p.name.toLowerCase().contains(q)).toList();
  }

  void _fillFromProduct(Product p) {
    setState(() {
      nameController.text = p.name;
      skuController.text = p.sku;
      quantityController.text = p.quantity.toString();
      final parts = p.locationShelves.split('-');
      if (parts.length == 3) {
        selectedShelf = int.tryParse(parts[0]) ?? selectedShelf;
        selectedRow = int.tryParse(parts[1]) ?? selectedRow;
        selectedLevel = int.tryParse(parts[2]) ?? selectedLevel;
      }
    });
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;

    final now = DateTime.now().toIso8601String();
    final sku = skuController.text.trim();
    final location = '$selectedShelf-$selectedRow-$selectedLevel';
    final qtyDelta = int.tryParse(quantityController.text.trim()) ?? 0;

    // 🔍 Check if SKU exists
    final existing = productBox.query(Product_.sku.equals(sku)).build().find();

    if (existing.isEmpty && isAddAction) {
      // New product entry
      final newProduct = Product(
        name: nameController.text.trim(),
        sku: sku,
        locationShelves: location,
        locationLevel: selectedLevel.toString(),
        quantity: qtyDelta,
        recordTime: now,
      );
      productBox.put(newProduct);
    } else if (existing.isNotEmpty) {
      // Merge/Update existing product
      final p = existing.first;
      int newQty = p.quantity;

      if (isAddAction) {
        newQty += qtyDelta;
      } else {
        newQty -= qtyDelta;
        if (newQty < 0) newQty = 0;
      }

      p
        ..name = nameController.text.trim()
        ..locationShelves = location
        ..locationLevel = selectedLevel.toString()
        ..quantity = newQty
        ..recordTime = now;

      productBox.put(p);
    }

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(isAddAction
            ? 'Item successfully added/updated'
            : 'Item successfully removed'),
        backgroundColor: isAddAction ? Colors.green : Colors.redAccent,
      ),
    );

    _formKey.currentState!.reset();
    quantityController.clear();
  }

  List<DropdownMenuItem<int>> _buildDropdownItems() =>
      List.generate(20, (i) => DropdownMenuItem(value: i + 1, child: Text((i + 1).toString())));

  void _openScanner() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.black,
      builder: (context) {
        return SizedBox(
          height: MediaQuery.of(context).size.height * 0.7,
          child: Stack(
            children: [
              MobileScanner(
                controller: scannerController,
                onDetect: (capture) {
                  final barcodes = capture.barcodes;
                  if (barcodes.isNotEmpty) {
                    final code = barcodes.first.rawValue ?? '';
                    Navigator.pop(context);
                    _handleBarcodeScanned(code);
                  }
                },
              ),
              Positioned(
                top: 40,
                left: 16,
                child: IconButton(
                  icon: const Icon(Icons.close, color: Colors.white, size: 28),
                  onPressed: () => Navigator.pop(context),
                ),
              ),
              const Center(
                child: Icon(Icons.qr_code_scanner, color: Colors.white38, size: 100),
              ),
            ],
          ),
        );
      },
    );
  }

  void _handleBarcodeScanned(String code) {
    setState(() {
      skuController.text = code;
    });
    final found = productBox.query(Product_.sku.equals(code)).build().find();
    if (found.isNotEmpty) {
      _fillFromProduct(found.first);
      FocusScope.of(context).unfocus();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Product ${found.first.name} found')),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('New product. Please enter details.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    print("✅ RecordEntryExitScreen loaded");

    return Scaffold(
      appBar: AppBar(
        title: const Text('Putaway'),
        backgroundColor: Colors.orange,
        centerTitle: true,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Card(
          elevation: 4,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Form(
              key: _formKey,
              child: Column(
                children: [
                  // 🔍 Autocomplete Product Name
                  Autocomplete<Product>(
                    optionsBuilder: (v) => _searchProducts(v.text),
                    displayStringForOption: (p) => p.name,
                    onSelected: _fillFromProduct,
                    fieldViewBuilder: (context, controller, focusNode, onSubmit) {
                      controller.text = nameController.text;
                      controller.addListener(() {
                        nameController.text = controller.text;
                      });
                      return TextFormField(
                        controller: controller,
                        focusNode: focusNode,
                        decoration: const InputDecoration(
                          labelText: 'Product Name',
                          prefixIcon: Icon(Icons.inventory, color: Colors.orange),
                          border: OutlineInputBorder(),
                        ),
                        validator: (v) => v == null || v.isEmpty ? 'Enter product name' : null,
                      );
                    },
                    optionsViewBuilder: (context, onSelected, options) => Align(
                      alignment: Alignment.topLeft,
                      child: Material(
                        elevation: 4,
                        borderRadius: BorderRadius.circular(8),
                        child: ListView(
                          shrinkWrap: true,
                          children: options
                              .map((p) => ListTile(
                            title: Text(p.name),
                            subtitle: Text('SKU: ${p.sku} • Qty: ${p.quantity}'),
                            onTap: () => onSelected(p),
                          ))
                              .toList(),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // 📷 SKU + Barcode Scanner
                  TextFormField(
                    controller: skuController,
                    decoration: InputDecoration(
                      labelText: 'SKU / Barcode',
                      prefixIcon: const Icon(Icons.confirmation_number, color: Colors.orange),
                      suffixIcon: IconButton(
                        icon: const Icon(Icons.qr_code_scanner, color: Colors.orange),
                        onPressed: _openScanner,
                      ),
                      border: const OutlineInputBorder(),
                    ),
                    validator: (v) => v == null || v.isEmpty ? 'Enter SKU' : null,
                  ),
                  const SizedBox(height: 16),

                  // 🧱 Shelf/Row/Level pickers
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      border: Border.all(color: Colors.orange.shade100),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Location',
                            style: TextStyle(fontWeight: FontWeight.bold, color: Colors.orange)),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(
                              child: DropdownButtonFormField<int>(
                                value: selectedShelf,
                                items: _buildDropdownItems(),
                                decoration: const InputDecoration(
                                  labelText: 'Shelf',
                                  border: OutlineInputBorder(),
                                ),
                                onChanged: (v) => setState(() => selectedShelf = v ?? 1),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: DropdownButtonFormField<int>(
                                value: selectedRow,
                                items: _buildDropdownItems(),
                                decoration: const InputDecoration(
                                  labelText: 'Row',
                                  border: OutlineInputBorder(),
                                ),
                                onChanged: (v) => setState(() => selectedRow = v ?? 1),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: DropdownButtonFormField<int>(
                                value: selectedLevel,
                                items: _buildDropdownItems(),
                                decoration: const InputDecoration(
                                  labelText: 'Level',
                                  border: OutlineInputBorder(),
                                ),
                                onChanged: (v) => setState(() => selectedLevel = v ?? 1),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Quantity
                  TextFormField(
                    controller: quantityController,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Quantity',
                      prefixIcon: Icon(Icons.format_list_numbered, color: Colors.orange),
                      border: OutlineInputBorder(),
                    ),
                    validator: (v) =>
                    v == null || int.tryParse(v) == null ? 'Enter valid quantity' : null,
                  ),
                  const SizedBox(height: 24),

                  // 🚀 Add / Remove buttons
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      ElevatedButton.icon(
                        onPressed: () {
                          isAddAction = true;
                          _submit();
                        },
                        icon: const Icon(Icons.add),
                        label: const Text('Add'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.green,
                          foregroundColor: Colors.white,
                          minimumSize: const Size(120, 45),
                        ),
                      ),
                      ElevatedButton.icon(
                        onPressed: () {
                          isAddAction = false;
                          _submit();
                        },
                        icon: const Icon(Icons.remove),
                        label: const Text('Remove'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.redAccent,
                          foregroundColor: Colors.white,
                          minimumSize: const Size(120, 45),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
