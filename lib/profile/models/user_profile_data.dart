import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

@immutable
class UserProfileData {
  final String name;
  final String designation;
  final String email;
  final String empId;
  final String? photoUrl;
  final String phone;
  final String department;
  final String joiningDate;
  final String birthday;

  const UserProfileData({
    this.name = 'User',
    this.designation = '',
    this.email = 'N/A',
    this.empId = 'N/A',
    this.photoUrl,
    this.phone = 'N/A',
    this.department = '',
    this.joiningDate = 'N/A',
    this.birthday = 'N/A',
  });

  factory UserProfileData.fromFirestore(
    Map<String, dynamic>? data,
    User? fallbackUser,
  ) {
    if (data == null) {
      return UserProfileData(
        name: fallbackUser?.displayName?.trim().isNotEmpty == true
            ? fallbackUser!.displayName!.trim()
            : 'User',
        email: fallbackUser?.email ?? 'N/A',
        photoUrl: fallbackUser?.photoURL,
      );
    }

    final rawName =
        (data['Username'] ??
                data['username'] ??
                data['name'] ??
                data['fullName'] ??
                data['displayName'] ??
                data['employeeName'] ??
                data['Name'])
            ?.toString()
            .trim();

    final rawDesignation =
        (data['Designation'] ??
                data['designation'] ??
                data['role'] ??
                data['position'] ??
                data['title'])
            ?.toString()
            .trim();

    final rawDepartment =
        (data['Department'] ?? data['department'] ?? data['dept'])
            ?.toString()
            .trim();

    final rawEmail =
        (data['EmailAddress'] ??
                data['emailAddress'] ??
                data['email'] ??
                data['Email'] ??
                data['mail'])
            ?.toString()
            .trim();

    final rawPhone =
        (data['MobileNumber'] ??
                data['mobileNumber'] ??
                data['mobile'] ??
                data['phoneNumber'] ??
                data['phone'] ??
                data['Phone'])
            ?.toString()
            .trim();

    final rawEmpId =
        (data['empId'] ??
                data['employeeId'] ??
                data['EmpId'] ??
                data['employee_id'] ??
                data['id'])
            ?.toString()
            .trim();

    final dynamic rawJoiningDate =
        data['joiningDate'] ??
        data['JoiningDate'] ??
        data['joining_date'] ??
        data['joinDate'];

    final dynamic rawBirthday =
        data['birthday'] ??
        data['Birthday'] ??
        data['dateOfBirth'] ??
        data['dob'];

    final rawPhoto =
        (data['photoUrl'] ??
                data['photoURL'] ??
                data['profileImage'] ??
                data['profile_image'] ??
                data['profilePicture'] ??
                data['profile_picture'] ??
                data['profilePic'] ??
                data['profilePicUrl'] ??
                data['avatarPath'] ??
                data['avatarUrl'] ??
                data['avatar'] ??
                data['imageUrl'] ??
                data['image'] ??
                data['photo'])
            ?.toString()
            .trim();

    final effectivePhoto = (rawPhoto != null && rawPhoto.isNotEmpty)
        ? rawPhoto
        : fallbackUser?.photoURL;

    return UserProfileData(
      name: (rawName != null && rawName.isNotEmpty)
          ? rawName
          : (fallbackUser?.displayName?.trim().isNotEmpty == true
                ? fallbackUser!.displayName!.trim()
                : 'User'),
      designation:
          (rawDesignation != null &&
              rawDesignation.isNotEmpty &&
              rawDesignation != 'N/A')
          ? rawDesignation
          : '',
      email: (rawEmail != null && rawEmail.isNotEmpty)
          ? rawEmail
          : (fallbackUser?.email ?? 'N/A'),
      empId: (rawEmpId != null && rawEmpId.isNotEmpty) ? rawEmpId : 'N/A',
      phone: (rawPhone != null && rawPhone.isNotEmpty) ? rawPhone : 'N/A',
      department:
          (rawDepartment != null &&
              rawDepartment.isNotEmpty &&
              rawDepartment != 'N/A')
          ? rawDepartment
          : '',
      photoUrl: effectivePhoto,
      joiningDate: _formatDate(rawJoiningDate),
      birthday: _formatDate(rawBirthday),
    );
  }

  static String _formatDate(dynamic dateData) {
    if (dateData == null) return 'N/A';
    if (dateData is Timestamp) {
      final date = dateData.toDate();
      final day = date.day.toString().padLeft(2, '0');
      final month = date.month.toString().padLeft(2, '0');
      final year = date.year.toString();
      return '$day/$month/$year';
    }
    if (dateData is DateTime) {
      final day = dateData.day.toString().padLeft(2, '0');
      final month = dateData.month.toString().padLeft(2, '0');
      final year = dateData.year.toString();
      return '$day/$month/$year';
    }
    if (dateData is int) {
      final date = DateTime.fromMillisecondsSinceEpoch(dateData);
      final day = date.day.toString().padLeft(2, '0');
      final month = date.month.toString().padLeft(2, '0');
      final year = date.year.toString();
      return '$day/$month/$year';
    }
    if (dateData is String && dateData.trim().isNotEmpty) {
      final str = dateData.trim();
      final parsed = DateTime.tryParse(str);
      if (parsed != null) {
        final day = parsed.day.toString().padLeft(2, '0');
        final month = parsed.month.toString().padLeft(2, '0');
        final year = parsed.year.toString();
        return '$day/$month/$year';
      }
      return str;
    }
    return 'N/A';
  }

  factory UserProfileData.placeholder() {
    return const UserProfileData(
      name: 'User Full Name',
      designation: 'Designation Title',
      email: 'user.address@dotshot.com',
      empId: 'EMP-00000',
      phone: '+91 90000 00000',
      department: 'Technology Department',
      photoUrl: null,
      joiningDate: '01/01/2026',
      birthday: '15/08/1998',
    );
  }
}
