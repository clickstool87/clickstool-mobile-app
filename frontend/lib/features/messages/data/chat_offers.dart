import '../models/chat_offer.dart';

/// Chats where the Clicks Team can send the client custom offers.
abstract interface class OfferChat {
  /// The signed-in client's offers.
  Stream<List<ChatOffer>> offers();

  /// Accepts or declines an open offer; the team sees it in the CSR
  /// dashboard's bell.
  Future<void> answerOffer(ChatOffer offer, {required bool accept});
}
