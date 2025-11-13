import 'package:objectbox/objectbox.dart';

@Entity()
@Sync()
class Product {
  int id;
  String name;
  String sku;
  String locationShelves;
  String locationLevel;
  int quantity;
  String recordTime;

  Product({
    this.id = 0,
    required this.name,
    required this.sku,
    required this.locationShelves,
    required this.locationLevel,
    required this.quantity,
    required this.recordTime,
  });
}