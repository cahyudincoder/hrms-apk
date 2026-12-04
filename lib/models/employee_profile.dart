class EmployeeProfile {
  const EmployeeProfile({
    required this.name,
    required this.email,
    required this.employee,
  });

  final String name;
  final String email;
  final EmployeeDetails? employee;

  factory EmployeeProfile.fromJson(Map<String, dynamic> json) {
    final user = json['user'];
    final employeeData = json['employee'];

    if (user is! Map<String, dynamic>) {
      throw const FormatException('Data akun tidak ditemukan.');
    }
    if (employeeData != null && employeeData is! Map<String, dynamic>) {
      throw const FormatException('Data karyawan tidak valid.');
    }

    return EmployeeProfile(
      name: _stringValue(user['name']) ?? '-',
      email: _stringValue(user['email']) ?? '-',
      employee: employeeData == null
          ? null
          : EmployeeDetails.fromJson(employeeData as Map<String, dynamic>),
    );
  }

  static String? _stringValue(Object? value) => value?.toString();
}

class EmployeeDetails {
  const EmployeeDetails({
    required this.name,
    required this.nik,
    required this.gender,
    required this.department,
    required this.position,
    required this.phone,
    required this.photo,
  });

  final String? name;
  final String? nik;
  final String? gender;
  final String? department;
  final String? position;
  final String? phone;
  final String? photo;

  factory EmployeeDetails.fromJson(Map<String, dynamic> json) {
    return EmployeeDetails(
      name: _stringValue(json['name']),
      nik: _stringValue(json['nik']),
      gender: _stringValue(json['gender']),
      department: _stringValue(json['department']),
      position: _stringValue(json['position']),
      phone: _stringValue(json['phone']),
      photo: _stringValue(json['photo']),
    );
  }

  static String? _stringValue(Object? value) => value?.toString();
}
