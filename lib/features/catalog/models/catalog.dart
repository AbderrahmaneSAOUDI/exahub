class Catalog {
  const Catalog({required this.faculties});
  final List<Faculty> faculties;

  factory Catalog.fromJson(Map<String, dynamic> json) => Catalog(
    faculties: (json['faculties'] as List<dynamic>)
        .map((e) => Faculty.fromJson(e as Map<String, dynamic>))
        .toList(growable: false),
  );

  Map<String, dynamic> toJson() => {
    'faculties': faculties.map((e) => e.toJson()).toList(),
  };
}

class Faculty {
  const Faculty({
    required this.id,
    required this.name,
    required this.departments,
  });
  final String id;
  final String name;
  final List<Department> departments;

  factory Faculty.fromJson(Map<String, dynamic> json) => Faculty(
    id: json['id'] as String,
    name: json['name'] as String,
    departments: (json['departments'] as List<dynamic>)
        .map((e) => Department.fromJson(e as Map<String, dynamic>))
        .toList(growable: false),
  );
  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'departments': departments.map((e) => e.toJson()).toList(),
  };
}

class Department {
  const Department({required this.id, required this.name, required this.years});
  final String id;
  final String name;
  final List<YearLevel> years;

  factory Department.fromJson(Map<String, dynamic> json) => Department(
    id: json['id'] as String,
    name: json['name'] as String,
    years: (json['years'] as List<dynamic>)
        .map((e) => YearLevel.fromJson(e as Map<String, dynamic>))
        .toList(growable: false),
  );
  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'years': years.map((e) => e.toJson()).toList(),
  };
}

class YearLevel {
  const YearLevel({
    required this.id,
    required this.name,
    required this.semesters,
  });
  final String id;
  final String name;
  final List<Semester> semesters;

  factory YearLevel.fromJson(Map<String, dynamic> json) => YearLevel(
    id: json['id'] as String,
    name: json['name'] as String,
    semesters: (json['semesters'] as List<dynamic>)
        .map((e) => Semester.fromJson(e as Map<String, dynamic>))
        .toList(growable: false),
  );
  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'semesters': semesters.map((e) => e.toJson()).toList(),
  };
}

class Semester {
  const Semester({required this.id, required this.name, required this.modules});
  final String id;
  final String name;
  final List<Module> modules;

  factory Semester.fromJson(Map<String, dynamic> json) => Semester(
    id: json['id'] as String,
    name: json['name'] as String,
    modules: (json['modules'] as List<dynamic>)
        .map((e) => Module.fromJson(e as Map<String, dynamic>))
        .toList(growable: false),
  );
  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'modules': modules.map((e) => e.toJson()).toList(),
  };
}

class Module {
  const Module({required this.id, required this.name, required this.exams});
  final String id;
  final String name;
  final List<ExamItem> exams;

  factory Module.fromJson(Map<String, dynamic> json) => Module(
    id: json['id'] as String,
    name: json['name'] as String,
    exams: (json['exams'] as List<dynamic>)
        .map((e) => ExamItem.fromJson(e as Map<String, dynamic>))
        .toList(growable: false),
  );
  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'exams': exams.map((e) => e.toJson()).toList(),
  };
}

class ExamItem {
  const ExamItem({
    required this.id,
    required this.title,
    required this.academicYear,
    required this.category,
    required this.pdfUrl,
    required this.sizeKb,
    this.solutionUrl,
    this.solutionSizeKb,
  });
  final String id;
  final String title;
  final String academicYear;
  final String category;
  final String pdfUrl;
  final int sizeKb;
  final String? solutionUrl;
  final int? solutionSizeKb;

  factory ExamItem.fromJson(Map<String, dynamic> json) {
    final category = json['category'] as String;
    if (!const {'Cours', 'TD', 'TP'}.contains(category)) {
      throw FormatException('Unsupported category: $category');
    }
    final sizeKb = _parseSizeKb(json['sizeKb'], field: 'sizeKb');
    final rawSolutionSize = json['solutionSizeKb'];
    final solutionSizeKb = rawSolutionSize == null
        ? null
        : _parseSizeKb(rawSolutionSize, field: 'solutionSizeKb');
    return ExamItem(
      id: json['id'] as String,
      title: json['title'] as String,
      academicYear: json['academicYear'] as String,
      category: category,
      pdfUrl: json['pdfUrl'] as String,
      sizeKb: sizeKb,
      solutionUrl: json['solutionUrl'] as String?,
      solutionSizeKb: solutionSizeKb,
    );
  }
  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'academicYear': academicYear,
    'category': category,
    'pdfUrl': pdfUrl,
    'sizeKb': sizeKb,
    'solutionUrl': solutionUrl,
    'solutionSizeKb': solutionSizeKb,
  };
}

int _parseSizeKb(Object? raw, {required String field}) {
  if (raw is int && raw >= 0) return raw;
  if (raw is num && raw.isFinite && raw >= 0) return raw.ceil();
  throw FormatException('Invalid $field value: $raw');
}
