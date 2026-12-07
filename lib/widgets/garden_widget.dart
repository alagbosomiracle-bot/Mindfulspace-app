import 'package:flutter/material.dart';

import '../models/garden_stage.dart';

class GardenWidget extends StatelessWidget {
  final int entries;

  const GardenWidget({super.key, required this.entries});

  @override
  Widget build(BuildContext context) {
    final stage = calculateGardenStage(entries);
    final emoji = switch (stage) {
      GardenStage.seed => '🌰',
      GardenStage.sprout => '🌱',
      GardenStage.sapling => '🌿',
      GardenStage.tree => '🌳',
      GardenStage.blossom => '🌸',
    };
    final title = switch (stage) {
      GardenStage.seed => 'Tiny Seed',
      GardenStage.sprout => 'Fresh Sprout',
      GardenStage.sapling => 'Growing Sapling',
      GardenStage.tree => 'Strong Tree',
      GardenStage.blossom => 'Blooming Garden',
    };

    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            Text(emoji, style: const TextStyle(fontSize: 60)),

            const SizedBox(height: 12),

            Text(
              title,
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 20),
            ),

            const SizedBox(height: 8),

            Text(
              "$entries moments of self-care",
              style: const TextStyle(color: Colors.grey),
            ),
          ],
        ),
      ),
    );
  }
}
