import 'package:flutter/material.dart';
import 'package:skeletonizer/skeletonizer.dart';

import 'eod_card.dart';

class EodSkeletonList extends StatelessWidget {
  static const List<Map<String, dynamic>> defaultDummyReports = [
    {
      'date': 'Today',
      'project': 'DotShot Digital Attendance',
      'hours': '8h 30m',
      'tasks': [
        'Implemented biometric verification pipeline',
        'Updated UI components and navigation flow',
      ],
      'remark': 'None',
      'tomorrow': 'Review unit tests',
    },
    {
      'date': 'Yesterday',
      'project': 'Employee Management Portal',
      'hours': '9h 00m',
      'tasks': [
        'Integrated Firestore sync and real-time streams',
      ],
      'remark': 'Network latency optimization',
      'tomorrow': 'Complete integration testing',
    },
  ];

  final List<Map<String, dynamic>> dummyReports;

  const EodSkeletonList({
    super.key,
    this.dummyReports = defaultDummyReports,
  });

  @override
  Widget build(BuildContext context) {
    return Skeletonizer(
      enabled: true,
      child: ListView.builder(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(13, 18, 18, 25),
        itemCount: dummyReports.length,
        itemBuilder: (context, index) {
          return EodCard(
            report: dummyReports[index],
            docId: 'dummy_$index',
            index: index,
            onEditTap: () {},
          );
        },
      ),
    );
  }
}
