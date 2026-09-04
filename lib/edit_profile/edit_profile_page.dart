import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

abstract class AppColors {
  static const Color bg = Color(0xFF05070B);
  static const Color card = Color(0xFF0D131F);
  static const Color card2 = Color(0xFF111927);

  static const Color orange = Color(0xFFFF6500);
  static const Color orangeLight = Color(0xFFFF9B4A);

  static const Color white = Color(0xFFF5F7FA);
  static const Color grey = Color(0xFF8A95A8);
  static const Color border = Color(0xFF202C3E);

  static const Color green = Color(0xFF32D69F);
}


class EditProfilePage extends StatefulWidget {
  const EditProfilePage({super.key});

  @override
  State<EditProfilePage> createState() => _EditProfilePageState();
}

class _EditProfilePageState extends State<EditProfilePage> {
  final _formKey = GlobalKey<FormState>();

  late TextEditingController _nameController;
  late TextEditingController _emailController;
  late TextEditingController _phoneController;

  String _selectedDepartment = 'Development';

  File? _selectedImage;

  final ImagePicker _picker = ImagePicker();

  DateTime? _joiningDate;

  final List<String> _departments = [
    'Development',
    'Design',
    'Quality Assurance (QA)',
    'Human Resources (HR)',
    'Marketing',
    'Management',
  ];

  @override
  void initState() {
    super.initState();

    _nameController = TextEditingController(
      text: 'Ritik Pawar',
    );

    _emailController = TextEditingController(
      text: 'ritik@example.com',
    );

    _phoneController = TextEditingController(
      text: '+91 98765 43210',
    );

    _joiningDate = DateTime(2024, 1, 15);
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();

    super.dispose();
  }



