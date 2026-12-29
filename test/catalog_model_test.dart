import 'dart:convert';

import 'package:ExaHub/features/catalog/models/catalog.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('round trips multiple catalog hierarchies and document categories', () {
    final catalog = Catalog.fromJson(
      jsonDecode(
        jsonEncode({
          'faculties': [
            _faculty(
              'engineering',
              'Engineering',
              'civil',
              'Civil Engineering',
            ),
            _faculty('arts', 'Arts', 'history', 'History'),
          ],
        }),
      ) as Map<String, dynamic>,
    );

    expect(catalog.faculties.map((faculty) => faculty.id), [
      'engineering',
      'arts',
    ]);
    expect(catalog.faculties[0].departments.single.years.single.id, 'L1');
    expect(
      catalog
          .faculties[0]
          .departments
          .single
          .years
          .single
          .semesters
          .single
          .modules
          .single
          .exams
          .map((document) => document.category),
      ['Cours', 'TD', 'TP'],
    );
    expect(Catalog.fromJson(catalog.toJson()).toJson(), catalog.toJson());
  });

  test('rejects malformed hierarchy data and unsupported categories', () {
    expect(
      () => Catalog.fromJson({'faculties': 'not-a-list'}),
      throwsA(isA<TypeError>()),
    );
    final json = _faculty('science', 'Science', 'math', 'Mathematics');
    final exam = json['departments'] as List<dynamic>;
    final years =
        (exam.first as Map<String, dynamic>)['years'] as List<dynamic>;
    final semesters =
        (years.first as Map<String, dynamic>)['semesters'] as List<dynamic>;
    final modules =
        (semesters.first as Map<String, dynamic>)['modules'] as List<dynamic>;
    final exams =
        (modules.first as Map<String, dynamic>)['exams'] as List<dynamic>;
    (exams.first as Map<String, dynamic>)['category'] = 'Exam';
    expect(
      () => Catalog.fromJson({
        'faculties': [json],
      }),
      throwsA(isA<FormatException>()),
    );
  });
}

Map<String, dynamic> _faculty(
  String facultyId,
  String facultyName,
  String departmentId,
  String departmentName,
) => {
  'id': facultyId,
  'name': facultyName,
  'departments': [
    {
      'id': departmentId,
      'name': departmentName,
      'years': [
        {
          'id': 'L1',
          'name': 'First year',
          'semesters': [
            {
              'id': 'S1',
              'name': 'Semester 1',
              'modules': [
                {
                  'id': 'module-1',
                  'name': 'Foundations',
                  'exams': [
                    for (final category in ['Cours', 'TD', 'TP'])
                      {
                        'id': 'doc-${category.toLowerCase()}',
                        'title': '$category document',
                        'academicYear': '2025-2026',
                        'category': category,
                        'pdfUrl': 'https://example.invalid/$category.pdf',
                        'sizeKb': 12,
                        if (category == 'Cours')
                          'solutionUrl': 'https://example.invalid/solution.pdf',
                      },
                  ],
                },
              ],
            },
          ],
        },
      ],
    },
  ],
};
