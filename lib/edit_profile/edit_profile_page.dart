import 'dart:convert';
import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/material.dart';
import 'package:image_cropper/image_cropper.dart';
import 'package:image_picker/image_picker.dart';
import 'package:skeletonizer/skeletonizer.dart';
import '../common_widget/app_avatar.dart';
import '../core/constants/app_colors.dart';
import '../core/theme/app_theme.dart';
import '../core/widgets/app_button.dart';

class EditProfilePage extends StatefulWidget {
  const EditProfilePage({super.key});

  @override
  State<EditProfilePage> createState() => _EditProfilePageState();
}

class _EditProfilePageState extends State<EditProfilePage> {
  final User? user = FirebaseAuth.instance.currentUser;

  final _formKey = GlobalKey<FormState>();

  late TextEditingController _nameController;
  late TextEditingController _emailController;
  late TextEditingController _phoneController;

  String _selectedDepartment = 'Development';
  String _selectedDesignation = 'Flutter Developer';

  File? _selectedImage;
  String? _currentPhotoUrl;
  final ImagePicker _picker = ImagePicker();
  DateTime _joiningDate = DateTime(2026, 9, 7);

  bool _isLoading = true;
  bool _isSaving = false;

  final List<String> _departments = [
    'Development',
    'Design',
    'Marketing',
    'Management',
  ];

