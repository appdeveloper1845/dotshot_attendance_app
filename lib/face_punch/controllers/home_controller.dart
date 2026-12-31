import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../core/constants/app_colors.dart';
import '../models/activity_event.dart';
import 'attendance_controller.dart';

/// Session-scoped GetX controller coordinating Home screen camera readiness and
/// activity timeline presentation backed by [AttendanceController].
class HomeController extends GetxController {
  final Future<List<CameraDescription>> Function()? availableCamerasOverride;

  HomeController({this.availableCamerasOverride});

  final RxBool isCameraLoading = true.obs;
  final RxList<CameraDescription> availableCamerasList =
      <CameraDescription>[].obs;

  bool get hasCamera => availableCamerasList.isNotEmpty;

  AttendanceController get attendance => Get.isRegistered<AttendanceController>()
      ? Get.find<AttendanceController>()
      : Get.put<AttendanceController>(AttendanceController());

  Future<void> loadCameras() async {
    try {
      final list = availableCamerasOverride != null
          ? await availableCamerasOverride!()
          : await availableCameras();
      availableCamerasList.assignAll(list);
    } catch (e) {
      debugPrint('Camera Error: $e');
    } finally {
      isCameraLoading.value = false;
    }
  }

  /// Builds today's sorted activity timeline from [AttendanceController] state.
  List<ActivityEvent> buildTodayActivityEvents() {
    final events = <ActivityEvent>[];
    final att = attendance;
    final record = att.todayRecord.value;
    final checkIn = record?.checkInTime ?? att.checkInTime.value;
    final checkOut = record?.checkOutTime ?? att.checkOutTime.value;
    final breaks = record?.breaks ?? const [];

    if (checkIn != null) {
      events.add(
        ActivityEvent(
          title: 'Check In',
          time: checkIn,
          subtitle: 'Face Verified • GPS In-Office (≤ 50m)',
          subtitleIcon: Icons.verified_user_rounded,
          statusBadge: 'CHECKED IN',
          statusColor: AppColors.green,
          icon: Icons.login_rounded,
        ),
      );
    }

    for (int i = 0; i < breaks.length; i++) {
      final b = breaks[i];
      final breakNumber = i + 1;

      events.add(
        ActivityEvent(
          title: 'Break #$breakNumber Started',
          time: b.startTime,
          subtitle: b.endTime == null
              ? 'Timer paused • Currently on break'
              : 'Timer paused',
          subtitleIcon: Icons.pause_circle_outline_rounded,
          statusBadge: b.endTime == null ? 'ON BREAK' : 'BREAK',
          statusColor: Colors.amber,
          icon: Icons.free_breakfast_rounded,
        ),
      );

      if (b.endTime != null) {
        events.add(
          ActivityEvent(
            title: 'Break #$breakNumber Resumed',
            time: b.endTime!,
            subtitle: 'Break duration: ${b.formattedDuration}',
            subtitleIcon: Icons.play_circle_outline_rounded,
            statusBadge: 'RESUMED',
            statusColor: const Color(0xFF3B82F6),
            icon: Icons.play_arrow_rounded,
            durationText: b.formattedDuration,
          ),
        );
      }
    }

    if (checkOut != null) {
      final status = record?.status ?? att.attendanceStatus.value;
      final workingHours =
          record?.workingHours ?? att.recordedWorkingHours.value;
      final isHalfDay = status.toLowerCase().contains('half');

      events.add(
        ActivityEvent(
          title: 'Check Out',
          time: checkOut,
          subtitle: 'Net Worked: $workingHours',
          subtitleIcon: Icons.schedule_rounded,
          statusBadge: status.toUpperCase(),
          statusColor: isHalfDay ? Colors.amber : AppColors.green,
          icon: Icons.logout_rounded,
          durationText: workingHours,
        ),
      );
    }

    events.sort((a, b) => b.time.compareTo(a.time));
    return events;
  }

  /// Clears Home-specific transient state on logout.
  void clearSession() {
    availableCamerasList.clear();
    isCameraLoading.value = true;
  }
}
