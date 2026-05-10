class House {
  final String id;
  final String title;
  final String description;
  final double price;
  final double distanceFromSea;
  final List<String> images;
  final String ownerId;
  final String ownerName;
  final String? ownerPhone;
  final String? ownerAddress;
  final String status;
  final Map<String, String>? dynamicFields;
  final int bedrooms;
  final bool hasAC;
  final String? adminName;
  final String? adminPhone;
  final String? adminEmail;
  final String? adminAddress;

  House({
    required this.id,
    required this.title,
    required this.description,
    required this.price,
    required this.distanceFromSea,
    required this.images,
    required this.ownerId,
    required this.ownerName,
    this.ownerPhone,
    this.ownerAddress,
    required this.status,
    this.dynamicFields,
    this.bedrooms = 1,
    this.hasAC = false,
    this.adminName,
    this.adminPhone,
    this.adminEmail,
    this.adminAddress,
  });

  factory House.fromJson(Map<String, dynamic> json) {
    return House(
      id: json['_id'],
      title: json['title'],
      description: json['description'],
      price: json['price'].toDouble(),
      distanceFromSea: json['distanceFromSea']?.toDouble() ?? 0.0,
      images: List<String>.from(json['images']),
      ownerId: json['ownerId'] != null
          ? (json['ownerId']['_id'] ?? json['ownerId']).toString()
          : '',
      ownerName: json['ownerId'] != null
          ? '${json['ownerId']['firstname']} ${json['ownerId']['lastname']}'
          : 'Unknown',
      ownerPhone: json['ownerId']?['phone'],
      ownerAddress: json['ownerId']?['address'],
      status: json['status'],
      dynamicFields: json['dynamicFields'] != null
          ? Map<String, String>.from(json['dynamicFields'])
          : null,
      bedrooms: json['bedrooms'] ?? 1,
      hasAC: json['hasAC'] ?? false,
      adminName: json['validatedBy'] != null
          ? '${json['validatedBy']['firstname']} ${json['validatedBy']['lastname']}'
          : null,
      adminPhone: json['validatedBy']?['phone'],
      adminEmail: json['validatedBy']?['email'],
      adminAddress: json['validatedBy']?['address'],
    );
  }
}
