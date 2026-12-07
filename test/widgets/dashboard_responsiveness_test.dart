import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mindfulspace_app/theme/app_theme.dart';
import 'package:mindfulspace_app/widgets/dashboard_card.dart';

void main() {
  testWidgets('dashboard cards remain usable at 200 percent text scaling', (
    tester,
  ) async {
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(
          size: Size(360, 800),
          textScaler: TextScaler.linear(2),
        ),
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          home: Scaffold(
            body: GridView.count(
              padding: const EdgeInsets.all(16),
              crossAxisCount: 1,
              mainAxisSpacing: 14,
              crossAxisSpacing: 14,
              childAspectRatio: 1.8,
              children: [
                DashboardCard(
                  icon: Icons.menu_book_rounded,
                  title: 'Journal',
                  subtitle: 'Write freely',
                  onTap: () {},
                ),
                DashboardCard(
                  icon: Icons.favorite_rounded,
                  title: 'Mood',
                  subtitle: 'Check in with yourself',
                  onTap: () {},
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Journal'), findsOneWidget);
    expect(find.text('Check in with yourself'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
