import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hrms_apk/api_service.dart';
import 'package:image/image.dart' as img;
import 'package:hrms_apk/models/attendance_record.dart';
import 'package:hrms_apk/models/employee_profile.dart';
import 'package:hrms_apk/models/employee_record.dart';
import 'package:hrms_apk/models/inside_checktime_record.dart';
import 'package:hrms_apk/models/pay_slip.dart';
import 'package:hrms_apk/models/performance.dart';
import 'package:hrms_apk/models/skd.dart';
import 'package:hrms_apk/models/training.dart';
import 'package:hrms_apk/screens/login_screen.dart';
import 'package:hrms_apk/screens/performance_screen.dart';
import 'package:hrms_apk/screens/slip_list_screen.dart';
import 'package:hrms_apk/utils/portrait_photo.dart';
import 'package:hrms_apk/utils/skd_date.dart';

void main() {
  test('parses the HRMS profile response', () {
    final profile = EmployeeProfile.fromJson({
      'user': {'name': 'Ayu', 'email': 'ayu@example.com'},
      'employee': {
        'name': 'Ayu Kurnia',
        'nik': '1001',
        'gender': 'Perempuan',
        'department': 'HR',
        'position': 'Staff',
        'phone': '08123456789',
        'photo': 'data:image/jpeg;base64,dGVzdA==',
      },
    });

    expect(profile.email, 'ayu@example.com');
    expect(profile.employee?.name, 'Ayu Kurnia');
    expect(profile.employee?.department, 'HR');
    expect(profile.employee?.photo, 'data:image/jpeg;base64,dGVzdA==');
  });

  test('parses attendance history and next action', () {
    final summary = AttendanceSummary.fromJson({
      'next_action': 'checkout',
      'records': [
        {
          'id': 42,
          'checktime': '2026-10-31 08:15:00',
          'status_checktime': 'checkin',
          'status_kerja': 'WFO',
          'latitut': '-6.2',
          'longitut': '106.8',
        },
      ],
    });

    expect(summary.nextAction, 'checkout');
    expect(summary.records.single.statusChecktime, 'checkin');
    expect(summary.records.single.statusKerja, 'WFO');
  });

  test('parses employee record responses', () {
    final collection = EmployeeRecordCollection.fromJson({
      'employee': {
        'name': 'Ayu Kurnia',
        'nik': '1001',
        'current_leave_id': '42494',
        'current_leave_outstanding': '8',
      },
      'records': [
        {'id': 7, 'periode': '2026-10', 'present_rate': '98.50'},
      ],
    });

    expect(collection.employeeName, 'Ayu Kurnia');
    expect(collection.nik, '1001');
    expect(collection.currentLeaveId, 42494);
    expect(collection.currentLeaveOutstanding, 8);
    expect(collection.records.single['periode'], '2026-10');
    expect(collection.records.single['present_rate'], '98.50');
  });

  test('parses training activity invitations', () {
    final invitation = TrainingInvitation.fromJson({
      'invitation_id': 9,
      'training_name': 'K3 Dasar',
      'skill_type': 'Safety',
      'tanggal': '2026-12-01',
      'start': '08:00:00',
      'finish': '10:00:00',
      'participant_id': 18,
      'free_test': 80,
      'post_test': 90,
      'grade_status': 1,
      'event_attendance_id': 27,
    });

    expect(invitation.id, 9);
    expect(invitation.name, 'K3 Dasar');
    expect(invitation.attended, isTrue);
    expect(invitation.passed, isTrue);
    expect(invitation.eventAttendanceId, 27);
  });

  test('parses Inside Checktime records', () {
    final result = InsideChecktimeCollection.fromJson({
      'employee_name': 'Ayu Kurnia',
      'badgenumber': '000001234',
      'records': [
        {
          'id': 42,
          'userid': 12,
          'name': 'Ayu Kurnia',
          'badgenumber': '000001234',
          'checktime': '2026-10-31 08:15:00',
          'checktype': 'I',
          'WorkCode': '0',
          'sensorid': '1',
          'captured_date': '2026-10-31 08:15:01',
        },
      ],
    });

    expect(result.employeeName, 'Ayu Kurnia');
    expect(result.badgeNumber, '000001234');
    expect(result.records.single.checktype, 'I');
    expect(result.records.single.checktime, DateTime(2026, 10, 31, 8, 15));
  });

  test('parses SKD options and upload response', () {
    final options = SkdOptions.fromJson({
      'employee': {'name': 'Ayu Kurnia', 'nik': '1001', 'department': 'HR'},
      'diagnoses': ['Flu', 'OTHER'],
      'records': [
        {
          'id': 42,
          'start_leave': '2026-10-31',
          'finish_leave': '2026-11-01',
          'diagnosa': 'Flu',
          'status': '0',
          'status_legalized': '0',
          'upload_time': '2026-10-31 09:00:00',
          'has_photo': true,
        },
      ],
    });
    final result = SkdUploadResult.fromJson({
      'message': 'Berhasil mengunggah SKD.',
      'record': {'id': 42},
    });

    expect(options.employeeName, 'Ayu Kurnia');
    expect(options.nik, '1001');
    expect(options.diagnoses, ['Flu', 'OTHER']);
    expect(options.records.single.id, 42);
    expect(options.records.single.startDate, DateTime(2026, 10, 31));
    expect(options.records.single.finishDate, DateTime(2026, 11, 1));
    expect(options.records.single.status, 0);
    expect(options.records.single.statusLegalized, 0);
    expect(options.records.single.canDelete, isTrue);
    expect(options.records.single.hasPhoto, isTrue);
    expect(result.message, 'Berhasil mengunggah SKD.');
  });

  test('only SKD records that are not legalized can be deleted', () {
    final record = SkdRecord.fromJson({
      'id': 42,
      'start_leave': '2026-10-31',
      'status': '1',
      'status_legalized': '1',
    });

    expect(record.canDelete, isFalse);
  });

  test('parses current and previous salary slip summaries', () {
    final slips = PaySlipCollection.fromJson({
      'current': [
        {
          'id': 42,
          'period': '2026-10',
          'earnings': 5000000,
          'deductions': 500000,
        },
      ],
      'previous': [
        {
          'id': 41,
          'period': '2026-09',
          'earnings': '4800000',
          'deductions': '400000',
        },
      ],
    });

    expect(slips.current.single.received, 4500000);
    expect(slips.previous.single.received, 4400000);
    expect(slips.current.single.source, 'current');
    expect(slips.previous.single.source, 'previous');
  });

  test('ApiException exposes its message as its string value', () {
    const error = ApiException('Slip tidak ditemukan.', statusCode: 404);

    expect(error.toString(), 'Slip tidak ditemukan.');
  });

  test('parses overtime slip category and received amount', () {
    final slips = PaySlipCollection.fromJson({
      'current': [
        {
          'id': 12,
          'period': '2026-10',
          'category': 'Overtime',
          'start_date': '2026-09-25',
          'end_date': '2026-10-24',
          'earnings': 1000000,
          'deductions': 100000,
          'received': 900000,
          'rapel': 50000,
        },
      ],
      'previous': [],
    });

    expect(slips.current.single.category, 'Overtime');
    expect(slips.current.single.startDate, '2026-09-25');
    expect(slips.current.single.received, 900000);
    expect(slips.current.single.rapel, 50000);
  });

  test(
    'resizes attendance selfies without cropping the original aspect ratio',
    () {
      final landscape = img.encodeJpg(img.Image(width: 1600, height: 900));
      final resized = img.decodeImage(resizeJpegForUpload(landscape));

      expect(resized?.width, 1024);
      expect(resized?.height, 576);
    },
  );

  test('compresses SKD camera photos below the upload size limit', () {
    final photo = img.encodeJpg(img.Image(width: 1600, height: 1200));
    final compressed = compressJpegForUpload(photo);

    expect(compressed.lengthInBytes, lessThanOrEqualTo(600 * 1024));
    expect(img.decodeImage(compressed), isNotNull);
  });

  test(
    'opens the SKD date picker on a selectable day when today is Sunday',
    () {
      final initialDate = skdDatePickerInitialDate(
        DateTime(2026, 11, 8),
        firstDate: DateTime(2000),
        lastDate: DateTime(2100),
      );

      expect(initialDate, DateTime(2026, 11, 7));
      expect(initialDate.weekday, isNot(DateTime.sunday));
    },
  );

  testWidgets('shows the HRMS login form', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: LoginScreen(
          loading: false,
          error: null,
          onLogin: (login, password) async {},
          onRetry: () async {},
        ),
      ),
    );

    expect(find.text('HRMS Mobile'), findsOneWidget);
    expect(find.bySemanticsLabel('Logo HRMS'), findsOneWidget);
    expect(find.text('Email atau NIK'), findsOneWidget);
    expect(find.text('Password'), findsOneWidget);
    expect(find.text('Masuk'), findsOneWidget);
  });

  testWidgets('accepts a NIK as the login identifier', (tester) async {
    String? submittedLogin;
    await tester.pumpWidget(
      MaterialApp(
        home: LoginScreen(
          loading: false,
          error: null,
          onLogin: (login, password) async {
            submittedLogin = login;
          },
          onRetry: () async {},
        ),
      ),
    );

    await tester.enterText(find.byType(TextFormField).at(0), '001234');
    await tester.enterText(find.byType(TextFormField).at(1), 'password');
    await tester.tap(find.text('Masuk'));
    await tester.pump();

    expect(submittedLogin, '001234');
  });

  testWidgets('shows the slip API error message', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: SlipListScreen(
          title: 'Overtime Slip',
          icon: Icons.more_time,
          loadSlips: () async {
            throw const ApiException('Data overtime tidak ditemukan.');
          },
          downloadPdf: (_) async {},
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Data overtime tidak ditemukan.'), findsOneWidget);
    expect(find.text('Instance of ApiException'), findsNothing);
  });

  test('parses performance periods and detail responses', () {
    final collection = PerformanceCollection.fromJson({
      'employee': {
        'name': 'KARYAWAN SATU',
        'nik': '0002',
        'dept_code': 'ICT',
        'position_name': 'Staff',
        'leader_name': 'ATASAN',
      },
      'records': [
        {
          'id_performance': 102,
          'periode': 2026,
          'dept_code': 'ICT',
          'position_name': 'Staff',
          'leader_name': 'ATASAN',
          'masa_kerja_member': 38,
          'has_recap': true,
          'triwulan2': 90,
          'grade2': 'A',
          'triwulan4': 80,
          'grade4': 'B',
          'average': 85,
          'grade': 'B',
          'updated_at': '2026-12-01 10:00:00',
        },
      ],
    });

    expect(collection.employeeName, 'KARYAWAN SATU');
    expect(collection.records.single.periode, 2026);
    expect(collection.records.single.masaKerjaLabel, '3 Tahun 2 Bulan');
    expect(collection.records.single.triwulan2, 90.0);

    final detail = PerformanceDetail.fromJson({
      'id_performance': 102,
      'periode': 2026,
      'triwulan': 2,
      'triwulan_label': 'Jan-Jun',
      'employee': {
        'name': 'KARYAWAN SATU',
        'nik': '0002',
        'dept_code': 'ICT',
        'position_name': 'Staff',
      },
      'columns': [
        {
          'label': 'Direct Leader',
          'source': 'performance',
          'total': 80,
          'grade': 'B',
          'weight': 1,
          'weight_percentage': 100,
          'weighted_total': 80,
          'active': true,
          'missing_category': false,
        },
      ],
      'aspects': [
        {
          'id_aspek': 1,
          'nama_aspek': 'Disiplin',
          'cells': [
            [
              {'value': 80, 'grade': 'B'},
            ],
          ],
        },
      ],
      'summary': {
        'has_recap': true,
        'weight_total': 1,
        'grand_weighted_total': 80,
        'grand_weighted_grade': 'B',
        'incomplete_weighted_total': false,
      },
    });

    expect(detail.triwulanLabel, 'Jan-Jun');
    expect(detail.columns.single.label, 'Direct Leader');
    expect(detail.aspects.single.namaAspek, 'Disiplin');
    expect(detail.summary.grandWeightedTotal, 80.0);
  });

  testWidgets('navigates from Performance list to separate detail page', (
    tester,
  ) async {
    final api = _FakePerformanceApiService();
    await tester.pumpWidget(
      MaterialApp(home: PerformanceScreen(api: api)),
    );
    await tester.pumpAndSettle();

    expect(find.text('Periode 2026'), findsOneWidget);
    expect(find.text('Periode 2025'), findsOneWidget);
    expect(find.text('90.00'), findsOneWidget);

    await tester.tap(find.text('Detail').first);
    await tester.pumpAndSettle();

    expect(find.text('Detail Jan-Jun 2026'), findsOneWidget);
    expect(find.text('Disiplin'), findsOneWidget);
    expect(find.text('Direct Leader'), findsOneWidget);
    expect(find.text('Total Jumlah × Bobot: '), findsOneWidget);
  });
}

