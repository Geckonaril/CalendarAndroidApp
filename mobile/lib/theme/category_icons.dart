import 'package:flutter/material.dart';

/// Kategori simgeleri: API'de saklanan anahtar → simge.
/// Yeni simge eklemek için bu listeye bir satır eklemek yeterlidir.
const Map<String, IconData> categoryIcons = {
  'work': Icons.work_rounded,
  'school': Icons.school_rounded,
  'groups': Icons.groups_rounded,
  'home': Icons.home_rounded,
  'celebration': Icons.celebration_rounded,
  'cake': Icons.cake_rounded,
  'health': Icons.monitor_heart_rounded,
  'fitness': Icons.fitness_center_rounded,
  'flight': Icons.flight_rounded,
  'payments': Icons.payments_rounded,
  'label': Icons.label_rounded,
  'star': Icons.star_rounded,
  'palette': Icons.palette_rounded,
  'music': Icons.music_note_rounded,
  'book': Icons.menu_book_rounded,
  'movie': Icons.movie_rounded,
  'game': Icons.sports_esports_rounded,
  'restaurant': Icons.restaurant_rounded,
  'coffee': Icons.local_cafe_rounded,
  'shopping': Icons.shopping_bag_rounded,
  'car': Icons.directions_car_rounded,
  'pets': Icons.pets_rounded,
  'code': Icons.code_rounded,
  'phone': Icons.call_rounded,
};

IconData categoryIcon(String? key) => categoryIcons[key] ?? Icons.label_rounded;
