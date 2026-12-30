import 'package:flutter_test/flutter_test.dart';
import 'package:ExaHub/features/catalog/data/catalog_service.dart';
import 'package:ExaHub/features/catalog/models/catalog.dart';

void main() {
  test('filterHiddenExams hides restricted exam IDs without modifying visible items', () {
    const catalog = Catalog(
      faculties: [
        Faculty(
          id: 'fst',
          name: 'FST',
          departments: [
            Department(
              id: 'mi',
              name: 'MI',
              years: [
                YearLevel(
                  id: 'l1',
                  name: 'L1',
                  semesters: [
                    Semester(
                      id: 's1',
                      name: 'S1',
                      modules: [
                        Module(
                          id: 'algo',
                          name: 'Algo',
                          exams: [
                            ExamItem(
                              id: 'visible-1',
                              title: 'Visible Cours',
                              academicYear: '2025-2026',
                              category: 'Cours',
                              pdfUrl: 'https://example.com/1.pdf',
                              sizeKb: 100,
                            ),
                            ExamItem(
                              id: 'hidden-1',
                              title: 'Hidden Exam',
                              academicYear: '2025-2026',
                              category: 'TD',
                              pdfUrl: 'https://example.com/2.pdf',
                              sizeKb: 200,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
      ],
    );

    final filtered = filterHiddenExams(catalog, {'hidden-1'});
    final exams = filtered.faculties.first.departments.first.years.first.semesters.first.modules.first.exams;
    expect(exams.length, 1);
    expect(exams.first.id, 'visible-1');

    // Empty set returns identical reference fast-path.
    expect(identical(filterHiddenExams(catalog, const {}), catalog), isTrue);
  });
}