  Future<void> _pickImage(ImageSource source) async {
    try {
      final XFile? pickedFile = await _picker.pickImage(
        source: source,
        imageQuality: 80,
      );

      if (pickedFile != null) {
        setState(() {
          _selectedImage = File(pickedFile.path);
        });
      }
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppColors.card2,
          behavior: SnackBarBehavior.floating,
          content: Text(
            'Failed to pick image: $e',
            style: const TextStyle(
              color: AppColors.white,
            ),
          ),
        ),
      );
    }
  }


  void _showImageSourceBottomSheet() {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.card2,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(25),
        ),
      ),
      builder: (context) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              16,
              10,
              16,
              20,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.border,
                    borderRadius: BorderRadius.circular(20),
                  ),
                ),

                const SizedBox(height: 18),

                const Text(
                  'Update Profile Photo',
                  style: TextStyle(
                    color: AppColors.white,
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
                          Navigator.pop(context);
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
                          Navigator.pop(context);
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


  Future<void> _selectJoiningDate() async {
    final DateTime now = DateTime.now();

    final DateTime? pickedDate = await showDialog<DateTime>(
      context: context,
      barrierColor: Colors.black.withOpacity(0.75),
      builder: (context) {
        return _CustomCalendarDialog(
          initialDate: _joiningDate ?? now,
          firstDate: DateTime(2000),
          lastDate: now,
        );
      },
    );

    if (pickedDate != null) {
      setState(() {
        _joiningDate = pickedDate;
      });
    }
  }


  String _formatDate(DateTime date) {
    const List<String> months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];

    final String day =
    date.day.toString().padLeft(2, '0');

    final String month =
    months[date.month - 1];

    final String year =
    date.year.toString();

    return '$day $month $year';
  }



  void _saveProfile() {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    if (_joiningDate == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: AppColors.card2,
          behavior: SnackBarBehavior.floating,
          content: Text(
            'Please select joining date',
            style: TextStyle(
              color: AppColors.white,
            ),
          ),
        ),
      );

      return;
    }

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        backgroundColor: AppColors.card2,
        behavior: SnackBarBehavior.floating,
        content: Text(
          'Profile updated successfully!',
          style: TextStyle(
            color: AppColors.white,
          ),
        ),
      ),
    );

    Navigator.pop(context);
  }



  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bg,


      appBar: AppBar(
        backgroundColor: AppColors.bg,
        elevation: 0,
        scrolledUnderElevation: 0,

        leading: IconButton(
          icon: const Icon(
            Icons.arrow_back_ios_new_rounded,
            color: AppColors.white,
            size: 20,
          ),
          onPressed: () {
            Navigator.pop(context);
          },
        ),

        title: const Text(
          'Edit Profile',
          style: TextStyle(
            color: AppColors.white,
            fontSize: 20,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.5,
          ),
        ),

        centerTitle: true,

        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(
            color: AppColors.border,
            height: 1,
            thickness: 1,
          ),
        ),
      ),


      body: SafeArea(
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
                        height: 105,
                        width: 105,
                        padding: const EdgeInsets.all(3),

                        decoration: const BoxDecoration(
                          shape: BoxShape.circle,

                          gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [
                              AppColors.orange,
                              AppColors.orangeLight,
                            ],
                          ),
                        ),

                        child: Container(
                          clipBehavior: Clip.antiAlias,

                          decoration: const BoxDecoration(
                            shape: BoxShape.circle,
                            color: AppColors.card,
                          ),

                          child: _selectedImage != null
                              ? Image.file(
                            _selectedImage!,
                            fit: BoxFit.cover,
                          )
                              : const Icon(
                            Icons.person_rounded,
                            color: AppColors.orange,
                            size: 58,
                          ),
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
                              color: AppColors.bg,
                              width: 3,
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
                const Text(
                  'Update Information',
                  style: TextStyle(
                    color: AppColors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),

                const SizedBox(height: 6),

                const Text(
                  'Keep your contact details and work role up to date.',
                  style: TextStyle(
                    color: AppColors.grey,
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
                    if (value == null ||
                        value.trim().isEmpty) {
                      return 'Please enter your name';
                    }

                    return null;
                  },
                ),

                const SizedBox(height: 18),


                CustomInputField(
                  label: 'Email Address',
                  hint: 'Enter your email',
                  icon: Icons.email_outlined,
                  controller: _emailController,
                  keyboardType:
                  TextInputType.emailAddress,

                  validator: (value) {
                    if (value == null ||
                        value.trim().isEmpty) {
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

                const SizedBox(height: 18),


                CustomInputField(
                  label: 'Mobile Number',
                  hint: 'Enter your phone number',
                  icon: Icons.phone_outlined,
                  controller: _phoneController,
                  keyboardType: TextInputType.phone,

                  validator: (value) {
                    if (value == null ||
                        value.trim().isEmpty) {
                      return 'Please enter mobile number';
                    }

                    return null;
                  },
                ),

                const SizedBox(height: 18),


                const Text(
                  'Department',
                  style: TextStyle(
                    color: AppColors.white,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),

                const SizedBox(height: 8),

                Container(
                  decoration: BoxDecoration(
                    color: AppColors.card,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: AppColors.border,
                    ),
                  ),

                  child: DropdownButtonFormField<String>(
                    initialValue:
                    _selectedDepartment,

                    dropdownColor: AppColors.card2,

                    style: const TextStyle(
                      color: AppColors.white,
                      fontSize: 14,
                    ),

                    icon: const Icon(
                      Icons.keyboard_arrow_down_rounded,
                      color: AppColors.grey,
                    ),

                    decoration: InputDecoration(
                      prefixIcon: const Icon(
                        Icons.work_outline_rounded,
                        color: AppColors.orange,
                        size: 20,
                      ),

                      filled: true,
                      fillColor: Colors.transparent,

                      contentPadding:
                      const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 15,
                      ),

                      border: OutlineInputBorder(
                        borderRadius:
                        BorderRadius.circular(16),
                        borderSide: BorderSide.none,
                      ),
                    ),

                    items: _departments.map(
                          (String department) {
                        return DropdownMenuItem<String>(
                          value: department,

                          child: Text(
                            department,
                            overflow:
                            TextOverflow.ellipsis,
                          ),
                        );
                      },
                    ).toList(),

                    onChanged: (newValue) {
                      if (newValue != null) {
                        setState(() {
                          _selectedDepartment =
                              newValue;
                        });
                      }
                    },
                  ),
                ),

                const SizedBox(height: 18),


                const Text(
                  'Joining Date',
                  style: TextStyle(
                    color: AppColors.white,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),

                const SizedBox(height: 8),

                GestureDetector(
                  onTap: _selectJoiningDate,

                  child: Container(
                    height: 64,
                    width: double.infinity,

                    padding: const EdgeInsets.symmetric(
                      horizontal: 15,
                    ),

                    decoration: BoxDecoration(
                      color: AppColors.card,

                      borderRadius:
                      BorderRadius.circular(16),

                      border: Border.all(
                        color: AppColors.border,
                      ),

                      boxShadow: const [
                        BoxShadow(
                          color: Color(0x12000000),
                          blurRadius: 12,
                          offset: Offset(0, 5),
                        ),
                      ],
                    ),

                    child: Row(
                      children: [
                        // Calendar box
                        Container(
                          height: 40,
                          width: 40,

                          decoration: BoxDecoration(
                            color: const Color(0x1AFF6500),
                            borderRadius:
                            BorderRadius.circular(12),

                            border: Border.all(
                              color:
                              const Color(0x33656500),
                            ),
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
                            mainAxisAlignment:
                            MainAxisAlignment.center,

                            crossAxisAlignment:
                            CrossAxisAlignment.start,

                            children: [
                              const Text(
                                'Joining Date',
                                style: TextStyle(
                                  color: AppColors.grey,
                                  fontSize: 10,
                                  fontWeight:
                                  FontWeight.w500,
                                ),
                              ),

                              const SizedBox(height: 3),

                              Text(
                                _joiningDate != null
                                    ? _formatDate(
                                  _joiningDate!,
                                )
                                    : 'Select joining date',

                                style: TextStyle(
                                  color:
                                  _joiningDate != null
                                      ? AppColors.white
                                      : AppColors.grey,

                                  fontSize: 14,

                                  fontWeight:
                                  FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),

                        Container(
                          height: 32,
                          width: 32,

                          decoration: BoxDecoration(
                            color: AppColors.card2,
                            shape: BoxShape.circle,
                          ),

                          child: const Icon(
                            Icons
                                .arrow_forward_ios_rounded,
                            color: AppColors.grey,
                            size: 13,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 36),


                SizedBox(
                  width: double.infinity,
                  height: 54,

                  child: ElevatedButton(
                    onPressed: _saveProfile,

                    style: ElevatedButton.styleFrom(
                      backgroundColor:
                      AppColors.orange,

                      foregroundColor: Colors.white,

                      elevation: 0,

                      shape:
                      RoundedRectangleBorder(
                        borderRadius:
                        BorderRadius.circular(16),
                      ),
                    ),

                    child: const Row(
                      mainAxisAlignment:
                      MainAxisAlignment.center,

                      children: [
                        Icon(
                          Icons.check_rounded,
                          size: 20,
                        ),

                        SizedBox(width: 8),

                        Text(
                          'Save Changes',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight:
                            FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 20),
              ],
            ),
          ),
        ),
      ),
    );
  }
}


class _CustomCalendarDialog extends StatefulWidget {
  final DateTime initialDate;
  final DateTime firstDate;
  final DateTime lastDate;

  const _CustomCalendarDialog({
    required this.initialDate,
    required this.firstDate,
    required this.lastDate,
  });

  @override
  State<_CustomCalendarDialog> createState() =>
      _CustomCalendarDialogState();
}

class _CustomCalendarDialogState
    extends State<_CustomCalendarDialog> {
  late DateTime _selectedDate;
  late DateTime _displayedMonth;

  @override
  void initState() {
    super.initState();

    _selectedDate = widget.initialDate;

    _displayedMonth = DateTime(
      widget.initialDate.year,
      widget.initialDate.month,
    );
  }

  // ==========================================================
  // MONTH NAME
  // ==========================================================

  String _monthName(int month) {
    const months = [
      'January',
      'February',
      'March',
      'April',
      'May',
      'June',
      'July',
      'August',
      'September',
      'October',
      'November',
      'December',
    ];

    return months[month - 1];
  }



  Widget _weekDay(String text) {
    return Expanded(
      child: Center(
        child: Text(
          text,
          style: const TextStyle(
            color: AppColors.grey,
            fontSize: 11,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }


  bool _isSameDay(
      DateTime a,
      DateTime b,
      ) {
    return a.year == b.year &&
        a.month == b.month &&
        a.day == b.day;
  }


  bool _isToday(DateTime date) {
    return _isSameDay(
      date,
      DateTime.now(),
    );
  }

  void _previousMonth() {
    final DateTime previous = DateTime(
      _displayedMonth.year,
      _displayedMonth.month - 1,
    );

    if (previous.year < widget.firstDate.year ||
        (previous.year ==
            widget.firstDate.year &&
            previous.month <
                widget.firstDate.month)) {
      return;
    }

    setState(() {
      _displayedMonth = previous;
    });
  }


  void _nextMonth() {
    final DateTime next = DateTime(
      _displayedMonth.year,
      _displayedMonth.month + 1,
    );

    if (next.year > widget.lastDate.year ||
        (next.year == widget.lastDate.year &&
            next.month > widget.lastDate.month)) {
      return;
    }

    setState(() {
      _displayedMonth = next;
    });
  }


  void _goToToday() {
    final DateTime today = DateTime.now();

    setState(() {
      _selectedDate = today;

      _displayedMonth = DateTime(
        today.year,
        today.month,
      );
    });
  }


  List<DateTime?> _getCalendarDays() {
    final DateTime firstDay = DateTime(
      _displayedMonth.year,
      _displayedMonth.month,
      1,
    );

    final int daysInMonth = DateTime(
      _displayedMonth.year,
      _displayedMonth.month + 1,
      0,
    ).day;

    // Monday = 1 ... Sunday = 7
    final int startingWeekday =
        firstDay.weekday;

    final List<DateTime?> days = [];

    for (int i = 1;
    i < startingWeekday;
    i++) {
      days.add(null);
    }

    for (int day = 1;
    day <= daysInMonth;
    day++) {
      days.add(
        DateTime(
          _displayedMonth.year,
          _displayedMonth.month,
          day,
        ),
      );
    }

    return days;
  }


  @override
  Widget build(BuildContext context) {
    final List<DateTime?> days =
    _getCalendarDays();

    final DateTime now = DateTime.now();

    return Dialog(
      backgroundColor: Colors.transparent,

      insetPadding:
      const EdgeInsets.symmetric(
        horizontal: 20,
        vertical: 30,
      ),

      child: Container(
        width: double.infinity,

        decoration: BoxDecoration(
          color: AppColors.card,

          borderRadius:
          BorderRadius.circular(28),

          border: Border.all(
            color: AppColors.border,
          ),

          boxShadow: const [
            BoxShadow(
              color: Color(0x99000000),
              blurRadius: 30,
              offset: Offset(0, 15),
            ),
          ],
        ),

        child: Column(
          mainAxisSize: MainAxisSize.min,

          children: [
            Container(
              width: double.infinity,

              padding: const EdgeInsets.fromLTRB(
                22,
                20,
                22,
                20,
              ),

              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,

                  colors: [
                    Color(0xFFFF6500),
                    Color(0xFFE94D00),
                  ],
                ),

                borderRadius:
                BorderRadius.vertical(
                  top: Radius.circular(28),
                ),
              ),

              child: Column(
                crossAxisAlignment:
                CrossAxisAlignment.start,

                children: [
                  const Text(
                    'SELECT JOINING DATE',
                    style: TextStyle(
                      color: Colors.white70,
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.2,
                    ),
                  ),

                  const SizedBox(height: 7),

                  Text(
                    _formatFullDate(
                      _selectedDate,
                    ),

                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 25,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),

            Padding(
              padding: const EdgeInsets.fromLTRB(
                16,
                18,
                16,
                10,
              ),

              child: Column(
                children: [

                  Row(
                    children: [
                      Container(
                        height: 38,
                        width: 38,

                        decoration: BoxDecoration(
                          color: AppColors.card2,
                          borderRadius:
                          BorderRadius.circular(12),
                        ),

                        child: IconButton(
                          padding: EdgeInsets.zero,

                          onPressed:
                          _previousMonth,

                          icon: const Icon(
                            Icons
                                .chevron_left_rounded,
                            color:
                            AppColors.white,
                            size: 22,
                          ),
                        ),
                      ),

                      Expanded(
                        child: Center(
                          child: Text(
                            '${_monthName(_displayedMonth.month)} ${_displayedMonth.year}',

                            style:
                            const TextStyle(
                              color:
                              AppColors.white,
                              fontSize: 16,
                              fontWeight:
                              FontWeight.w800,
                            ),
                          ),
                        ),
                      ),

                      Container(
                        height: 38,
                        width: 38,

                        decoration: BoxDecoration(
                          color: AppColors.card2,
                          borderRadius:
                          BorderRadius.circular(12),
                        ),

                        child: IconButton(
                          padding: EdgeInsets.zero,

                          onPressed: _nextMonth,

                          icon: const Icon(
                            Icons
                                .chevron_right_rounded,
                            color:
                            AppColors.white,
                            size: 22,
                          ),
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 18),

                  Row(
                    children: [
                      _weekDay('MON'),
                      _weekDay('TUE'),
                      _weekDay('WED'),
                      _weekDay('THU'),
                      _weekDay('FRI'),
                      _weekDay('SAT'),
                      _weekDay('SUN'),
                    ],
                  ),

                  const SizedBox(height: 10),


                  GridView.builder(
                    shrinkWrap: true,

                    physics:
                    const NeverScrollableScrollPhysics(),

                    itemCount: days.length,

                    gridDelegate:
                    const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 7,

                      mainAxisSpacing: 6,

                      crossAxisSpacing: 4,

                      childAspectRatio: 1,
                    ),

                    itemBuilder:
                        (context, index) {
                      final DateTime? date =
                      days[index];

                      if (date == null) {
                        return const SizedBox();
                      }

                      final bool selected =
                      _isSameDay(
                        date,
                        _selectedDate,
                      );

                      final bool today =
                      _isToday(date);

                      final bool disabled =
                      date.isAfter(now);

                      return GestureDetector(
                        onTap: disabled
                            ? null
                            : () {
                          setState(() {
                            _selectedDate =
                                date;
                          });
                        },

                        child: AnimatedContainer(
                          duration:
                          const Duration(
                            milliseconds: 180,
                          ),

                          decoration:
                          BoxDecoration(
                            shape: BoxShape.circle,

                            color: selected
                                ? AppColors.orange
                                : Colors.transparent,

                            border: today &&
                                !selected
                                ? Border.all(
                              color:
                              AppColors.orange,
                              width: 1.5,
                            )
                                : null,

                            boxShadow: selected
                                ? const [
                              BoxShadow(
                                color: Color(
                                  0x55FF6500,
                                ),
                                blurRadius:
                                10,
                              ),
                            ]
                                : null,
                          ),

                          child: Center(
                            child: Text(
                              '${date.day}',

                              style: TextStyle(
                                color: disabled
                                    ? AppColors.grey
                                    .withOpacity(
                                  0.35,
                                )
                                    : selected
                                    ? Colors.white
                                    : AppColors.white,

                                fontSize: 13,

                                fontWeight:
                                selected ||
                                    today
                                    ? FontWeight.w800
                                    : FontWeight.w500,
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),

                  const SizedBox(height: 12),

                  Align(
                    alignment:
                    Alignment.centerRight,

                    child: TextButton.icon(
                      onPressed: _goToToday,

                      icon: const Icon(
                        Icons.today_rounded,
                        color:
                        AppColors.orange,
                        size: 17,
                      ),

                      label: const Text(
                        'Today',
                        style: TextStyle(
                          color:
                          AppColors.orange,
                          fontSize: 12,
                          fontWeight:
                          FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),


            Padding(
              padding: const EdgeInsets.fromLTRB(
                16,
                4,
                16,
                18,
              ),

              child: Row(
                children: [
                  Expanded(
                    child: SizedBox(
                      height: 48,

                      child: OutlinedButton(
                        onPressed: () {
                          Navigator.pop(
                            context,
                          );
                        },

                        style:
                        OutlinedButton.styleFrom(
                          side: const BorderSide(
                            color:
                            AppColors.border,
                          ),

                          shape:
                          RoundedRectangleBorder(
                            borderRadius:
                            BorderRadius.circular(
                              14,
                            ),
                          ),
                        ),

                        child: const Text(
                          'Cancel',
                          style: TextStyle(
                            color:
                            AppColors.grey,
                            fontSize: 13,
                            fontWeight:
                            FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ),

                  const SizedBox(width: 12),

                  Expanded(
                    child: SizedBox(
                      height: 48,

                      child: ElevatedButton(
                        onPressed: () {
                          Navigator.pop(
                            context,
                            _selectedDate,
                          );
                        },

                        style:
                        ElevatedButton.styleFrom(
                          backgroundColor:
                          AppColors.orange,

                          elevation: 0,

                          shape:
                          RoundedRectangleBorder(
                            borderRadius:
                            BorderRadius.circular(
                              14,
                            ),
                          ),
                        ),

                        child: const Text(
                          'Select Date',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 13,
                            fontWeight:
                            FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ==========================================================
  // FULL DATE FORMAT
  // ==========================================================

  String _formatFullDate(DateTime date) {
    const months = [
      'January',
      'February',
      'March',
      'April',
      'May',
      'June',
      'July',
      'August',
      'September',
      'October',
      'November',
      'December',
    ];

    const weekdays = [
      'Monday',
      'Tuesday',
      'Wednesday',
      'Thursday',
      'Friday',
      'Saturday',
      'Sunday',
    ];

    return '${weekdays[date.weekday - 1]}, '
        '${months[date.month - 1]} '
        '${date.day}, '
        '${date.year}';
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
        padding: const EdgeInsets.symmetric(
          vertical: 16,
        ),

        decoration: BoxDecoration(
          color: AppColors.card,

          borderRadius:
          BorderRadius.circular(16),

          border: Border.all(
            color: AppColors.border,
          ),
        ),

        child: Column(
          children: [
            Icon(
              icon,
              color: AppColors.orange,
              size: 27,
            ),

            const SizedBox(height: 8),

            Text(
              title,
              style: const TextStyle(
                color: AppColors.white,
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
      crossAxisAlignment:
      CrossAxisAlignment.start,

      children: [
        Text(
          label,

          style: const TextStyle(
            color: AppColors.white,
            fontSize: 13,
            fontWeight: FontWeight.w600,
          ),
        ),

        const SizedBox(height: 8),

        TextFormField(
          controller: controller,

          keyboardType: keyboardType,

          style: const TextStyle(
            color: AppColors.white,
            fontSize: 14,
          ),

          validator: validator,

          decoration: InputDecoration(
            hintText: hint,

            hintStyle: const TextStyle(
              color: AppColors.grey,
              fontSize: 13,
            ),

            prefixIcon: Icon(
              icon,
              color: AppColors.orange,
              size: 20,
            ),

            filled: true,

            fillColor: AppColors.card,

            contentPadding:
            const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 15,
            ),

            enabledBorder:
            OutlineInputBorder(
              borderRadius:
              BorderRadius.circular(16),

              borderSide:
              const BorderSide(
                color: AppColors.border,
              ),
            ),

            focusedBorder:
            OutlineInputBorder(
              borderRadius:
              BorderRadius.circular(16),

              borderSide:
              const BorderSide(
                color: AppColors.orange,
                width: 1.5,
              ),
            ),

            errorBorder:
            OutlineInputBorder(
              borderRadius:
              BorderRadius.circular(16),

              borderSide:
              const BorderSide(
                color: Colors.redAccent,
              ),
            ),

            focusedErrorBorder:
            OutlineInputBorder(
              borderRadius:
              BorderRadius.circular(16),

              borderSide:
              const BorderSide(
                color: Colors.redAccent,
              ),
            ),
          ),
        ),
      ],
    );
  }
}