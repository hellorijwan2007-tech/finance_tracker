class BudgetModel {
  final String id;
  final String category;
  final double monthlyLimit;
  final String monthYear;

  BudgetModel({
    required this.id,
    required this.category,
    required this.monthlyLimit,
    required this.monthYear,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'category': category,
      'monthlyLimit': monthlyLimit,
      'monthYear': monthYear,
    };
  }

  factory BudgetModel.fromMap(Map<String, dynamic> map) {
    return BudgetModel(
      id: map['id'] as String,
      category: map['category'] as String,
      monthlyLimit: (map['monthlyLimit'] as num).toDouble(),
      monthYear: map['monthYear'] as String,
    );
  }

  BudgetModel copyWith({
    String? id,
    String? category,
    double? monthlyLimit,
    String? monthYear,
  }) {
    return BudgetModel(
      id: id ?? this.id,
      category: category ?? this.category,
      monthlyLimit: monthlyLimit ?? this.monthlyLimit,
      monthYear: monthYear ?? this.monthYear,
    );
  }
}
