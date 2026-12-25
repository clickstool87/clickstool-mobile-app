import '../../orders/data/orders_repository.dart';
import '../models/chat_offer.dart';

/// Chats where the Clicks Team can send the client custom offers.
abstract interface class OfferChat {
  /// The signed-in client's offers.
  Stream<List<ChatOffer>> offers();

  /// Accepts or declines an open offer; the team sees it in the CSR
  /// dashboard's bell. Accepting makes the order, awaiting payment.
  Future<void> answerOffer(ChatOffer offer, {required bool accept});

  /// Makes the order of an accepted offer that has none yet.
  Future<void> ensureOfferOrder(ChatOffer offer);

  /// The client's orders; an accepted offer's order has the offer's id.
  OrdersRepository get orders;
}
