import 'package:material_ui/material_ui.dart';

import 'theme.dart';

/// An icon and colours for each built-in category (matched by its English name).
({IconData icon, Color color, Color background}) categoryLook(BuildContext context, String nameEn) {
  final c = context.nb;
  final (IconData icon, Color color, Color bg) = switch (nameEn) {
    'Food' => (Icons.restaurant_rounded, c.green, c.greenSoft),
    'Transport' => (Icons.directions_bus_rounded, c.amber, c.amberSoft),
    'Shopping' => (Icons.shopping_bag_rounded, c.coral, c.coralSoft),
    'Bills' => (Icons.lightbulb_rounded, c.coral, c.coralSoft),
    'Rent' => (Icons.home_rounded, c.blue, c.soft),
    'Health' => (Icons.favorite_rounded, c.coral, c.coralSoft),
    'Education' => (Icons.menu_book_rounded, c.blue, c.soft),
    'Entertainment' => (Icons.movie_rounded, c.amber, c.amberSoft),
    'Family' => (Icons.people_alt_rounded, c.green, c.greenSoft),
    'Salary' => (Icons.work_rounded, c.green, c.greenSoft),
    'Business' => (Icons.storefront_rounded, c.green, c.greenSoft),
    'Freelance' => (Icons.laptop_mac_rounded, c.green, c.greenSoft),
    'Gift' => (Icons.card_giftcard_rounded, c.green, c.greenSoft),
    'Other income' => (Icons.add_card_rounded, c.green, c.greenSoft),
    _ => (Icons.more_horiz_rounded, c.muted, c.soft),
  };
  return (icon: icon, color: color, background: bg);
}
