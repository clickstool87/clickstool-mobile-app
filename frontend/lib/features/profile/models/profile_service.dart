class ProfileService {
  const ProfileService({
    required this.name,
    required this.price,
    required this.status,
    required this.icon,
    required this.statusColor,
  });

  final String name;
  final String price;
  final String status;
  final String icon;
  final int statusColor;

  factory ProfileService.fromJson(Map<String, dynamic> json) => ProfileService(
    name: json['name'] as String,
    price: json['price'] as String,
    status: json['status'] as String,
    icon: json['icon'] as String? ?? '•',
    statusColor: json['status_color'] as int? ?? 0xFF37B980,
  );
}

const demoProfileServices = [
  ProfileService(
    name: 'Logo & Brand Identity',
    price: '\$250',
    status: 'In Progress',
    icon: '✦',
    statusColor: 0xFFFFA62B,
  ),
  ProfileService(
    name: 'Web Design & Dev',
    price: '\$800',
    status: 'Active',
    icon: '◈',
    statusColor: 0xFF37B980,
  ),
  ProfileService(
    name: 'Social Media Design',
    price: '\$150',
    status: 'Active',
    icon: '◎',
    statusColor: 0xFF37B980,
  ),
  ProfileService(
    name: 'Video Editing',
    price: '\$300',
    status: 'Pending',
    icon: '▶',
    statusColor: 0xFF9B91AB,
  ),
];
