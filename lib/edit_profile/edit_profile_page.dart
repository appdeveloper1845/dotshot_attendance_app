import 'dart:convert';
import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/material.dart';
import 'package:image_cropper/image_cropper.dart';
import 'package:image_picker/image_picker.dart';
import 'package:skeletonizer/skeletonizer.dart';

import '../common_widget/app_date_scroll_picker.dart';
import '../core/constants/app_colors.dart';
import '../core/theme/app_theme.dart';
import '../core/utils/ui_helpers.dart';
import '../core/utils/validators.dart';
import '../core/widgets/app_button.dart';
import '../profile/controllers/profile_controller.dart';
import '../services/notification_service.dart';
import 'sheets/image_source_bottom_sheet.dart';
import 'widgets/profile_avatar_selector.dart';
import 'widgets/profile_form_fields.dart';

export 'sheets/image_source_bottom_sheet.dart';
export 'widgets/profile_avatar_selector.dart';
export 'widgets/profile_form_fields.dart';

class EditProfilePage extends StatefulWidget {
  const EditProfilePage({super.key});

  @override
  State<EditProfilePage> createState() => _EditProfilePageState();
}

class _EditProfilePageState extends State<EditProfilePage> {
  User? get user =>
      Firebase.apps.isNotEmpty ? FirebaseAuth.instance.currentUser : null;
  final _formKey = GlobalKey<FormState>();

  late TextEditingController _nameController;
  late TextEditingController _emailController;
  late TextEditingController _phoneController;

  String? _selectedDepartment;
  String? _selectedDesignation;

  File? _selectedImage;
  String? _currentPhotoUrl;
  final ImagePicker _picker = ImagePicker();
  DateTime _joiningDate = DateTime.now();
  bool _hasJoiningDateFromFirestore = false;
  DateTime? _birthdayDate;
  bool _isBirthdayLocked = false;

  bool _isLoading = true;
  bool _isSaving = false;

  final List<String> _departments = [
    'Development',
    'Design',
    'Marketing',
    'Management',
    'Human Resources',
    'Finance',
    'Sales',
    'IT Support',
    'Quality Assurance',
    'Operations',
    'Customer Support',
    'Administration',
    'Research & Development',
    'Business Development',
    'Creative & Media',
    'Video Production',
  ];