  final List<String> _designations = [
    'Flutter Developer',
    'UI/UX Designer',
    'Web Developer',
    'Marketing Executive',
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
      final currentUser = FirebaseAuth.instance.currentUser;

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
      final DocumentSnapshot<Map<String, dynamic>> snapshot =
          await FirebaseFirestore.instance
              .collection('users')
              .doc(currentUser.uid)
              .get();

      if (snapshot.exists) {
        final Map<String, dynamic> data = snapshot.data() ?? {};

        // Username
        final String firestoreName = data['Username']?.toString().trim() ?? '';
        if (firestoreName.isNotEmpty) {
          _nameController.text = firestoreName;
        }

        // Email
        final String firestoreEmail =
            data['EmailAddress']?.toString().trim() ?? '';
        if (firestoreEmail.isNotEmpty) {
          _emailController.text = firestoreEmail;
        }

        // Mobile
        final String firestoreMobile =
            data['MobileNumber']?.toString().trim() ?? '';
        if (firestoreMobile.isNotEmpty) {
          _phoneController.text = firestoreMobile;
        }

        // Department
        final String firestoreDepartment = data['Department']?.toString() ?? '';
        if (_departments.contains(firestoreDepartment)) {
          _selectedDepartment = firestoreDepartment;
        }

        // Designation
        final String firestoreDesignation =
            data['Designation']?.toString() ?? '';
        if (_designations.contains(firestoreDesignation)) {
          _selectedDesignation = firestoreDesignation;
        }

        // Joining Date Load Logic
        final dynamic rawJoiningDate =
            data['joiningDate'] ?? data['JoiningDate'];
        if (rawJoiningDate != null) {
          if (rawJoiningDate is Timestamp) {
            _joiningDate = rawJoiningDate.toDate();
          } else if (rawJoiningDate is String) {
            final parsedDate = DateTime.tryParse(rawJoiningDate);
            if (parsedDate != null) {
              _joiningDate = parsedDate;
            }
          }
        }

        // Profile Photo URL
        final String? firestorePhotoUrl =
            data['photoUrl']?.toString() ?? data['profileImage']?.toString();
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
        bool uploadedToStorage = false;

        // 1. Koshish: Configured bucket 'dotshot-digital-attendance.firebasestorage.app'
        try {
          final storage = FirebaseStorage.instanceFor(
            bucket: 'dotshot-digital-attendance.firebasestorage.app',
          );
          final storageRef = storage
              .ref()
              .child('profile_images')
              .child('${currentUser.uid}.jpg');

          final uploadTask = await storageRef.putFile(
            _selectedImage!,
            SettableMetadata(contentType: 'image/jpeg'),
          );

          photoUrlToSave = await uploadTask.ref.getDownloadURL();
          uploadedToStorage = true;
          debugPrint(
            'Uploaded to Firebase Storage (custom bucket): $photoUrlToSave',
          );
        } catch (e1) {
          debugPrint(
            'Firebase Storage custom bucket upload failed: $e1. Trying default instance...',
          );
          // 2. Koshish: Default instance
          try {
            final defaultRef = FirebaseStorage.instance
                .ref()
                .child('profile_images')
                .child('${currentUser.uid}.jpg');

            final uploadTask = await defaultRef.putFile(
              _selectedImage!,
              SettableMetadata(contentType: 'image/jpeg'),
            );
            photoUrlToSave = await uploadTask.ref.getDownloadURL();
            uploadedToStorage = true;
            debugPrint(
              'Uploaded to Firebase Storage (default): $photoUrlToSave',
            );
          } catch (e2) {
            debugPrint('Firebase Storage default upload failed: $e2');
          }
        }

        // 3. Fallback: Agar Firebase Storage activate nahi hai ya object-not-found aata hai,
        // to image ko Firestore me Base64 string ke roop me save karein!
        if (!uploadedToStorage) {
          debugPrint('Falling back to Firestore Base64 image storage...');
          final bytes = await _selectedImage!.readAsBytes();
          photoUrlToSave = 'data:image/jpeg;base64,${base64Encode(bytes)}';
        }

        _currentPhotoUrl = photoUrlToSave;
      }

      final Map<String, dynamic> updateData = {
        'Username': name,
        'EmailAddress': email,
        'MobileNumber': mobile,
        'Department': _selectedDepartment,
        'Designation': _selectedDesignation,
        // Joining Date Timestamp ke roop me save karein
        'joiningDate': Timestamp.fromDate(_joiningDate),
        'updatedAt': FieldValue.serverTimestamp(),
      };

      if (photoUrlToSave != null && photoUrlToSave.isNotEmpty) {
        updateData['photoUrl'] = photoUrlToSave;
        updateData['profileImage'] = photoUrlToSave;
      }

      // Firebase Firestore me data save karein
      await FirebaseFirestore.instance
          .collection('users')
          .doc(currentUser.uid)
          .set(updateData, SetOptions(merge: true));

      // Auth display name aur photo URL update karein
      await currentUser.updateDisplayName(name);
      if (photoUrlToSave != null && photoUrlToSave.startsWith('http')) {
        await currentUser.updatePhotoURL(photoUrlToSave);
      }

      if (!mounted) return;

      debugPrint('[EditProfile] Profile updated successfully!');
      Navigator.pop(context);
    } catch (e) {
      if (!mounted) return;

      debugPrint('[EditProfile Error] Failed to update profile: $e');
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
    }
  }

  void _showImageSourceBottomSheet() {
    showModalBottomSheet(
      context: context,
      backgroundColor: context.appColors.card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(25)),
      ),
      builder: (sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: context.appColors.border,
                    borderRadius: BorderRadius.circular(20),
                  ),
                ),
                const SizedBox(height: 18),
                Text(
                  'Update Profile Photo',
                  style: TextStyle(
                    color: context.appColors.textPrimary,
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    Expanded(
                      child: _ImageSourceButton(
                        icon: Icons.photo_library_outlined,
                        title: 'Gallery',
                        onTap: () {
                          Navigator.pop(sheetContext);
                          _pickImage(ImageSource.gallery);
                        },
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _ImageSourceButton(
                        icon: Icons.camera_alt_outlined,
                        title: 'Camera',
                        onTap: () {
                          Navigator.pop(sheetContext);
                          _pickImage(ImageSource.camera);
                        },
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  // DD/MM/YYYY Format function
  String _formatDate(DateTime date) {
    final String day = date.day.toString().padLeft(2, '0');
    final String month = date.month.toString().padLeft(2, '0');
    final String year = date.year.toString();

    return '$day/$month/$year';
  }

  Widget _buildDropdown({
    required String label,
    required String value,
    required IconData icon,
    required List<String> items,
    required ValueChanged<String?> onChanged,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              color: context.appColors.textPrimary,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          Container(
            decoration: BoxDecoration(
              color: context.appColors.inputFill,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: context.appColors.border),
            ),
            child: DropdownButtonFormField<String>(
              initialValue: value,
              isExpanded: true,
              dropdownColor: context.appColors.card,
              borderRadius: BorderRadius.circular(16),
              menuMaxHeight: 300,
              elevation: 6,
              itemHeight: 52.0,
              style: TextStyle(
                color: context.appColors.textPrimary,
                fontSize: 14,
                fontWeight: FontWeight.w500,
              ),
              icon: Icon(
                Icons.keyboard_arrow_down_rounded,
                color: context.appColors.textSecondary,
              ),
              selectedItemBuilder: (BuildContext context) {
                return items.map<Widget>((String item) {
                  return Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      item,
                      style: TextStyle(
                        color: context.appColors.textPrimary,
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  );
                }).toList();
              },
              decoration: InputDecoration(
                prefixIcon: Icon(icon, color: AppColors.orange, size: 20),
                filled: true,
                fillColor: Colors.transparent,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 15,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: BorderSide.none,
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: BorderSide.none,
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: const BorderSide(
                    color: AppColors.orange,
                    width: 1.5,
                  ),
                ),
              ),
              items: items.map((String item) {
                final isSelected = item == value;
                return DropdownMenuItem<String>(
                  value: item,
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: isSelected
                          ? AppColors.orange.withValues(alpha: 0.12)
                          : context.appColors.card2.withValues(alpha: 0.35),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: isSelected
                            ? AppColors.orange.withValues(alpha: 0.45)
                            : context.appColors.border.withValues(alpha: 0.35),
                        width: 1,
                      ),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            item,
                            style: TextStyle(
                              color: isSelected
                                  ? AppColors.orange
                                  : context.appColors.textPrimary,
                              fontSize: 13.5,
                              fontWeight: isSelected
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (isSelected)
                          const Icon(
                            Icons.check_circle_rounded,
                            size: 18,
                            color: AppColors.orange,
                          ),
                      ],
                    ),
                  ),
                );
              }).toList(),
              onChanged: onChanged,
            ),
          ),
        ],
      ),
    );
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
                  Center(
                    child: Stack(
                      alignment: Alignment.bottomRight,
                      children: [
                        Container(
                          height: 110,
                          width: 110,
                          padding: const EdgeInsets.all(1),
                          decoration: const BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: [AppColors.orange, AppColors.orangeLight],
                            ),
                          ),
                          child: Container(
                            clipBehavior: Clip.antiAlias,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: context.appColors.card,
                            ),
                            child: _buildProfileAvatar(),
                          ),
                        ),
                        GestureDetector(
                          onTap: _showImageSourceBottomSheet,
                          child: Container(
                            height: 34,
                            width: 34,
                            decoration: BoxDecoration(
                              color: AppColors.orange,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: Theme.of(
                                  context,
                                ).scaffoldBackgroundColor,
                                width: 1,
                              ),
                              boxShadow: const [
                                BoxShadow(
                                  color: Color(0x55000000),
                                  blurRadius: 8,
                                  offset: Offset(0, 3),
                                ),
                              ],
                            ),
                            child: const Icon(
                              Icons.camera_alt_rounded,
                              color: Colors.white,
                              size: 16,
                            ),
                          ),
                        ),
                      ],
                    ),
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
                    validator: (value) {
                      if (value == null || value.trim().isEmpty) {
                        return 'Please enter your email';
                      }
                      if (!RegExp(
                        r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$',
                      ).hasMatch(value.trim())) {
                        return 'Enter a valid email address';
                      }
                      return null;
                    },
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
                  _buildDropdown(
                    label: 'Department',
                    value: _selectedDepartment,
                    icon: Icons.work_outline_rounded,
                    items: _departments,
                    onChanged: (newValue) {
                      if (newValue != null) {
                        setState(() {
                          _selectedDepartment = newValue;
                        });
                      }
                    },
                  ),
                  _buildDropdown(
                    label: 'Designation',
                    value: _selectedDesignation,
                    icon: Icons.badge_outlined,
                    items: _designations,
                    onChanged: (newValue) {
                      if (newValue != null) {
                        setState(() {
                          _selectedDesignation = newValue;
                        });
                      }
                    },
                  ),
                  Text(
                    'Joining Date',
                    style: TextStyle(
                      color: context.appColors.textPrimary,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    height: 64,
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(horizontal: 15),
                    decoration: BoxDecoration(
                      color: context.appColors.inputFill,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: context.appColors.border),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(
                            alpha: context.isDark ? 0.2 : 0.04,
                          ),
                          blurRadius: 12,
                          offset: const Offset(0, 5),
                        ),
                      ],
                    ),
                    child: Row(
                      children: [
                        Container(
                          height: 40,
                          width: 40,
                          decoration: BoxDecoration(
                            color: AppColors.orange.withValues(alpha: 0.10),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Icon(
                            Icons.calendar_month_rounded,
                            color: AppColors.orange,
                            size: 21,
                          ),
                        ),
                        const SizedBox(width: 13),
                        Expanded(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Joining Date',
                                style: TextStyle(
                                  color: context.appColors.textSecondary,
                                  fontSize: 10,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                _formatDate(_joiningDate),
                                style: TextStyle(
                                  color: context.appColors.textPrimary,
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Container(
                          height: 32,
                          width: 32,
                          decoration: BoxDecoration(
                            color: context.appColors.card2,
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            Icons.lock_outline_rounded,
                            color: context.appColors.textSecondary,
                            size: 15,
                          ),
                        ),
                      ],
                    ),
                  ),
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

  Widget _buildProfileAvatar() {
    return AppAvatar(
      file: _selectedImage,
      imageUrl: _currentPhotoUrl,
      size: 110,
      iconColor: AppColors.orange,
      iconSize: 58,
    );
  }
}

class _ImageSourceButton extends StatelessWidget {
  final IconData icon;
  final String title;
  final VoidCallback onTap;

  const _ImageSourceButton({
    required this.icon,
    required this.title,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 16),
        decoration: BoxDecoration(
          color: context.appColors.card2,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: context.appColors.border),
        ),
        child: Column(
          children: [
            Icon(icon, color: AppColors.orange, size: 27),
            const SizedBox(height: 8),
            Text(
              title,
              style: TextStyle(
                color: context.appColors.textPrimary,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class CustomInputField extends StatelessWidget {
  final String label;
  final String hint;
  final IconData icon;
  final TextEditingController controller;
  final TextInputType keyboardType;
  final String? Function(String?)? validator;

  const CustomInputField({
    super.key,
    required this.label,
    required this.hint,
    required this.icon,
    required this.controller,
    this.keyboardType = TextInputType.text,
    this.validator,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            color: context.appColors.textPrimary,
            fontSize: 13,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 8),
        TextFormField(
          controller: controller,
          keyboardType: keyboardType,
          validator: validator,
          style: TextStyle(color: context.appColors.textPrimary, fontSize: 14),
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: TextStyle(
              color: context.appColors.textMuted,
              fontSize: 13,
            ),
            prefixIcon: Icon(icon, color: AppColors.orange, size: 20),
            filled: true,
            fillColor: context.appColors.inputFill,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 15,
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: BorderSide(color: context.appColors.border),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: const BorderSide(color: AppColors.orange, width: 1.5),
            ),
            errorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: const BorderSide(color: Colors.redAccent),
            ),
            focusedErrorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: const BorderSide(color: Colors.redAccent),
            ),
          ),
        ),
      ],
    );
  }
}
