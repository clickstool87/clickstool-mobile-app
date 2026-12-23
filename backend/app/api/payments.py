"""RevenueCat webhook: marks in-app purchase orders as paid or refunded.

RevenueCat calls this after Apple or Google confirms a purchase. The
Authorization header must match REVENUECAT_WEBHOOK_SECRET (set the same value
in RevenueCat > Integrations > Webhooks). Returning an error makes RevenueCat
retry later, e.g. when the app has not saved the order yet.
"""

import hmac
import logging

from fastapi import APIRouter, Header, HTTPException, status
from pydantic import BaseModel

from ..core.config import get_settings
from ..services import firestore_admin
from ..services.firebase import FirebaseError

logger = logging.getLogger(__name__)
router = APIRouter(prefix="/payments", tags=["payments"])

# One-time purchase confirmed / refunded (RevenueCat event types).
PAID_EVENTS = {"NON_RENEWING_PURCHASE", "INITIAL_PURCHASE"}
REFUND_EVENTS = {"CANCELLATION", "REFUND"}


class RevenueCatEvent(BaseModel):
    type: str
    app_user_id: str | None = None
    product_id: str | None = None
    transaction_id: str | None = None
    environment: str | None = None


class RevenueCatWebhook(BaseModel):
    event: RevenueCatEvent


@router.post("/revenuecat")
def revenuecat_webhook(
    payload: RevenueCatWebhook,
    authorization: str | None = Header(default=None),
) -> dict[str, str]:
    secret = get_settings().revenuecat_webhook_secret.strip()
    if not secret:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Not found")
    given = authorization or ""
    if given.startswith("Bearer "):
        given = given[len("Bearer "):]
    if not hmac.compare_digest(given.strip(), secret):
        raise HTTPException(status_code=status.HTTP_401_UNAUTHORIZED, detail="Invalid webhook secret")

    event = payload.event
    if event.type in PAID_EVENTS:
        new_status = "paid"
    elif event.type in REFUND_EVENTS:
        new_status = "refunded"
    else:
        return {"status": "ignored"}
    if not event.transaction_id:
        return {"status": "ignored"}

    try:
        found = firestore_admin.find_order_by_transaction(event.transaction_id)
    except FirebaseError as error:
        logger.warning("RevenueCat webhook: %s", error)
        raise HTTPException(status_code=status.HTTP_503_SERVICE_UNAVAILABLE, detail="Try again later")
    if found is None:
        # The app may still be saving the order: ask RevenueCat to retry.
        raise HTTPException(status_code=status.HTTP_503_SERVICE_UNAVAILABLE, detail="Order not saved yet")
    name, order = found
    if order.get("userId") != event.app_user_id or order.get("paymentProductId") != event.product_id:
        logger.warning("RevenueCat webhook: order does not match the purchase")
        raise HTTPException(status_code=status.HTTP_409_CONFLICT, detail="Order does not match the purchase")
    try:
        firestore_admin.set_payment_status(name, new_status, event.environment or "")
    except FirebaseError as error:
        logger.warning("RevenueCat webhook: %s", error)
        raise HTTPException(status_code=status.HTTP_503_SERVICE_UNAVAILABLE, detail="Try again later")
    return {"status": new_status}