  final List<String> _designations = [
    'Flutter Developer',
    'Android Developer',
    'iOS Developer',
    'Web Developer',
    'Backend Developer',
    'Full Stack Developer',
    'Software Engineer',
    'UI/UX Designer',
    'Graphic Designer',
    'Product Designer',
    'Video Editor',
    'Video Editor & Motion Graphics Designer',
    'Motion Graphics Designer',
    'Videographer',
    'Content Creator',
    'Marketing Executive',
    'Digital Marketing Executive',
    'HR Executive',
    'HR Manager',
    'Finance Executive',
    'Accountant',
    'Sales Executive',
    'Business Development Executive',
    'Project Manager',
    'Team Lead',
    'QA Engineer',
    'Customer Support Executive',
    'Operations Manager',
    'IT Support Executive',
  ];

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController();
    _emailController = TextEditingController();
    _phoneController = TextEditingController();
    _loadProfile();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  // ---------------- FIRESTORE SE DATA LOAD KARNA ----------------
  Future<void> _loadProfile() async {
    try {
      final currentUser = user;

      if (currentUser == null) {
        if (mounted) {
          setState(() {
            _isLoading = false;
          });
        }
        return;
      }

      // Default Auth values
      _nameController.text = currentUser.displayName ?? '';
      _emailController.text = currentUser.email ?? '';
      _phoneController.text = currentUser.phoneNumber ?? '';

      // Firestore document fetch karein
      DocumentSnapshot<Map<String, dynamic>>? snapshot =
          await FirebaseFirestore.instance
              .collection('users')
              .doc(currentUser.uid)
              .get();

      Map<String, dynamic> data = {};
      if (snapshot.exists && snapshot.data() != null) {
        data = snapshot.data()!;
      } else {
        // Fallback: Query by uid or email
        final queryByUid = await FirebaseFirestore.instance
            .collection('users')
            .where('uid', isEqualTo: currentUser.uid)
            .limit(1)
            .get();

        if (queryByUid.docs.isNotEmpty) {
          data = queryByUid.docs.first.data();
        } else if (currentUser.email != null && currentUser.email!.isNotEmpty) {
          final queryByEmail = await FirebaseFirestore.instance
              .collection('users')
              .where('EmailAddress', isEqualTo: currentUser.email)
              .limit(1)
              .get();

          if (queryByEmail.docs.isNotEmpty) {
            data = queryByEmail.docs.first.data();
          } else {
            final queryByEmailLower = await FirebaseFirestore.instance
                .collection('users')
                .where('email', isEqualTo: currentUser.email)
                .limit(1)
                .get();
            if (queryByEmailLower.docs.isNotEmpty) {
              data = queryByEmailLower.docs.first.data();
            }
          }
        }
      }

      if (data.isNotEmpty) {
        // Username
        final String firestoreName = (data['Username'] ??
                data['username'] ??
                data['name'] ??
                data['fullName'] ??
                data['displayName'] ??
                data['employeeName'] ??
                data['Name'])
            ?.toString()
            .trim() ??
            '';
        if (firestoreName.isNotEmpty) {
          _nameController.text = firestoreName;
        }

        // Email
        final String firestoreEmail = (data['EmailAddress'] ??
                data['emailAddress'] ??
                data['email'] ??
                data['Email'] ??
                data['mail'])
            ?.toString()
            .trim() ??
            '';
        if (firestoreEmail.isNotEmpty) {
          _emailController.text = firestoreEmail;
        }

        // Mobile
        final String firestoreMobile = (data['MobileNumber'] ??
                data['mobileNumber'] ??
                data['mobile'] ??
                data['phoneNumber'] ??
                data['phone'] ??
                data['Phone'])
            ?.toString()
            .trim() ??
            '';
        if (firestoreMobile.isNotEmpty) {
          _phoneController.text = firestoreMobile;
        }

        // Department
        final String firestoreDepartment = (data['Department'] ??
                data['department'] ??
                data['dept'])
            ?.toString()
            .trim() ??
            '';
        if (firestoreDepartment.isNotEmpty) {
          if (!_departments.contains(firestoreDepartment)) {
            _departments.add(firestoreDepartment);
          }
          _selectedDepartment = firestoreDepartment;
        }

        // Designation (do not fall back to authorization 'role' field)
        final String firestoreDesignation = (data['Designation'] ??
                data['designation'] ??
                data['position'] ??
                data['title'])
            ?.toString()
            .trim() ??
            '';
        if (firestoreDesignation.isNotEmpty) {
          if (!_designations.contains(firestoreDesignation)) {
            _designations.add(firestoreDesignation);
          }
          _selectedDesignation = firestoreDesignation;
        }

        // Joining Date Load Logic
        final dynamic rawJoiningDate = data['joiningDate'] ??
            data['JoiningDate'] ??
            data['joining_date'] ??
            data['joinDate'];
        if (rawJoiningDate != null) {
          if (rawJoiningDate is Timestamp) {
            _joiningDate = rawJoiningDate.toDate();
            _hasJoiningDateFromFirestore = true;
          } else if (rawJoiningDate is DateTime) {
            _joiningDate = rawJoiningDate;
            _hasJoiningDateFromFirestore = true;
          } else if (rawJoiningDate is int) {
            _joiningDate = DateTime.fromMillisecondsSinceEpoch(rawJoiningDate);
            _hasJoiningDateFromFirestore = true;
          } else if (rawJoiningDate is String) {
            final parsedDate = DateTime.tryParse(rawJoiningDate);
            if (parsedDate != null) {
              _joiningDate = parsedDate;
              _hasJoiningDateFromFirestore = true;
            }
          }
        }

        // Birthday Load Logic
        final dynamic rawBirthday = data['birthday'] ??
            data['Birthday'] ??
            data['dateOfBirth'] ??
            data['dob'];
        if (rawBirthday != null) {
          if (rawBirthday is Timestamp) {
            _birthdayDate = rawBirthday.toDate();
            _isBirthdayLocked = true;
          } else if (rawBirthday is DateTime) {
            _birthdayDate = rawBirthday;
            _isBirthdayLocked = true;
          } else if (rawBirthday is int) {
            _birthdayDate = DateTime.fromMillisecondsSinceEpoch(rawBirthday);
            _isBirthdayLocked = true;
          } else if (rawBirthday is String) {
            final parsedDate = DateTime.tryParse(rawBirthday);
            if (parsedDate != null) {
              _birthdayDate = parsedDate;
              _isBirthdayLocked = true;
            }
          }
        }

        // Profile Photo URL
        final String? firestorePhotoUrl = (data['photoUrl'] ??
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

        if (firestorePhotoUrl != null && firestorePhotoUrl.isNotEmpty) {
          _currentPhotoUrl = firestorePhotoUrl;
        } else if (currentUser.photoURL != null &&
            currentUser.photoURL!.isNotEmpty) {
          _currentPhotoUrl = currentUser.photoURL;
        }
      }
    } catch (e) {
      debugPrint('Load Profile Error: $e');
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  // ---------------- FIRESTORE ME DATA SAVE KARNA ----------------
  Future<void> _saveProfile() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    final currentUser = FirebaseAuth.instance.currentUser;

    if (currentUser == null) {
      debugPrint('[EditProfile] No user logged in!');
      return;
    }

    final targetUid = currentUser.uid;
    bool isActiveSession() =>
        FirebaseAuth.instance.currentUser?.uid == targetUid;

    if (_isSaving) return;

    setState(() {
      _isSaving = true;
    });

    try {
      final String name = _nameController.text.trim();
      final String email = _emailController.text.trim();
      final String mobile = _phoneController.text.trim();

      String? photoUrlToSave = _currentPhotoUrl;

      // Agar user ne nayi photo select ki hai to upload / save karein
      if (_selectedImage != null) {
        final bytes = await _selectedImage!.readAsBytes();
        if (!isActiveSession()) return;

        final avatarError = ProfileController.validateAvatar(
          fileName: _selectedImage!.path,
          byteLength: bytes.length,
          bytes: bytes,
        );
        if (avatarError != null) {
          if (mounted) {
            UIHelpers.showErrorSnackBar(context, avatarError);
          }
          return;
        }

        // Storage path profile_images/{uid}.jpg strictly stores JPEG bytes
        // matching ImageCropper's ImageCompressFormat.jpg output.
        final detectedMime = ProfileController.detectImageMimeType(bytes);
        if (detectedMime != 'image/jpeg') {
          if (mounted) {
            UIHelpers.showErrorSnackBar(
              context,
              'Profile photo must be JPEG format for upload. Please re-select and crop your image.',
            );
          }
          return;
        }

        bool uploadedToStorage = false;
        String? candidatePhotoUrl;

        // 1. Upload via default Firebase Storage instance
        try {
          final defaultRef = FirebaseStorage.instance
              .ref()
              .child('profile_images')
              .child('$targetUid.jpg');

          final uploadTask = await defaultRef.putFile(
            _selectedImage!,
            SettableMetadata(contentType: detectedMime),
          );
          if (!isActiveSession()) return;
          candidatePhotoUrl = await uploadTask.ref.getDownloadURL();
          if (!isActiveSession()) return;
          uploadedToStorage = true;
          debugPrint('Uploaded profile photo to Firebase Storage');
        } catch (e1) {
          debugPrint('Firebase Storage upload failed: $e1');
        }

        // 2. Fallback: small Base64 image only if well under Firestore 1 MiB doc limit
        if (!uploadedToStorage) {
          if (!isActiveSession()) return;
          final inlineUri = ProfileController.buildInlineAvatarDataUri(
            base64Payload: base64Encode(bytes),
            bytes: bytes,
          );
          if (inlineUri != null) {
            debugPrint('Falling back to compact Base64 profile image...');
            candidatePhotoUrl = inlineUri;
          } else {
            if (mounted) {
              UIHelpers.showErrorSnackBar(
                context,
                'Photo upload failed and image is too large for inline fallback. Saving other profile details.',
              );
            }
          }
        }

        // Only replace the existing avatar URL when upload/fallback succeeded.
        if (candidatePhotoUrl != null && candidatePhotoUrl.isNotEmpty) {
          photoUrlToSave = candidatePhotoUrl;
          _currentPhotoUrl = photoUrlToSave;
        }
      }

      if (!isActiveSession()) return;

      final Map<String, dynamic> updateData = {
        'Username': name,
        'username': name,
        'name': name,
        'EmailAddress': email,
        'emailAddress': email,
        'email': email,
        'MobileNumber': mobile,
        'mobileNumber': mobile,
        'phoneNumber': mobile,
        'phone': mobile,
        'Department': _selectedDepartment ?? '',
        'department': _selectedDepartment ?? '',
        'Designation': _selectedDesignation ?? '',
        'designation': _selectedDesignation ?? '',
        if (_hasJoiningDateFromFirestore)
          'joiningDate': Timestamp.fromDate(_joiningDate),
        'updatedAt': FieldValue.serverTimestamp(),
      };

      if (_birthdayDate != null) {
        updateData['birthday'] = Timestamp.fromDate(_birthdayDate!);
        _isBirthdayLocked = true;
      }

      if (photoUrlToSave != null && photoUrlToSave.isNotEmpty) {
        final isInlineBase64 = photoUrlToSave.startsWith('data:image');
        updateData['photoUrl'] = photoUrlToSave;
        if (!isInlineBase64) {
          updateData['photoURL'] = photoUrlToSave;
          updateData['profileImage'] = photoUrlToSave;
          updateData['profile_image'] = photoUrlToSave;
        }
      }

      // Enforce client-side ownership check and strip protected identity fields
      if (!ProfileController.canEditProfile(
        targetUid: targetUid,
        currentUid: FirebaseAuth.instance.currentUser?.uid,
      )) {
        return;
      }
      final safeUpdateData = ProfileController.stripProtectedFields(updateData);

      // Firebase Firestore me data save karein
      await FirebaseFirestore.instance
          .collection('users')
          .doc(targetUid)
          .set(safeUpdateData, SetOptions(merge: true));

      if (!isActiveSession()) return;

      // Auth display name aur photo URL update karein
      await currentUser.updateDisplayName(name);
      if (!isActiveSession()) return;
      if (photoUrlToSave != null && photoUrlToSave.startsWith('http')) {
        await currentUser.updatePhotoURL(photoUrlToSave);
      }

      if (!mounted || !isActiveSession()) return;

      // Trigger profile update notification
      NotificationService.instance.showProfileUpdatedNotification();

      UIHelpers.showSuccessSnackBar(context, 'Profile updated successfully!');
      Navigator.pop(context);
    } catch (e) {
      if (!mounted) return;
      debugPrint('[EditProfile Error] Failed to update profile: $e');
      UIHelpers.showErrorSnackBar(
        context,
        'Failed to update profile. Please try again.',
      );
    } finally {
      if (mounted) {
        setState(() {
          _isSaving = false;
        });
      }
    }
  }

  Future<void> _pickImage(ImageSource source) async {
    try {
      final XFile? pickedFile = await _picker.pickImage(
        source: source,
        maxWidth: 1024,
        maxHeight: 1024,
        imageQuality: 85,
      );

      if (pickedFile == null) return;

      final CroppedFile? croppedFile = await ImageCropper().cropImage(
        sourcePath: pickedFile.path,
        compressFormat: ImageCompressFormat.jpg,
        compressQuality: 85,
        uiSettings: [
          AndroidUiSettings(
            toolbarTitle: 'Crop Profile Photo',
            toolbarColor: AppColors.orange,
            toolbarWidgetColor: Colors.white,
            activeControlsWidgetColor: AppColors.orange,
            initAspectRatio: CropAspectRatioPreset.square,
            lockAspectRatio: false,
            aspectRatioPresets: [
              CropAspectRatioPreset.square,
              CropAspectRatioPreset.ratio4x3,
              CropAspectRatioPreset.original,
            ],
            cropStyle: CropStyle.circle,
          ),
          IOSUiSettings(
            title: 'Crop Profile Photo',
            aspectRatioPresets: [
              CropAspectRatioPreset.square,
              CropAspectRatioPreset.ratio4x3,
              CropAspectRatioPreset.original,
            ],
            cropStyle: CropStyle.circle,
          ),
        ],
      );

      if (croppedFile != null) {
        setState(() {
          _selectedImage = File(croppedFile.path);
        });
      }
    } catch (e) {
      if (!mounted) return;
      debugPrint('[EditProfile Error] Failed to pick or crop image: $e');
      UIHelpers.showErrorSnackBar(
        context,
        'Failed to select or crop image. Please try again.',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        backgroundColor: Theme.of(context).appBarTheme.backgroundColor,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: IconButton(
          icon: Icon(
            Icons.arrow_back_ios_new_rounded,
            color: Theme.of(context).colorScheme.onSurface,
            size: 20,
          ),
          onPressed: () {
            Navigator.pop(context);
          },
        ),
        title: Text(
          'Edit Profile',
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurface,
            fontSize: 20,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.5,
          ),
        ),
        centerTitle: false,
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Divider(
            color: context.appColors.border,
            height: 1,
            thickness: 1,
          ),
        ),
      ),
      body: SafeArea(
        child: Skeletonizer(
          enabled: _isLoading,
          child: SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.all(20),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ProfileAvatarSelector(
                    selectedImage: _selectedImage,
                    currentPhotoUrl: _currentPhotoUrl,
                    onCameraTap: () {
                      showImageSourceBottomSheet(
                        context: context,
                        onSelectSource: _pickImage,
                      );
                    },
                  ),
                  const SizedBox(height: 25),
                  Text(
                    'Update Information',
                    style: TextStyle(
                      color: context.appColors.textPrimary,
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Keep your contact details and work role up to date.',
                    style: TextStyle(
                      color: context.appColors.textSecondary,
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 24),
                  CustomInputField(
                    label: 'Full Name',
                    hint: 'Enter your name',
                    icon: Icons.person_outline_rounded,
                    controller: _nameController,
                    validator: (value) {
                      if (value == null || value.trim().isEmpty) {
                        return 'Please enter your name';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 8),
                  CustomInputField(
                    label: 'Email Address',
                    hint: 'Enter your email',
                    icon: Icons.email_outlined,
                    controller: _emailController,
                    keyboardType: TextInputType.emailAddress,
                    validator: AppValidators.validateEmail,
                  ),
                  const SizedBox(height: 8),
                  CustomInputField(
                    label: 'Mobile Number',
                    hint: 'Enter your phone number',
                    icon: Icons.phone_outlined,
                    controller: _phoneController,
                    keyboardType: TextInputType.phone,
                    validator: (value) {
                      if (value == null || value.trim().isEmpty) {
                        return 'Please enter mobile number';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 12),
                  ProfileDropdown(
                    label: 'Department',
                    value: _selectedDepartment,
                    icon: Icons.work_outline_rounded,
                    items: _departments,
                    hintText: 'Select Department',
                    searchHintText: 'Search Department',
                    emptyMessage: 'No departments found',
                    onChanged: (newValue) {
                      if (newValue != null) {
                        setState(() {
                          _selectedDepartment = newValue;
                        });
                      }
                    },
                  ),
                  ProfileDropdown(
                    label: 'Designation',
                    value: _selectedDesignation,
                    icon: Icons.badge_outlined,
                    items: _designations,
                    hintText: 'Select Designation',
                    searchHintText: 'Search Designation',
                    emptyMessage: 'No designations found',
                    onChanged: (newValue) {
                      if (newValue != null) {
                        setState(() {
                          _selectedDesignation = newValue;
                        });
                      }
                    },
                  ),
                  ProfileBirthdayField(
                    birthday: _birthdayDate,
                    isLocked: _isBirthdayLocked,
                    onTap: () async {
                      final picked = await showAppDateScrollPicker(
                        context,
                        initialDate: _birthdayDate,
                        title: 'Select Birthday',
                      );
                      if (picked != null) {
                        setState(() {
                          _birthdayDate = picked;
                        });
                      }
                    },
                  ),
                  const SizedBox(height: 12),
                  ProfileJoiningDateField(joiningDate: _joiningDate),
                  const SizedBox(height: 36),
                  AppButton(
                    onPressed: _saveProfile,
                    text: 'Save Changes',
                    isLoading: _isSaving,
                  ),
                  const SizedBox(height: 20),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
