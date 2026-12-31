// Wakes the card up, agrees on the features and reads its settings.
//
// Already defined, ready to use:
//   interface CardRegisters {
//     readStatus(): number;      writeStatus(bits: number): void;
//     readFeatures(): number;    acceptFeatures(bits: number): void;
//     readConfig(at: number): number;
//   }
//   interface CardInfo { mac: string; mtu: number }
//   ACKNOWLEDGE, DRIVER, FEATURES_OK, DRIVER_OK, FAILED
//   FEATURE_MAC, FEATURE_MTU, CONFIG_MAC, CONFIG_MTU, DEFAULT_MTU

function startCard(card: CardRegisters): CardInfo {
  return { mac: '', mtu: 0 }; // TODO
}
