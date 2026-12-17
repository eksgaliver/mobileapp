import 'package:flutter_test/flutter_test.dart';
import 'package:stars/core/job_overview.dart';

void main() {
  test('parses relation job overview', () {
    final JobOverview overview = JobOverview.fromJson(<String, dynamic>{
      'kind': 'relation',
      'month': '2026-12',
      'employee': <String, dynamic>{
        'name': 'Relation Staff',
        'department': 'Marketing & Relation',
        'position': 'Staff Relation',
      },
      'relation': <String, dynamic>{
        'rows': <dynamic>[
          <String, dynamic>{
            'id': 'do-1',
            'doNumber': 'DO-001',
            'status': 'pending',
            'customer': 'Customer A',
            'units': 2,
          },
        ],
      },
    });

    expect(overview.kind, JobKind.relation);
    expect(overview.relationJobs, hasLength(1));
    expect(overview.relationJobs.first.units, 2);
    expect(overview.coordinatorUnits, isEmpty);
  });

  test('parses coordinator units and empty fallback', () {
    final JobOverview coordinator = JobOverview.fromJson(<String, dynamic>{
      'kind': 'coordinator',
      'coordinator': <String, dynamic>{
        'summary': <String, dynamic>{
          'units': 1,
          'withDriver': 1,
          'inputToday': 1,
          'tripsToday': 1,
        },
        'units': <dynamic>[
          <String, dynamic>{
            'id': 'unit-1',
            'plate': 'BH 1234 XY',
            'driver': 'Driver A',
            'latestStatus': 'KM',
            'latestKm': 320,
            'inputToday': true,
          },
        ],
      },
    });
    final JobOverview empty = JobOverview.fromJson(<String, dynamic>{
      'kind': 'other',
    });

    expect(coordinator.kind, JobKind.coordinator);
    expect(coordinator.coordinatorUnits.single.latestKm, 320);
    expect(coordinator.coordinatorSummary.tripsToday, 1);
    expect(empty.kind, JobKind.empty);
  });
}
