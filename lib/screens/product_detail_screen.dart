import 'package:flutter/material.dart';
import '../models.dart';
import '../objectbox_setup.dart';

class ProductDetailScreen extends StatefulWidget {
  final Product product;
  const ProductDetailScreen({super.key, required this.product});

  @override
  State<ProductDetailScreen> createState() => _ProductDetailScreenState();
}

class _ProductDetailScreenState extends State<ProductDetailScreen> {
  late TextEditingController nameController;
  late TextEditingController skuController;
  late TextEditingController quantityController;
  late TextEditingController shelfController;
  late TextEditingController levelController;
  bool isEditing = false;

  @override
  void initState() {
    super.initState();
    final p = widget.product;
    nameController = TextEditingController(text: p.name);
    skuController = TextEditingController(text: p.sku);
    quantityController = TextEditingController(text: p.quantity.toString());
    shelfController = TextEditingController(text: p.locationShelves);
    levelController = TextEditingController(text: p.locationLevel);
  }

  void _saveChanges() {
    final updated = Product(
      id: widget.product.id,
      name: nameController.text.trim(),
      sku: skuController.text.trim(),
      locationShelves: shelfController.text.trim(),
      locationLevel: levelController.text.trim(),
      quantity: int.tryParse(quantityController.text.trim()) ?? widget.product.quantity,
      recordTime: DateTime.now().toIso8601String(),
    );
    productBox.put(updated);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('✅ Product updated successfully'), backgroundColor: Colors.green),
    );
    setState(() => isEditing = false);
  }

  void _deleteProduct() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Product'),
        content: const Text('Are you sure you want to delete this product?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent),
            onPressed: () {
              productBox.remove(widget.product.id);
              Navigator.pop(context);
              Navigator.pop(context);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('🗑️ Product deleted'), backgroundColor: Colors.redAccent),
              );
            },
            child: const Text('Delete'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.product;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Product Details'),
        backgroundColor: Colors.orange,
        centerTitle: true,
        actions: [
          IconButton(
            icon: Icon(isEditing ? Icons.save : Icons.edit, color: Colors.white),
            onPressed: () {
              if (isEditing) {
                _saveChanges();
              } else {
                setState(() => isEditing = true);
              }
            },
          ),
          IconButton(
            icon: const Icon(Icons.delete, color: Colors.white),
            onPressed: _deleteProduct,
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Card(
          elevation: 4,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: ListView(
              children: [
                _buildField('Product Name', nameController, editable: isEditing),
                const SizedBox(height: 12),
                _buildField('SKU', skuController, editable: false),
                const SizedBox(height: 12),
                _buildField('Quantity', quantityController, editable: isEditing, type: TextInputType.number),
                const SizedBox(height: 12),
                _buildField('Shelf', shelfController, editable: isEditing),
                const SizedBox(height: 12),
                _buildField('Level', levelController, editable: isEditing),
                const SizedBox(height: 20),
                Text(
                  '📅 Last Updated: ${p.recordTime}',
                  style: const TextStyle(color: Colors.grey),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildField(String label, TextEditingController controller,
      {bool editable = false, TextInputType type = TextInputType.text}) {
    return TextField(
      controller: controller,
      keyboardType: type,
      enabled: editable,
      decoration: InputDecoration(
        labelText: label,
        border: const OutlineInputBorder(),
        labelStyle: const TextStyle(color: Colors.black87),
      ),
    );
  }
}
