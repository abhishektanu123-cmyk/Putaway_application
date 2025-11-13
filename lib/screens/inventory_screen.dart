import 'package:flutter/material.dart';
import '../objectbox_setup.dart';
import '../models.dart';
import 'product_detail_screen.dart';

class InventoryScreen extends StatefulWidget {
  const InventoryScreen({super.key});

  @override
  State<InventoryScreen> createState() => _InventoryScreenState();
}

class _InventoryScreenState extends State<InventoryScreen> {
  List<Product> products = [];

  void _loadMergedProducts() {
    final allProducts = productBox.getAll();

    // Group by SKU
    final Map<String, Product> merged = {};

    for (final p in allProducts) {
      if (merged.containsKey(p.sku)) {
        // Merge quantities and keep latest record time/location
        final existing = merged[p.sku]!;
        existing.quantity += p.quantity;
        if (DateTime.tryParse(p.recordTime)?.isAfter(DateTime.tryParse(existing.recordTime) ?? DateTime(0)) ?? false) {
          existing.locationShelves = p.locationShelves;
          existing.locationLevel = p.locationLevel;
          existing.recordTime = p.recordTime;
        }
      } else {
        // Clone the product to avoid modifying the ObjectBox instance
        merged[p.sku] = Product(
          id: p.id,
          name: p.name,
          sku: p.sku,
          locationShelves: p.locationShelves,
          locationLevel: p.locationLevel,
          quantity: p.quantity,
          recordTime: p.recordTime,
        );
      }
    }

    setState(() {
      products = merged.values.toList();
      products.sort((a, b) => a.name.compareTo(b.name));
    });
  }

  @override
  void initState() {
    super.initState();
    _loadMergedProducts();
  }

  @override
  Widget build(BuildContext context) {
    if (products.isEmpty) {
      return const Center(
        child: Text(
          'No products found',
          style: TextStyle(color: Colors.orange, fontSize: 16),
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: () async => _loadMergedProducts(),
      child: ListView.builder(
        itemCount: products.length,
        itemBuilder: (context, i) {
          final p = products[i];
          return Card(
            margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            elevation: 2,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
            child: ListTile(
              leading: const Icon(Icons.inventory_2, color: Colors.orange),
              title: Text(
                p.name,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              subtitle: Text(
                'SKU: ${p.sku}\nQty: ${p.quantity} | ${p.locationShelves}/${p.locationLevel}',
                style: const TextStyle(height: 1.4),
              ),
              trailing: const Icon(Icons.arrow_forward_ios, size: 16, color: Colors.grey),
              onTap: () async {
                await Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => ProductDetailScreen(product: p),
                  ),
                );
                _loadMergedProducts();
              },
            ),
          );
        },
      ),
    );
  }
}
