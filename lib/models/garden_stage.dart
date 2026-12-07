enum GardenStage { seed, sprout, sapling, tree, blossom }

GardenStage calculateGardenStage(int journalCount) {
  if (journalCount <= 0) return GardenStage.seed;
  if (journalCount < 7) return GardenStage.sprout;
  if (journalCount < 15) return GardenStage.sapling;
  if (journalCount < 25) return GardenStage.tree;
  return GardenStage.blossom;
}