class _FakePerformanceApiService extends ApiService {
  @override
  Future<PerformanceCollection> performances() async {
    return const PerformanceCollection(
      employeeName: 'KARYAWAN SATU',
      nik: '0002',
      deptCode: 'ICT',
      positionName: 'Staff',
      leaderName: 'ATASAN',
      records: [
        PerformancePeriodRecord(
          idPerformance: 102,
          periode: 2026,
          deptCode: 'ICT',
          positionName: 'Staff',
          leaderName: 'ATASAN',
          masaKerjaMember: 38,
          hasRecap: true,
          triwulan2: 90,
          grade2: 'A',
          triwulan4: 80,
          grade4: 'B',
          average: 85,
          grade: 'B',
          updatedAt: null,
        ),
        PerformancePeriodRecord(
          idPerformance: 101,
          periode: 2025,
          deptCode: 'ICT',
          positionName: 'Staff',
          leaderName: 'ATASAN',
          masaKerjaMember: 26,
          hasRecap: false,
          triwulan2: null,
          grade2: null,
          triwulan4: null,
          grade4: null,
          average: null,
          grade: null,
          updatedAt: null,
        ),
      ],
    );
  }

  @override
  Future<PerformanceDetail> performanceDetail(
    int performanceId,
    int triwulan,
  ) async {
    return PerformanceDetail(
      idPerformance: performanceId,
      periode: 2026,
      triwulan: triwulan,
      triwulanLabel: triwulan == 2 ? 'Jan-Jun' : 'Jul-Dec',
      employeeName: 'KARYAWAN SATU',
      nik: '0002',
      deptCode: 'ICT',
      positionName: 'Staff',
      columns: const [
        PerformanceDetailColumn(
          label: 'Direct Leader',
          source: 'performance',
          total: 90,
          grade: 'A',
          weight: 1,
          weightPercentage: 100,
          weightedTotal: 90,
          active: true,
          missingCategory: false,
        ),
      ],
      aspects: const [
        PerformanceDetailAspect(
          idAspek: 1,
          namaAspek: 'Disiplin',
          cells: [
            [PerformanceScoreCell(value: 90, grade: 'A')],
          ],
        ),
      ],
      summary: const PerformanceDetailSummary(
        hasRecap: true,
        weightTotal: 1,
        grandWeightedTotal: 90,
        grandWeightedGrade: 'A',
        incompleteWeightedTotal: false,
      ),
    );
  }
}
