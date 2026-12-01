typedef DocumentCenterSeat = ({String id, String title});
typedef DocumentCenterMemberProfile = ({
  String? name,
  String? role,
  List<String> roles,
  String? imageUrl,
});

class DocumentCenterOverview {
  const DocumentCenterOverview({
    this.total = 0,
    this.compliant = 0,
    this.nonCompliant = 0,
    this.pending = 0,
    this.members = const [],
  });

  final int total;
  final int compliant;
  final int nonCompliant;
  final int pending;
  final List<DocumentCenterMember> members;
}

class DocumentCenterMember {
  const DocumentCenterMember({
    required this.id,
    required this.name,
    required this.status,
    required this.nonCompliantCount,
    this.imageUrl,
  });

  final String id;
  final String name;
  final String status;
  final int nonCompliantCount;
  final String? imageUrl;
}

class DocumentCenterType {
  const DocumentCenterType({
    required this.id,
    required this.name,
    required this.hasExpiry,
    required this.allSeats,
    required this.seats,
  });

  final String id;
  final String name;
  final bool hasExpiry;
  final bool allSeats;
  final List<DocumentCenterSeat> seats;
}

class DocumentCenterVersion {
  const DocumentCenterVersion({
    required this.id,
    required this.name,
    required this.status,
    required this.url,
    this.description,
    this.expiryDate,
    this.createdAt,
    this.reason,
  });

  final String id;
  final String name;
  final String status;
  final String url;
  final String? description;
  final String? expiryDate;
  final String? createdAt;
  final String? reason;
}
