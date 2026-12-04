class TrainingInvitation {
  const TrainingInvitation({required this.data});

  final Map<String, dynamic> data;

  int get id => _int(data['invitation_id'])!;
  String get name => _text(data['training_name']);
  String? get category => _nullableText(data['skill_type']);
  String? get date => _nullableText(data['tanggal']);
  String? get start => _nullableText(data['start']);
  String? get finish => _nullableText(data['finish']);
  int? get participantId => _int(data['participant_id']);
  int? get eventAttendanceId => _int(data['event_attendance_id']);
  int? get testId => _int(data['id_test']);
  num? get preTest => num.tryParse(data['free_test']?.toString() ?? '');
  num? get postTest => num.tryParse(data['post_test']?.toString() ?? '');
  bool get passed => data['grade_status']?.toString() == '1';
  bool get attended => participantId != null;

  factory TrainingInvitation.fromJson(Map<String, dynamic> data) {
    if (_int(data['invitation_id']) == null ||
        _text(data['training_name']).isEmpty) {
      throw const FormatException('Data undangan training tidak valid.');
    }
    return TrainingInvitation(data: data);
  }
}

class TrainingDetail {
  const TrainingDetail({
    required this.training,
    required this.participant,
    required this.materialsUnlocked,
    required this.test,
    required this.documents,
    required this.assignments,
  });

  final Map<String, dynamic> training;
  final Map<String, dynamic> participant;
  final bool materialsUnlocked;
  final Map<String, dynamic>? test;
  final List<Map<String, dynamic>> documents;
  final List<Map<String, dynamic>> assignments;

  int get participantId => _int(participant['id'])!;
  String get name => _text(training['training_name']);
  num? get preTest => num.tryParse(participant['free_test']?.toString() ?? '');
  num? get postTest =>
      num.tryParse(participant['post_test']?.toString() ?? '');
  bool get passed => participant['grade_status']?.toString() == '1';

  factory TrainingDetail.fromJson(Map<String, dynamic> json) {
    final training = json['training'];
    final participant = json['participant'];
    final test = json['test'];
    final documents = json['documents'];
    final assignments = json['assignments'];
    if (training is! Map<String, dynamic> ||
        participant is! Map<String, dynamic> ||
        documents is! List ||
        assignments is! List ||
        (test != null && test is! Map<String, dynamic>)) {
      throw const FormatException('Detail training tidak valid.');
    }
    return TrainingDetail(
      training: training,
      participant: participant,
      materialsUnlocked: json['materials_unlocked'] == true,
      test: test as Map<String, dynamic>?,
      documents: _maps(documents, 'Dokumen training'),
      assignments: _maps(assignments, 'Assignment training'),
    );
  }
}

class TrainingQuestion {
  const TrainingQuestion({required this.data});

  final Map<String, dynamic> data;

  int get id => _int(data['id'])!;
  String get index => _text(data['index_question']);
  String get question => _text(data['question']);
  String get optionA => _text(data['option_a']);
  String get optionB => _text(data['option_b']);
  String get optionC => _text(data['option_c']);
  String get optionD => _text(data['option_d']);
  String? get currentAnswer => _nullableText(data['answer_actual']);

  factory TrainingQuestion.fromJson(Map<String, dynamic> data) {
    if (_int(data['id']) == null) {
      throw const FormatException('Soal training tidak valid.');
    }
    return TrainingQuestion(data: data);
  }
}

class TrainingTest {
  const TrainingTest({required this.data, required this.questions});

  final Map<String, dynamic> data;
  final List<TrainingQuestion> questions;

  String get name => _text(data['test_name']);
  int? get minutes => _int(data['minutes']);
  num? get passingGrade =>
      num.tryParse(data['passing_grade']?.toString() ?? '');

  factory TrainingTest.fromJson(Map<String, dynamic> json) {
    final test = json['test'];
    final questions = json['questions'];
    if (test is! Map<String, dynamic> || questions is! List) {
      throw const FormatException('Data test training tidak valid.');
    }
    return TrainingTest(
      data: test,
      questions: questions
          .map((question) {
            if (question is! Map<String, dynamic>) {
              throw const FormatException('Data soal training tidak valid.');
            }
            return TrainingQuestion.fromJson(question);
          })
          .toList(growable: false),
    );
  }
}

String _text(Object? value) => value?.toString().trim() ?? '';
String? _nullableText(Object? value) {
  final result = _text(value);
  return result.isEmpty ? null : result;
}

int? _int(Object? value) => int.tryParse(value?.toString() ?? '');

List<Map<String, dynamic>> _maps(List values, String message) {
  return values
      .map((value) {
        if (value is! Map<String, dynamic>) {
          throw FormatException('$message tidak valid.');
        }
        return value;
      })
      .toList(growable: false);
}
